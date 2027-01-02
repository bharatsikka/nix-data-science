# What each bundle has to be able to do: shell scripts that run with only the
# bundle on PATH.
{ lib, pkgs }:
let
  inherit (pkgs.stdenv.hostPlatform)
    isAarch64
    isDarwin
    isLinux
    isx86_64
    ;
  isIntelMac = isDarwin && isx86_64;

  # The build sandbox has no network, so Spark must not look up the machine's
  # own name. On Linux it also has no /usr/bin/env, which Spark's scripts start
  # with, so the test runs a copy of them.
  local = ''
    export SPARK_LOCAL_IP=127.0.0.1 SPARK_LOCAL_HOSTNAME=localhost
    mkdir spark
    ln -s "$(python -c 'import os; print(os.environ["SPARK_HOME"])')"/* spark
    scripts="$(readlink spark/bin)"
    rm spark/bin
    cp -r "$scripts" spark/bin
    chmod -R u+w spark/bin
    patchShebangs --build spark/bin
    export SPARK_HOME="$PWD/spark"
  '';

  # ONNX Runtime reads the kind of processor from /sys, which the build sandbox on
  # ARM Linux does not have, and then stops Python. nixpkgs leaves out its tests
  # there too.
  withOnnxRuntime = lib.optionalString (!(isLinux && isAarch64));

  # Starts Ray and runs a function on it.
  ray = ''
    python - <<'PY'
    import os
    import tempfile

    import ray

    # The bundle turns off the reports to Ray's makers.
    assert os.environ["RAY_USAGE_STATS_ENABLED"] == "0"
    # Ray's sockets need a short path.
    with tempfile.TemporaryDirectory(dir="/tmp") as folder:
        ray.init(
            num_cpus=2,
            include_dashboard=False,
            object_store_memory=100 * 1024**2,
            _node_ip_address="127.0.0.1",
            _temp_dir=os.path.realpath(folder),
        )
        square = ray.remote(lambda x: x * x)
        assert sum(ray.get([square.remote(x) for x in range(10)])) == 285
        ray.shutdown()
    PY
    ray start --help > /dev/null
  '';

  # llama.cpp serves a very small model (MIT licence) on $port, as `tiny`.
  tinyModel =
    let
      model = pkgs.fetchurl {
        url = "https://huggingface.co/ggml-org/models-moved/resolve/499bc8821c6b12b4e53c5bffcb21ec206f212d81/tinyllamas/stories260K.gguf";
        hash = "sha256-Jwy6G9UQn0LQM1D2BAYCRWBGTbFzwOOH2R8EJtO9JW0=";
      };
    in
    ''
      port=$((20000 + RANDOM % 20000))
      llama-server -m ${model} --alias tiny --port "$port" -c 512 -np 1 > server.log 2>&1 &
      # It answers with an error until the model is loaded, which takes over a
      # minute on a busy machine.
      seconds=0
      until ${lib.getExe pkgs.curl} -sf "http://127.0.0.1:$port/health" > /dev/null; do
        if [ $((seconds += 1)) -gt 300 ]; then
          cat server.log
          exit 1
        fi
        sleep 1
      done
    '';

  # Trains a new, tiny model, as there is no network to download one.
  tinyTraining = ''
    python - <<'PY'
    import os

    from datasets import Dataset
    from peft import LoraConfig
    from tokenizers import Tokenizer, models, pre_tokenizers
    from transformers import LlamaConfig, LlamaForCausalLM, PreTrainedTokenizerFast
    from trl import SFTConfig, SFTTrainer

    # The bundle turns off the reports.
    assert os.environ["HF_HUB_DISABLE_TELEMETRY"] == "1"

    words = ["<pad>", "<eos>", "<unk>", "once", "upon", "a", "time"]
    tokenizer = Tokenizer(models.WordLevel({w: i for i, w in enumerate(words)}, "<unk>"))
    tokenizer.pre_tokenizer = pre_tokenizers.Whitespace()
    tokenizer = PreTrainedTokenizerFast(
        tokenizer_object=tokenizer, pad_token="<pad>", eos_token="<eos>", unk_token="<unk>"
    )
    model = LlamaForCausalLM(
        LlamaConfig(
            vocab_size=len(words),
            hidden_size=16,
            intermediate_size=32,
            num_hidden_layers=1,
            num_attention_heads=2,
        )
    )
    trainer = SFTTrainer(
        model=model,
        args=SFTConfig(output_dir="out", max_steps=2, report_to="none", use_cpu=True, bf16=False),
        train_dataset=Dataset.from_dict({"text": ["once upon a time"] * 8}),
        processing_class=tokenizer,
        peft_config=LoraConfig(target_modules=["q_proj", "v_proj"], task_type="CAUSAL_LM"),
    )
    trainer.train()
    trainer.save_model("out")
    assert os.path.exists("out/adapter_model.safetensors")
    PY
  '';

  # Other builds on a Mac use the same ports.
  freePort = ''
    port="$(python -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
  '';

  # Waits for a server's web page, and prints it.
  page = pkgs.writeText "page.py" ''
    import sys
    import time
    import urllib.request

    for _ in range(300):
        try:
            print(urllib.request.urlopen(sys.argv[1], timeout=5).read().decode())
            break
        except OSError:
            time.sleep(1)
    else:
        sys.exit(f"no answer from {sys.argv[1]}")
  '';
in
{
  analysis-bundle = {
    python = ''
      python - <<'PY'
      import pandas as pd
      from scipy import stats

      df = pd.DataFrame({"x": [1, 2, 3, 4], "y": [2, 4, 6, 8]})
      assert stats.linregress(df.x, df.y).slope == 2
      PY
    '';

    r = ''
      Rscript - <<'RSCRIPT'
      library(dplyr)
      means <- mtcars |> group_by(cyl) |> summarise(mpg = mean(mpg))
      stopifnot(nrow(means) == 3)

      ggplot2::ggsave("plot.pdf", ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) + ggplot2::geom_point())
      stopifnot(pdftools::pdf_info("plot.pdf")$pages == 1)

      zoom <- ggmagnify::geom_magnify(from = c(3, 4, 15, 20), to = c(4, 5, 25, 33))
      ggplot2::ggsave("zoom.pdf", ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) + ggplot2::geom_point() + zoom)
      RSCRIPT
    '';

    # A Parquet file from Polars, read by Dask, DuckDB, Arrow, R and the terminal.
    # BigQuery needs an account, so its clients are only loaded.
    parquet = ''
      python - <<'PY'
      import dask.dataframe as dd
      import duckdb
      import polars as pl
      import pyarrow.parquet as pq
      from google.cloud import bigquery, bigquery_storage

      pl.DataFrame({"x": [1, 2, 3]}).write_parquet("x.parquet")
      assert dd.read_parquet("x.parquet").x.sum().compute() == 6
      assert duckdb.sql("select sum(x) from 'x.parquet'").fetchone()[0] == 6
      assert pq.read_table("x.parquet").num_rows == 3
      PY

      Rscript - <<'RSCRIPT'
      library(dplyr)
      library(bigrquery)
      stopifnot(sum(arrow::read_parquet("x.parquet")$x) == 6)

      con <- DBI::dbConnect(duckdb::duckdb())
      DBI::dbWriteTable(con, "cars", mtcars)
      means <- tbl(con, "cars") |> group_by(cyl) |> summarise(mpg = mean(mpg, na.rm = TRUE))
      stopifnot(inherits(means, "tbl_dbi"), nrow(collect(means)) == 3)
      DBI::dbDisconnect(con, shutdown = TRUE)
      RSCRIPT

      pqrs rowcount x.parquet | grep -q 3
      duckdb -c "select sum(x) as total from 'x.parquet'" | grep -q 6
    '';

    # Each plotting and table package writes a file; the models find a slope
    # known in advance.
    plots = ''
      python - <<'PY'
      import os

      import altair as alt
      import great_tables as gt
      import matplotlib
      import numpy as np
      import pandas as pd
      import pandera.pandas as pa
      import plotly.express as px
      import plotnine as p9
      import seaborn as sns
      import sqlalchemy
      import statsmodels.formula.api as smf
      from bokeh.embed import file_html
      from bokeh.plotting import figure
      from bokeh.resources import INLINE
      from ydata_profiling import ProfileReport

      matplotlib.use("Agg")
      rng = np.random.default_rng(1)
      df = pd.DataFrame({"x": np.arange(50.0)})
      df["y"] = 3 * df.x + rng.normal(0, 1, 50)
      df["group"] = np.where(df.x < 25, "a", "b")

      assert abs(smf.ols("y ~ x", df).fit().params["x"] - 3) < 0.1
      pa.DataFrameSchema({"x": pa.Column(float, pa.Check.ge(0))}).validate(df)

      sns.scatterplot(data=df, x="x", y="y").figure.savefig("seaborn.png")
      p9.ggsave(p9.ggplot(df, p9.aes("x", "y")) + p9.geom_point(), "plotnine.png", verbose=False)
      px.scatter(df, x="x", y="y").write_html("plotly.html")
      alt.Chart(df).mark_point().encode(x="x", y="y").save("altair.html")
      open("table.html", "w").write(gt.GT(df.head()).as_raw_html())
      points = figure()
      points.scatter(df.x, df.y)
      open("bokeh.html", "w").write(file_html(points, INLINE))

      # The bundle turns off the report's message to ydata's server.
      assert os.environ["YDATA_PROFILING_NO_ANALYTICS"]
      ProfileReport(df, minimal=True, progress_bar=False).to_file("profile.html")

      df.to_excel("data.xlsx", index=False)
      assert pd.read_excel("data.xlsx").shape == (50, 3)
      engine = sqlalchemy.create_engine("sqlite:///data.db")
      df.to_sql("data", engine, index=False)
      assert pd.read_sql("select count(*) as n from data", engine).n[0] == 50
      PY

      Rscript - <<'RSCRIPT'
      suppressPackageStartupMessages({
        library(tidyverse)
        library(patchwork)
      })
      set.seed(1)
      df <- tibble(x = 1:50, y = 3 * x + rnorm(50), group = rep(c("a", "b"), 25))

      stopifnot(abs(broom::tidy(lm(y ~ x, df))$estimate[2] - 3) < 0.1)
      mixed <- lme4::lmer(y ~ x + (1 | group), df)
      stopifnot(abs(lme4::fixef(mixed)[["x"]] - 3) < 0.1)
      stopifnot(nrow(data.table::as.data.table(df)[, .N, by = group]) == 2)
      stopifnot(names(janitor::clean_names(tibble(`A b` = 1))) == "a_b")
      stopifnot(nrow(skimr::skim(df)) == 3)

      writexl::write_xlsx(df, "data.xlsx")
      stopifnot(nrow(readxl::read_excel("data.xlsx")) == 50)

      points <- ggplot(df, aes(x, y, label = group)) + geom_point()
      both <- (points + ggrepel::geom_text_repel(data = head(df, 5))) +
        (ggplot(df, aes(y, group)) + ggridges::geom_density_ridges() + viridis::scale_fill_viridis())
      ggsave("plots.pdf", both)
      htmlwidgets::saveWidget(plotly::ggplotly(points), "plotly-r.html", selfcontained = FALSE)
      RSCRIPT

      for file in seaborn.png plotnine.png plotly.html altair.html table.html plots.pdf plotly-r.html profile.html; do
        test -s "$file"
      done
    '';

    # An Excel file with a formula and a format, from each language, read by
    # the other and by the terminal.
    excel = ''
      python - <<'PY'
      import pandas as pd
      import polars as pl
      import xlrd

      with pd.ExcelWriter("python.xlsx", engine="xlsxwriter") as writer:
          pd.DataFrame({"x": [1, 2, 3]}).to_excel(writer, index=False)
          sheet = writer.sheets["Sheet1"]
          sheet.write_formula("B1", "=SUM(A2:A4)", writer.book.add_format({"bold": True}), 6)
      assert pl.read_excel("python.xlsx")["x"].sum() == 6
      assert xlrd.__version__
      PY

      Rscript - <<'RSCRIPT'
      stopifnot(sum(readxl::read_excel("python.xlsx")$x) == 6)
      book <- openxlsx2::wb_workbook()
      book <- openxlsx2::wb_add_worksheet(book, "data")
      book <- openxlsx2::wb_add_data(book, x = data.frame(y = c(4, 5, 6)))
      book <- openxlsx2::wb_add_formula(book, x = "SUM(A2:A4)", dims = "B1")
      book <- openxlsx2::wb_add_font(book, dims = "A1", bold = TRUE)
      openxlsx2::wb_save(book, "r.xlsx")
      RSCRIPT

      python -c 'import polars as pl; assert pl.read_excel("r.xlsx")["y"].sum() == 15'
      in2csv r.xlsx | grep -q '^y'
      vd --version
    '';

    # Runs a notebook in each kernel, as JupyterLab would.
    kernels = ''
      notebook() {
        cat > "$1.ipynb" <<JSON
      {"nbformat": 4, "nbformat_minor": 5,
       "metadata": {"kernelspec": {"name": "$1", "display_name": "$1", "language": "$2"}},
       "cells": [{"cell_type": "code", "id": "a", "metadata": {}, "outputs": [],
                  "execution_count": null, "source": "$3"}]}
      JSON
        jupyter nbconvert --to notebook --execute --stdout "$1.ipynb" > "$1.out"
        grep -q "answer: 42" "$1.out"
      }
      notebook python3 python "print('answer:', 6 * 7)"
      notebook ir R "cat('answer:', 6 * 7)"
    '';

  };

  coding-agents-bundle = {
    # What the agents do needs a model, and so the network. Here each one only
    # starts.
    versions =
      # Gemini CLI asks macOS for the processor. Terminals have this on PATH, and
      # builds do not.
      lib.optionalString isDarwin ''
        export PATH="$PATH:${pkgs.sysctl}/bin"
      ''
      + ''
        for agent in claude codex crush gemini goose opencode pi qwen; do
          echo "$agent:"
          "$agent" --version
        done
      ''
      + lib.optionalString (!isIntelMac) "aider --version";
  };

  llm-bundle = {
    # Each client gets an answer from the same model. It knows only children's
    # stories, so what it says does not matter.
    chat = ''
      # In a build this names a file that does not exist, and the clients read it.
      export SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt
      ${tinyModel}
      export OPENAI_BASE_URL="http://127.0.0.1:$port/v1" OPENAI_API_KEY=none

      python - <<'PY'
      import os

      import litellm
      from langchain_openai import ChatOpenAI
      from langgraph.graph import END, START, MessagesState, StateGraph
      from openai import OpenAI

      question = [{"role": "user", "content": "Once upon a time"}]
      url = os.environ["OPENAI_BASE_URL"]

      answer = OpenAI().chat.completions.create(model="tiny", messages=question, max_tokens=20)
      assert answer.choices[0].message.content
      answer = litellm.completion("openai/tiny", question, api_base=url, max_tokens=20)
      assert answer.choices[0].message.content

      model = ChatOpenAI(model="tiny", max_tokens=20)
      graph = StateGraph(MessagesState)
      graph.add_node("model", lambda state: {"messages": [model.invoke(state["messages"])]})
      graph.add_edge(START, "model")
      graph.add_edge("model", END)
      assert graph.compile().invoke({"messages": question})["messages"][-1].content
      PY

      Rscript - <<'RSCRIPT'
      chat <- ellmer::chat_openai_compatible(
        Sys.getenv("OPENAI_BASE_URL"),
        model = "tiny",
        credentials = \() "none",
        params = ellmer::params(max_tokens = 20)
      )
      stopifnot(nzchar(chat$chat("Once upon a time")))
      RSCRIPT
    '';

    train = tinyTraining;

    # Finds a document by its vector, in both languages, and loads the rest.
    search = ''
      # In a build this names a file that does not exist, and the clients read it.
      export SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt
      python - <<'PY'
      import os

      import anthropic
      import chromadb
      import faiss
      import gradio as gr
      import hermeval
      import instructor
      import langchain_anthropic
      import langchain_ollama
      import llama_index.core
      import mcp
      import numpy as np
      import ollama
      import outlines
      import pydantic_ai
      import sentence_transformers
      import shiny
      import tiktoken
      from banks.utils import parse_params_from_docstring
      from google import genai

      # LlamaIndex's prompts, with the griffe of Pydantic AI.
      assert "x" in parse_params_from_docstring("Text.\n\nArgs:\n    x (int): A number.")

      vectors = np.eye(3, dtype="float32")
      index = faiss.IndexFlatL2(3)
      index.add(vectors)
      assert index.search(vectors[1:2], 1)[1][0][0] == 1

      documents = chromadb.EphemeralClient().create_collection("documents")
      documents.add(ids=["a", "b", "c"], embeddings=vectors, documents=["one", "two", "three"])
      assert documents.query(query_embeddings=vectors[1:2], n_results=1)["ids"] == [["b"]]

      assert os.environ["GRADIO_ANALYTICS_ENABLED"] == "False"
      assert not gr.Interface(lambda x: x, "text", "text").analytics_enabled
      PY

      Rscript - <<'RSCRIPT'
      for (package in c("btw", "chores", "gander", "mall", "mcptools", "ollamar", "querychat", "shinychat", "vitals"))
        library(package, character.only = TRUE)

      store <- ragnar::ragnar_store_create(":memory:", embed = \(x) matrix(nchar(x), ncol = 1), version = 1)
      ragnar::ragnar_store_insert(store, data.frame(text = c("one", "three")))
      found <- ragnar::ragnar_retrieve_vss(store, "seven", top_k = 1, method = "euclidean_distance")
      stopifnot(found$text == "three")
      RSCRIPT

      ollama --version
    '';
  };

  machine-learning-bundle = {
    python = ''
      python - <<'PY'
      import sys

      import hermeval
      from sklearn.datasets import load_iris
      from sklearn.linear_model import LogisticRegression

      assert sys.version_info[:2] == (3, 14)
      assert hermeval.__version__
      x, y = load_iris(return_X_y=True)
      assert LogisticRegression(max_iter=1000).fit(x, y).score(x, y) > 0.9
      PY
    '';

    # Bins and weights of evidence on data whose answer is known in advance.
    binning = ''
      python - <<'PY'
      import category_encoders as ce
      import numpy as np
      import pandas as pd
      from feature_engine.discretisation import DecisionTreeDiscretiser, EqualFrequencyDiscretiser
      from feature_engine.encoding import WoEEncoder

      rng = np.random.default_rng(1)
      df = pd.DataFrame({"x": rng.normal(size=400), "colour": rng.choice(["red", "blue"], 400)})
      y = pd.Series((df.x + (df.colour == "red") > 0.5).astype(int))

      binned = EqualFrequencyDiscretiser(q=4, variables=["x"]).fit_transform(df)
      assert sorted(binned.x.unique()) == [0, 1, 2, 3]
      assert DecisionTreeDiscretiser(variables=["x"], regression=False, cv=3).fit(df, y).transform(df).x.nunique() > 1
      woe = WoEEncoder(variables=["colour"]).fit(df, y).encoder_dict_["colour"]
      assert woe["red"] > 0 > woe["blue"]
      assert ce.TargetEncoder(cols=["colour"]).fit_transform(df, y).colour.nunique() == 2
      PY

      Rscript - <<'RSCRIPT'
      suppressPackageStartupMessages(library(tidymodels))
      set.seed(1)
      # woeBinning takes factors, not strings.
      df <- data.frame(x = rnorm(400), colour = factor(sample(c("red", "blue"), 400, replace = TRUE)))
      # Random, with a known strength: bins that hold only one class have no
      # weight of evidence, and smbinning leaves them out of its total.
      df$y <- rbinom(400, 1, plogis(2 * df$x + 1.5 * (df$colour == "red")))

      bins <- scorecard::woebin(df, y = "y", x = c("x", "colour"), print_info = FALSE)
      stopifnot(bins$x$total_iv[1] > 0.5)
      # An information value above 0.1 is a useful predictor.
      sm <- smbinning::smbinning(df, y = "y", x = "x")
      stopifnot(is.list(sm), sm$iv > 0.1, length(sm$cuts) >= 1)
      stopifnot(as.numeric(woeBinning::woe.binning(df, "y", c("x", "colour"))[, 3]) > 0.1)

      df$y <- factor(df$y)
      woe <- recipe(y ~ ., df) |> embed::step_woe(colour, outcome = vars(y)) |> prep() |> bake(NULL)
      stopifnot(n_distinct(woe$woe_colour) == 2)
      RSCRIPT
    '';

    # Models that find a known pattern, explained, and two forecasts.
    models = ''
      python - <<'PY'
      import lightgbm
      import numpy as np
      import pandas as pd
      import shap
      import xgboost
      from imblearn.over_sampling import SMOTE
      from prophet import Prophet

      rng = np.random.default_rng(1)
      x = rng.normal(size=(300, 3))
      y = 2 * x[:, 0] + rng.normal(0, 0.1, 300)

      booster = xgboost.XGBRegressor(n_estimators=50).fit(x, y)
      assert booster.score(x, y) > 0.9
      assert lightgbm.LGBMRegressor(n_estimators=50, verbose=-1).fit(x, y).score(x, y) > 0.9
      values = shap.TreeExplainer(booster).shap_values(x)
      assert np.abs(values).mean(axis=0).argmax() == 0

      labels = (x[:, 0] > 1.2).astype(int)
      _, balanced = SMOTE(random_state=1).fit_resample(x, labels)
      assert balanced.mean() == 0.5

      days = pd.DataFrame({"ds": pd.date_range("2026-01-01", periods=90)})
      days["y"] = np.arange(90) + 5 * np.sin(np.arange(90) * 2 * np.pi / 7)
      forecast = Prophet().fit(days).predict(days.tail(7))
      assert abs(forecast.yhat - days.y.tail(7).values).max() < 3
      PY

      Rscript - <<'RSCRIPT'
      suppressPackageStartupMessages({
        library(tidymodels)
        library(fable)
      })
      set.seed(1)
      x <- matrix(rnorm(900), ncol = 3, dimnames = list(NULL, c("a", "b", "c")))
      y <- 2 * x[, "a"] + rnorm(300, sd = 0.1)

      booster <- xgboost::xgb.train(
        params = list(objective = "reg:squarederror"),
        data = xgboost::xgb.DMatrix(x, label = y),
        nrounds = 50
      )
      stopifnot(cor(predict(booster, x), y) > 0.95)
      importance <- colMeans(abs(shapviz::get_shap_values(shapviz::shapviz(booster, X_pred = x))))
      stopifnot(names(which.max(importance)) == "a")
      light <- lightgbm::lgb.train(
        params = list(objective = "regression", verbose = -1),
        data = lightgbm::lgb.Dataset(x, label = y),
        nrounds = 50
      )
      stopifnot(cor(predict(light, x), y) > 0.95)

      fitted <- workflow(y ~ a + b + c, linear_reg()) |> fit(data.frame(x, y))
      stopifnot(abs(tidy(fitted)$estimate[2] - 2) < 0.05)

      stopifnot(length(forecast::forecast(forecast::auto.arima(AirPassengers), h = 12)$mean) == 12)
      stopifnot(nrow(tsibble::as_tsibble(AirPassengers) |> model(ETS(value)) |> forecast(h = 12)) == 12)
      days <- data.frame(ds = seq(as.Date("2026-01-01"), by = "day", length.out = 90), y = 1:90)
      stopifnot(nrow(predict(prophet::prophet(days), days)) == 90)
      RSCRIPT
    '';

    # Work on two processes with each package, and a study that finds a known
    # minimum. A file, because the processes import the script again on Macs.
    parallel = ''
      cat > parallel.py <<'PY'
      import multiprocessing
      import urllib.request

      import dask.array as da
      import dask.dataframe as dd
      import joblib
      import multiprocess
      import numpy as np
      import optuna
      import pandas as pd
      import xarray as xr
      from distributed import Client, LocalCluster


      def square(x):
          return x * x


      if __name__ == "__main__":
          with multiprocessing.Pool(2) as pool:
              assert sum(pool.map(square, range(10))) == 285
          with multiprocess.Pool(2) as pool:
              assert sum(pool.map(lambda x: x * x, range(10))) == 285
          assert sum(joblib.Parallel(n_jobs=2)(joblib.delayed(square)(x) for x in range(10))) == 285

          with LocalCluster(n_workers=2, threads_per_worker=1, dashboard_address="127.0.0.1:0") as cluster:
              with Client(cluster) as client:
                  assert client.submit(square, 7).result() == 49
                  df = dd.from_pandas(pd.DataFrame({"g": ["a", "b"] * 50, "x": range(100)}), npartitions=4)
                  assert df.groupby("g").x.sum().compute()["a"] == 2450
                  cube = xr.DataArray(da.ones((100, 100), chunks=50), dims=("day", "place"))
                  assert (cube.sum("day").compute() == 100).all()
                  # Without Bokeh, this page only says that it is missing.
                  page = urllib.request.urlopen(f"http://127.0.0.1:{cluster.scheduler.http_server.port}/status")
                  assert b"bokeh" in page.read().lower()

          optuna.logging.set_verbosity(optuna.logging.WARNING)
          study = optuna.create_study(sampler=optuna.samplers.TPESampler(seed=1))
          study.optimize(lambda trial: (trial.suggest_float("x", -10, 10) - 2) ** 2, n_trials=60)
          assert np.isclose(study.best_params["x"], 2, atol=0.5)
      PY
      python parallel.py
    ''
    + lib.optionalString (!isIntelMac) ray;

    r = ''
      Rscript - <<'RSCRIPT'
      library(glmnet, quietly = TRUE)
      model <- ranger::ranger(Species ~ ., iris, seed = 1)
      stopifnot(model$prediction.error < 0.1)
      RSCRIPT
    '';

  };

  maps-bundle = {
    # Both languages read the same map file and the same grid, and agree on an
    # area in square metres, for which they need the coordinate systems.
    agree = ''
      cat > square.geojson <<'JSON'
      {"type": "FeatureCollection", "features": [{"type": "Feature",
        "properties": {"name": "square"},
        "geometry": {"type": "Polygon",
          "coordinates": [[[10, 50], [11, 50], [11, 51], [10, 51], [10, 50]]]}}]}
      JSON
      ogr2ogr square.gpkg square.geojson

      python - <<'PY'
      import geopandas
      import numpy as np
      import rasterio
      from rasterio.transform import from_origin

      square = geopandas.read_file("square.gpkg")
      assert square.crs.to_epsg() == 4326
      square.to_parquet("square.parquet")
      assert geopandas.read_parquet("square.parquet").equals(square)
      with open("area", "w") as file:
          print(square.to_crs(3035).area.item(), file=file)

      with rasterio.open(
          "grid.tif", "w", driver="GTiff", width=3, height=2, count=1, dtype="int32",
          crs="EPSG:3035", transform=from_origin(0, 200, 100, 100),
      ) as grid:
          grid.write(np.arange(6, dtype="int32").reshape(1, 2, 3))
      PY

      Rscript - <<'RSCRIPT'
      area <- sf::st_area(sf::st_transform(sf::read_sf("square.gpkg"), 3035))
      stopifnot(all.equal(as.numeric(area), scan("area")), as.numeric(area) > 7e9)

      grid <- terra::rast("grid.tif")
      stopifnot(sum(terra::values(grid)) == 15, terra::crs(grid, describe = TRUE)$code == "3035")
      RSCRIPT
    '';

    # Without network: the countries come with the bundle, and the background of
    # a web map is only downloaded by the browser.
    maps = ''
      python - <<'PY'
      import folium
      import geopandas
      import mapclassify
      import matplotlib
      import pydeck
      from shapely.geometry import Point

      matplotlib.use("Agg")
      cities = geopandas.GeoDataFrame(
          {"people": [3.6, 1.8, 1.5]},
          geometry=[Point(13.4, 52.5), Point(10, 53.6), Point(11.6, 48.1)],
          crs=4326,
      )
      cities.plot(column="people", scheme="quantiles", k=2).figure.savefig("cities.png")
      cities.explore(column="people").save("folium.html")
      layer = pydeck.Layer("ScatterplotLayer", [{"at": [13.4, 52.5]}], get_position="at")
      pydeck.Deck(layer).to_html("pydeck.html", open_browser=False)
      PY

      Rscript - <<'RSCRIPT'
      countries <- rnaturalearth::ne_countries(returnclass = "sf")
      stopifnot("France" %in% countries$admin)
      map <- leaflet::addPolygons(leaflet::leaflet(countries))
      htmlwidgets::saveWidget(map, "leaflet.html", selfcontained = FALSE)
      library(tmap)
      tmap_save(tm_shape(countries) + tm_polygons("pop_est"), "tmap.png")
      ggplot2::ggsave("ggplot2.png", ggplot2::ggplot(countries) + ggplot2::geom_sf())
      RSCRIPT

      grep -q -i leaflet folium.html
      grep -q -i leaflet leaflet.html
      grep -q ScatterplotLayer pydeck.html
      for map in cities tmap ggplot2; do test -s "$map.png"; done
    '';
  };

  minimal-bundle = {
    python = "python -c 'import numpy, pandas'";
  };

  newer-pandas-bundle = {
    # In pandas 3 text columns have a string type, not `object`.
    python = ''
      python - <<'PY'
      import pandas as pd

      assert pd.__version__ == "3.0.6", pd.__version__
      assert pd.Series(["a", "b"]).dtype == "str"
      PY
    '';
  };

  older-ggplot2-bundle = {
    # ggrepel depends on ggplot2, and has to get the same one.
    r = ''
      Rscript - <<'RSCRIPT'
      library(ggrepel)
      stopifnot(packageVersion("ggplot2") == "3.5.2", !isS4(ggplot()), is.list(ggplot()))
      ggsave("plot.pdf", ggplot(mtcars, aes(wt, mpg, label = rownames(mtcars))) + geom_text_repel())
      RSCRIPT
    '';
  };

  older-r-bundle = {
    r = ''
      Rscript -e 'stopifnot(getRversion() == "4.4.3", jsonlite::fromJSON("[42]") == 42)'
    '';
  };

  # Builds and checks a small package in each language, as its author would.
  package-building-bundle = {
    python = ''
      mkdir -p demo/src/demo demo/tests && cd demo
      cat > pyproject.toml <<'TOML'
      [build-system]
      requires = ["hatchling"]
      build-backend = "hatchling.build"

      [project]
      name = "demo"
      version = "1.0"
      description = "A demo"
      readme = "README.md"
      TOML
      echo "# demo" > README.md
      cat > src/demo/__init__.py <<'PY'
      """A demo."""


      def double(x: int) -> int:
          """Twice x."""
          return 2 * x
      PY
      cat > tests/test_demo.py <<'PY'
      from demo import double


      def test_double() -> None:
          assert double(21) == 42
      PY

      ruff check .
      black --check .
      mypy --strict src
      interrogate --fail-under 100 src
      PYTHONPATH=src pytest --cov=demo
      python -m build --no-isolation
      twine check --strict dist/*
    '';

    # With C code, so that the compiler is tested too.
    r = ''
      mkdir -p demo/R demo/src demo/tests/testthat
      cat > demo/DESCRIPTION <<'DCF'
      Package: demo
      Title: A Demo
      Version: 1.0
      Authors@R: person("A", "Author", email = "author@example.org", role = c("aut", "cre"))
      Description: Doubles a number, in C.
      License: GPL-3
      Encoding: UTF-8
      Suggests: testthat (>= 3.0.0)
      Config/testthat/edition: 3
      DCF
      echo "# Generated by roxygen2: do not edit by hand" > demo/NAMESPACE
      cat > demo/R/double.R <<'R'
      #' Twice a number
      #'
      #' @param x A number.
      #' @return Twice `x`.
      #' @useDynLib demo, .registration = TRUE
      #' @export
      double_it <- function(x) {
        .Call(C_double_it, as.numeric(x))
      }
      R
      cat > demo/src/double.c <<'C'
      #include <Rinternals.h>
      #include <R_ext/Rdynload.h>

      static SEXP C_double_it(SEXP x) { return ScalarReal(2 * asReal(x)); }

      static const R_CallMethodDef calls[] = {
        {"C_double_it", (DL_FUNC) &C_double_it, 1},
        {NULL, NULL, 0}
      };

      void R_init_demo(DllInfo *dll) {
        R_registerRoutines(dll, NULL, calls, NULL, NULL);
        R_useDynamicSymbols(dll, FALSE);
      }
      C
      cat > demo/tests/testthat.R <<'R'
      library(testthat)
      library(demo)
      test_check("demo")
      R
      cat > demo/tests/testthat/test-double.R <<'R'
      test_that("it doubles", expect_equal(double_it(21), 42))
      R

      air format --check demo
      Rscript - <<'RSCRIPT'
      styler::style_pkg("demo", dry = "fail")
      stopifnot(length(lintr::lint("demo/tests/testthat/test-double.R")) == 0)
      devtools::document("demo")
      stopifnot(file.exists("demo/man/double_it.Rd"))
      rcmdcheck::rcmdcheck("demo", args = "--no-manual", error_on = "warning")
      RSCRIPT
    '';
  };

  pipeline-bundle = {
    inherit ray;

    prefect = ''
      export PREFECT_HOME="$PWD/prefect"
      # The default of 20 seconds is too short for CI's Intel Macs.
      export PREFECT_SERVER_EPHEMERAL_STARTUP_TIMEOUT_SECONDS=300
      # In a build this names a file that does not exist, and Prefect reads it.
      export SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt
      python - <<'PY'
      from prefect import flow, task
      from prefect.settings import get_current_settings

      # The bundle turns off the reports to Prefect's makers.
      assert not get_current_settings().server.analytics_enabled
      attempts = []


      @task(retries=1)
      def load():
          attempts.append(1)
          if len(attempts) == 1:
              raise ConnectionError("once")
          return [1, 2, 3]


      @task
      def total(numbers):
          return sum(numbers)


      @flow
      def pipeline():
          return total(load())


      assert pipeline() == 6
      assert len(attempts) == 2
      PY

      ${freePort}
      prefect server start --host 127.0.0.1 --port "$port" < /dev/null &
      trap 'kill %1' EXIT
      python ${page} "http://127.0.0.1:$port/" > page.html
      grep -q '<script' page.html
    '';

    mlflow = ''
      python - <<'PY'
      import mlflow
      from mlflow.telemetry.utils import is_telemetry_disabled
      from sklearn.datasets import load_iris
      from sklearn.linear_model import LogisticRegression

      # The bundle turns off the reports to MLflow's makers.
      assert is_telemetry_disabled()
      x, y = load_iris(return_X_y=True)
      with mlflow.start_run() as run:
          model = LogisticRegression(max_iter=1000).fit(x, y)
          mlflow.log_metric("accuracy", model.score(x, y))
          uri = mlflow.sklearn.log_model(model, name="model").model_uri
      assert mlflow.get_run(run.info.run_id).data.metrics["accuracy"] > 0.9
      assert (mlflow.sklearn.load_model(uri).predict(x) == model.predict(x)).all()
      PY

      ${freePort}
      mlflow server --host 127.0.0.1 --port "$port" --workers 1 &
      trap 'kill %1' EXIT
      python ${page} "http://127.0.0.1:$port/" > page.html
      grep -q '<script' page.html
    '';

    # The second run has nothing left to do, and a changed step runs only what
    # depends on it.
    targets = ''
      Rscript - <<'RSCRIPT'
      library(targets)
      write <- function(factor) {
        writeLines(c(
          "library(targets)",
          "tar_option_set(controller = crew::crew_controller_local(workers = 2))",
          "list(",
          "  tar_target(numbers, 1:3),",
          paste0("  tar_target(total, sum(numbers) * ", factor, "),"),
          "  tarchetypes::tar_map(list(power = 2:3), tar_target(raised, sum(numbers^power)))",
          ")"
        ), "_targets.R")
      }
      done <- function() with(tar_progress(), sort(name[progress == "completed"]))

      write(1)
      tar_make()
      stopifnot(length(done()) == 4, tar_read(total) == 6, tar_read(raised_3) == 36)
      stopifnot(inherits(tar_visnetwork(), "visNetwork"))
      tar_make()
      stopifnot(length(done()) == 0)
      write(2)
      stopifnot(identical(tar_outdated(), "total"))
      tar_make()
      stopifnot(identical(done(), "total"), tar_read(total) == 12)
      RSCRIPT
    '';
  };

  spark-bundle = {
    pyspark = local + ''
      python - <<'PY'
      from pyspark.sql import SparkSession

      spark = SparkSession.builder.master("local[1]").getOrCreate()
      assert spark.range(100).selectExpr("sum(id)").first()[0] == 4950

      # Through Arrow, without falling back to the slow way.
      spark.conf.set("spark.sql.execution.arrow.pyspark.enabled", True)
      spark.conf.set("spark.sql.execution.arrow.pyspark.fallback.enabled", False)
      assert spark.range(100).toPandas()["id"].sum() == 4950
      spark.stop()
      PY
    '';

    # nixpkgs' Spark has no Hive support, which sparklyr asks for by default.
    # Builds on a Mac share localhost, so each run needs a port of its own.
    # sparklyr now and then loses its connection while Spark starts: try again.
    sparklyr = local + ''
      Rscript - <<'RSCRIPT'
      library(sparklyr)
      connect <- function(attempts) {
        config <- list(
          sparklyr.connect.enablehivesupport = FALSE,
          sparklyr.gateway.port = sample(10000:29999, 1)
        )
        tryCatch(
          spark_connect(master = "local[1]", config = config),
          error = function(e) if (attempts > 1) connect(attempts - 1) else stop(e)
        )
      }
      sc <- connect(attempts = 5)
      stopifnot(sdf_nrow(sdf_len(sc, 100)) == 100)
      stopifnot(DBI::dbGetQuery(sc, "select 6 * 7 as answer")$answer == 42)
      library(arrow, warn.conflicts = FALSE)
      stopifnot(sum(dplyr::collect(sdf_len(sc, 100))$id) == 5050)
      spark_disconnect(sc)
      RSCRIPT
    '';

  };

  unstructured-data-bundle = {
    # Every language finds the same square in a picture, and Tesseract reads the
    # word in another one. OpenCV comes before PyTorch, which crashes on Macs if
    # each has its own OpenMP library.
    images = ''
      python - <<'PY'
      import albumentations
      import cv2
      import imageio.v3
      import numpy as np
      import pytesseract
      import skimage.measure
      import timm
      import torch
      from PIL import Image, ImageDraw, ImageFont
      from torchvision.transforms import v2

      square = Image.new("L", (120, 80))
      ImageDraw.Draw(square).rectangle((30, 20, 69, 59), fill=255)
      square.save("square.png")
      pixels = cv2.imread("square.png", cv2.IMREAD_GRAYSCALE)
      assert cv2.boundingRect(pixels) == (30, 20, 40, 40)
      region, = skimage.measure.regionprops(skimage.measure.label(pixels))
      assert region.bbox == (20, 30, 60, 70)
      assert (imageio.v3.imread("square.png") == pixels).all()
      flipped = albumentations.HorizontalFlip(p=1)(image=pixels)["image"]
      assert (flipped == pixels[:, ::-1]).all()

      # A model without its weights, which would be a download.
      model = timm.create_model("resnet18", pretrained=False, num_classes=3).eval()
      batch = v2.functional.to_image(square.convert("RGB"))
      with torch.no_grad():
          assert model(batch.float()[None]).shape == (1, 3)

      word = Image.new("RGB", (400, 120), "white")
      font = ImageFont.load_default(size=60)
      ImageDraw.Draw(word).text((40, 20), "Harvest", "black", font)
      word.save("word.png")
      assert pytesseract.image_to_string(word).strip() == "Harvest"
      PY

      Rscript - <<'RSCRIPT'
      square <- magick::image_read("square.png")
      size <- magick::image_info(magick::image_trim(square))
      stopifnot(size$width == 40, size$height == 40)
      stopifnot(sum(imager::load.image("square.png") > 0.5) == 1600)
      stopifnot(trimws(tesseract::ocr("word.png")) == "Harvest")
      RSCRIPT

      test "$(magick square.png -trim -format '%wx%h' info:)" = 40x40
      test "$(tesseract word.png - | head -n 1)" = Harvest
    '';

    # Both languages find the pitch of a tone that ffmpeg makes, and read a video.
    # The speech packages are only loaded: each needs a model.
    sound = ''
      ffmpeg -loglevel error -f lavfi -i sine=frequency=440:duration=1:sample_rate=16000 tone.wav
      ffmpeg -loglevel error -f lavfi -i testsrc=duration=1:size=64x48:rate=10 video.mp4

      python - <<'PY'
      import av
      import librosa
      import moviepy
      import noisereduce
      import numpy as np
      import pydub
      import soundfile
      import torchaudio
      from torchcodec.decoders import VideoDecoder

      sound, rate = librosa.load("tone.wav", sr=None)
      assert rate == 16000
      pitch = np.median(librosa.yin(sound, fmin=100, fmax=1000, sr=rate))
      assert abs(pitch - 440) < 5
      assert len(noisereduce.reduce_noise(y=sound, sr=rate)) == len(sound)
      assert soundfile.info("tone.wav").duration == 1
      assert pydub.AudioSegment.from_file("tone.wav").duration_seconds == 1
      assert torchaudio.load("tone.wav")[0].shape == (1, 16000)

      with av.open("video.mp4") as video:
          assert len(list(video.decode(video=0))) == 10
      assert len(VideoDecoder("video.mp4")) == 10
      assert moviepy.VideoFileClip("video.mp4").size == [64, 48]
      PY

      python -c 'import faster_whisper, speechbrain, whisper'
      ${withOnnxRuntime ''
        python - <<'PY'
        import pyannote.audio
        from pyannote.audio.telemetry.metrics import is_metrics_enabled

        # The bundle turns off the reports to pyannote's makers.
        assert not is_metrics_enabled()
        PY
      ''}

      Rscript - <<'RSCRIPT'
      tone <- tuneR::readWave("tone.wav")
      spectrum <- seewave::meanspec(tone, plot = FALSE)
      pitch <- spectrum[which.max(spectrum[, 2]), 1] * 1000
      stopifnot(abs(pitch - 440) < 20)
      RSCRIPT

      sox --info tone.wav | grep -q 16000
      whisper-cli --help &> /dev/null
    '';

    # Files that one language writes and the other reads.
    documents = ''
      python - <<'PY'
      import docx
      import matplotlib
      import pptx

      matplotlib.use("pdf")
      import matplotlib.pyplot as plt

      document = docx.Document()
      document.add_paragraph("The harvest was good.")
      table = document.add_table(rows=2, cols=2)
      for cell, text in zip(table._cells, ["fruit", "tons", "apples", "12"]):
          cell.text = text
      document.save("python.docx")

      slides = pptx.Presentation()
      slide = slides.slides.add_slide(slides.slide_layouts[0])
      slide.shapes.title.text = "The harvest"
      slides.save("python.pptx")

      figure = plt.figure()
      figure.text(0.1, 0.5, "The harvest was good.")
      figure.savefig("python.pdf")

      with open("page.html", "w") as file:
          file.write(
              "<html><body><nav>Home</nav><article><h1>Harvest</h1><p>"
              + "The harvest was good this year. " * 10
              + "</p></article></body></html>"
          )
      PY

      Rscript - <<'RSCRIPT'
      word <- officer::read_docx("python.docx")
      stopifnot("The harvest was good." %in% officer::docx_summary(word)$text)
      fruit <- docxtractr::docx_extract_tbl(docxtractr::read_docx("python.docx"))
      stopifnot(fruit$tons == "12")
      stopifnot(grepl("The harvest was good.", pdftools::pdf_text("python.pdf"), fixed = TRUE))
      page <- rvest::read_html("page.html")
      stopifnot(rvest::html_text(rvest::html_element(page, "h1")) == "Harvest")
      word <- officer::body_add_par(officer::read_docx(), "Written in R.")
      print(word, target = "r.docx")
      RSCRIPT

      # unstructured would download these two.
      export AUTO_DOWNLOAD_NLTK=false
      export NLTK_DATA=${
        pkgs.symlinkJoin {
          name = "nltk-data";
          paths = [
            pkgs.nltk-data.averaged-perceptron-tagger-eng
            pkgs.nltk-data.punkt-tab
          ];
        }
      }
      python - <<'PY'
      import os

      import camelot
      import docx
      import pdfplumber
      import pypdf
      import trafilatura
      from bs4 import BeautifulSoup
      from unstructured.partition.docx import partition_docx

      assert docx.Document("r.docx").paragraphs[-1].text == "Written in R."
      sentence = "The harvest was good."
      assert sentence in pypdf.PdfReader("python.pdf").pages[0].extract_text()
      with pdfplumber.open("python.pdf") as pdf:
          assert sentence in pdf.pages[0].extract_text()
      assert camelot.__version__
      # The bundle turns off the reports to unstructured's makers.
      assert os.environ["SCARF_NO_ANALYTICS"] == "true"
      assert "The harvest was good." in [str(part) for part in partition_docx("python.docx")]

      with open("page.html") as file:
          page = file.read()
      assert BeautifulSoup(page, "html.parser").h1.text == "Harvest"
      article = trafilatura.extract(page)
      assert "good this year" in article and "Home" not in article
      PY

      ${withOnnxRuntime ''
        python - <<'PY'
        import markitdown

        convert = markitdown.MarkItDown().convert
        assert "| apples | 12 |" in convert("python.docx").text_content
        assert "The harvest" in convert("python.pptx").text_content
        assert "The harvest was good." in convert("python.pdf").text_content
        PY
      ''}
      pdftotext python.pdf - | grep -q 'The harvest was good.'
    '';

    # With rules only: what has learnt from texts is a download.
    text = ''
      cat > texts.txt <<'TEXT'
      The harvest was good. The apples were sweet.
      TEXT

      python - <<'PY'
      import gensim
      import hdbscan
      import nltk
      import numpy as np
      import sentence_transformers
      import spacy

      with open("texts.txt") as file:
          text = file.read().strip()
      language = spacy.blank("en")
      language.add_pipe("sentencizer")
      assert [len(sentence) for sentence in language(text).sents] == [5, 5]
      words = nltk.tokenize.wordpunct_tokenize(text.lower())
      assert nltk.FreqDist(words)["the"] == 2
      dictionary = gensim.corpora.Dictionary([words])
      assert dictionary.cfs[dictionary.token2id["the"]] == 2

      points = np.random.default_rng(0).normal(size=(100, 2))
      points[50:] += 20
      assert len(set(hdbscan.HDBSCAN(min_cluster_size=20).fit_predict(points)) - {-1}) == 2
      PY

      Rscript - <<'RSCRIPT'
      text <- data.frame(text = readLines("texts.txt"))
      words <- tidytext::unnest_tokens(text, word, text)
      stopifnot(sum(words$word == "the") == 2)
      counts <- quanteda::dfm(quanteda::tokens(text$text))
      stopifnot(quanteda::colSums(counts)[["the"]] == 2)
      library(stm)
      library(text2vec)
      RSCRIPT
    '';
  };

  hermeval-bundle = {
    # A real evaluation: llama.cpp serves a very small model (MIT licence), and
    # hermeval finds that the weights it loaded are the ones in the spec. The
    # model only continues stories, so the prompts are plain text, not a chat, and
    # the first word it adds is the answer. It is sure of these two.
    run = ''
      ${tinyModel}
      cat > questions.jsonl <<'JSONL'
      {"question": "Once upon a time, there was a little", "answer": "girl"}
      {"question": "Once upon a", "answer": "time"}
      JSONL
      cat > run.toml <<TOML
      [local]
      endpoint = "http://127.0.0.1:$port/v1"
      dataset_path = "questions.jsonl"
      [engine]
      name = "llama.cpp"
      [model]
      name = "tiny"
      [dataset]
      name = "stories"
      [prompt]
      template = "{question}"
      render = "plain"
      [settings]
      temperature = 0.0
      max_tokens = 20
      cache_prompt = false
      [scoring]
      method = "regex"
      pattern = '^\s*(\w+)'
      [determinism]
      repeats = 2
      TOML

      hermeval pin run.toml
      hermeval check run.toml | tee check.txt
      grep -q "weights: the engine loaded the declared weights" check.txt
      grep -q "environment: pinned by commit" check.txt
      hermeval run run.toml --out results 2>&1 | tee run.txt
      grep -q "score 100.0%" run.txt
    '';
  };

  workstation-bundle = {
    # Runs a Python and an R block of an Org file, and loads Magit, which stops
    # without git. PATH has none of them here, as when Emacs is started from a
    # desktop, so Emacs must find the bundle's.
    emacs = ''
      cat > notes.org <<'ORG'
      #+begin_src python :results output
      import pandas
      print("python:", 6 * 7)
      #+end_src

      #+begin_src R :results output
      library(dplyr, warn.conflicts = FALSE)
      cat("R:", 6 * 7)
      #+end_src
      ORG

      emacs="$(command -v emacs)"
      PATH=${lib.makeBinPath [ pkgs.coreutils ]}:/bin "$emacs" --batch notes.org --eval '
        (progn
          (dolist (library (list "ess-site" "magit" "markdown-mode" "nix-mode" "poly-R"))
            (require (intern library)))
          (org-babel-do-load-languages (quote org-babel-load-languages)
                                       (quote ((python . t) (R . t))))
          (setq org-confirm-babel-evaluate nil)
          (org-babel-execute-buffer)
          (save-buffer))'
      grep -q "^: python: 42" notes.org
      grep -q "^: R: 42" notes.org
    '';

    # The add-ons are enabled, and jupyterlab-lsp finds a language server for each
    # language.
    jupyterlab = ''
      jupyter labextension list > extensions 2>&1
      cat extensions
      for extension in @jupyter-widgets/jupyterlab-manager @jupyterlab/git @jupyter-lsp/jupyterlab-lsp jupyterlab-jupytext nbdime-jupyterlab; do
        grep -q "$extension .*enabled.*OK" extensions
      done

      ${freePort}
      jupyter lab --no-browser --port="$port" --IdentityProvider.token= > server.log 2>&1 &
      python ${page} "http://127.0.0.1:$port/lab" > /dev/null || { cat server.log; exit 1; }
      python ${page} "http://127.0.0.1:$port/lsp/status" | tee status.json
      python - <<'PY'
      import json

      sessions = json.load(open("status.json"))["sessions"]
      assert {"pylsp", "r-languageserver"} <= set(sessions), sessions
      PY

      echo 'print(6 * 7)' > notebook.py
      jupytext --to ipynb --execute notebook.py
      grep -q '"42' notebook.ipynb
      sed 's/6 \* 7/6 * 8/' notebook.ipynb > other.ipynb
      nbdiff notebook.ipynb other.ipynb | grep -q "6 \* 8"
    '';

    # Quarto runs the bundle's Python and R, with their packages. It looks for
    # them with `which`, which the build sandbox does not have.
    quarto = ''
      PATH="$PATH:${lib.makeBinPath [ pkgs.which ]}"
      cat > python.qmd <<'QMD'
      ```{python}
      import pandas as pd
      print("python:", pd.Series([40, 2]).sum())
      ```
      QMD
      cat > r.qmd <<'QMD'
      ```{r}
      cat("R:", dplyr::pull(data.frame(x = 42), x))
      ```
      QMD
      # A kernel in the home directory, which does not start, is not used.
      export JUPYTER_DATA_DIR="$HOME/jupyter"
      mkdir -p "$JUPYTER_DATA_DIR/kernels/another"
      echo '{"argv": ["false"], "display_name": "Another", "language": "python"}' \
        > "$JUPYTER_DATA_DIR/kernels/another/kernel.json"
      for language in python r; do
        quarto render "$language.qmd" --to html
      done
      grep -q "python: 42" python.html
      grep -q "R: 42" r.html
    '';

    vscode = ''
      grep -aq -- --disable-updates "$(command -v code)"
      code --list-extensions | tr '[:upper:]' '[:lower:]' | sort > extensions
      sort > expected <<'LIST'
      ${lib.concatMapStringsSep "\n" lib.toLower
        (import ../bundles/workstation-bundle/system-packages.nix).vscodeExtensions
      }
      LIST
      diff expected extensions

      # The R formatter inside the extension is a program of this system.
      echo 'x<-1' > script.R
      ${pkgs.vscode-extensions.posit.air-vscode}/share/vscode/extensions/posit.air-vscode/bundled/bin/air format script.R
      grep -qx "x <- 1" script.R
    '';

  }
  // lib.optionalAttrs isDarwin {
    positron = ''
      # The bundle's command starts the package's, which has the settings.
      positron="$(grep -aoE '/nix/store/[^/]*-positron-[^/]*/bin/positron' "$(command -v positron)" | head -1)"
      r="$(dirname "$positron")/../libexec/r/R"
      # Positron accepts only R's shell script, not a compiled wrapper.
      head -c 2 "$r" | grep -q '#!'
      # With the libraries Positron gets, that R has the bundle's packages.
      eval "$(grep '^export R_LIBS_SITE=' "$positron")"
      "$r" --slave -e 'library(dplyr)'
    '';

  };
}
// lib.optionalAttrs isLinux {
  cuda-bundle = {
    # Compiles a program with nvcc and with CMake. There is no GPU here, so the
    # program has to start, find its libraries, and say that it has no driver.
    nvcc = ''
      mkdir project
      cd project
      cat > saxpy.cu <<'CUDA'
      #include <cublas_v2.h>
      #include <cstdio>
      #include <thrust/device_vector.h>

      __global__ void saxpy(int n, float a, const float *x, float *y) {
        int i = blockIdx.x * blockDim.x + threadIdx.x;
        if (i < n) y[i] = a * x[i] + y[i];
      }

      int main() {
        int devices = 0, version = 0;
        cudaError_t error = cudaGetDeviceCount(&devices);
        cublasGetVersion(nullptr, &version);
        std::printf("%d GPUs: %s\n", devices, cudaGetErrorString(error));
        if (error != cudaSuccess || devices == 0) return 3;

        thrust::device_vector<float> x(1000, 2.0f), y(1000, 1.0f);
        saxpy<<<4, 256>>>(1000, 3.0f, x.data().get(), y.data().get());
        cudaDeviceSynchronize();
        return y[999] == 7.0f ? 0 : 1;
      }
      CUDA
      cat > CMakeLists.txt <<'CMAKE'
      cmake_minimum_required(VERSION 3.25)
      project(saxpy LANGUAGES CXX CUDA)
      find_package(CUDAToolkit REQUIRED)
      add_executable(saxpy saxpy.cu)
      target_link_libraries(saxpy PRIVATE CUDA::cublas)
      CMAKE

      nvcc saxpy.cu -o saxpy -lcublas
      cmake -G Ninja -B build
      cmake --build build

      for program in ./saxpy build/saxpy; do
        status=0
        "$program" > output.txt || status=$?
        cat output.txt
        test "$status" = 3
        grep "driver" output.txt
      done
    '';
  };
}
// lib.optionalAttrs (isLinux && isx86_64) {
  gpu-bundle = {
    # Each library has its CUDA build, and all of them load in one Python. There
    # is no GPU here, so what they compute, they compute on the processor.
    frameworks = ''
      python - <<'PY'
      import torch
      import torchaudio
      import torchvision
      from transformers import GPT2Config, GPT2LMHeadModel

      assert torch.version.cuda == "12.9", torch.version.cuda
      assert torch.backends.cuda.is_built()
      boxes = torch.tensor([[0.0, 0.0, 9.0, 9.0], [0.0, 0.0, 8.0, 9.0]])
      assert torchvision.ops.nms(boxes, torch.tensor([0.9, 0.8]), 0.5).tolist() == [0]
      model = GPT2LMHeadModel(GPT2Config(n_embd=8, n_head=2, n_layer=1, vocab_size=16))
      assert model(torch.tensor([[1, 2, 3]])).logits.shape == (1, 3, 16)

      import keras
      import tensorflow as tf

      assert tf.test.is_built_with_cuda()
      assert keras.backend.backend() == "tensorflow"
      assert keras.ops.sum(keras.ops.ones((3, 4))) == 12

      import jax
      import jax_cuda12_plugin

      assert jax.grad(lambda x: x**3)(2.0) == 12

      import cupy
      import xgboost

      assert cupy.cuda.runtime.runtimeGetVersion() // 1000 == 12
      try:
          cupy.arange(3)
      except cupy.cuda.runtime.CUDARuntimeError as error:
          print(error)
      else:
          raise SystemExit("CuPy found a GPU")
      assert xgboost.build_info()["USE_CUDA"]
      PY
    '';
    tools = "nvtop --version";
  };

  llm-gpu-bundle = {
    # The packages have their CUDA builds.
    packages = ''
      python - <<'PY'
      import os
      from importlib.metadata import version
      from pathlib import Path

      import bitsandbytes
      import torch
      from xformers._cpp_lib import _build_metadata

      assert torch.version.cuda == "12.9", torch.version.cuda
      assert _build_metadata.cuda_version == 1209, _build_metadata.cuda_version
      assert list(Path(bitsandbytes.__file__).parent.glob("libbitsandbytes_cuda129*"))
      assert os.environ["UNSLOTH_DISABLE_STATISTICS"] == "1"
      print("Unsloth", version("unsloth"))
      PY
    '';

    train = tinyTraining;

    # Unsloth stops without a GPU, so it is told that there is one. That is enough
    # to load it, which changes parts of Transformers, TRL and PEFT, and fails if
    # their versions do not fit. It does not train.
    unsloth = ''
      python - <<'PY'
      from types import SimpleNamespace

      import torch

      memory = 8 * 1024**3
      gpu = SimpleNamespace(major=8, minor=0, total_memory=memory, name="none")
      torch.cuda.is_available = lambda: True
      torch.cuda.device_count = lambda: 1
      torch.cuda.current_device = lambda: 0
      torch.cuda.get_device_capability = lambda device=None: (gpu.major, gpu.minor)
      torch.cuda.get_device_properties = lambda device=None: gpu
      torch.cuda.is_bf16_supported = lambda including_emulation=True: True
      torch.cuda.memory.mem_get_info = lambda device=None: (memory, memory)
      torch._C._cuda_getCurrentRawStream = lambda device: 0

      from unsloth import FastLanguageModel

      assert FastLanguageModel.from_pretrained
      PY
    '';
  };
}
