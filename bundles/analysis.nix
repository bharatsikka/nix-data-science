# Everyday analysis in Python and R, with notebooks for both.
{ pkgs, ... }:
{
  name = "analysis";
  description = "Python and R for everyday data analysis, with JupyterLab";

  python = {
    enable = true;
    packages = ps: [
      ps.numpy
      ps.pandas
      ps.scipy
      ps.matplotlib
      ps.shiny
    ];
  };

  r = {
    enable = true;
    packages = rp: [
      rp.dplyr
      rp.ggplot2
      rp.readr
      rp.tidyr
      rp.rmarkdown
      rp.pdftools
    ];
  };

  jupyter.enable = true;

  tools = [
    pkgs.pandoc
    pkgs.ruff
  ];

  tests = {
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
      RSCRIPT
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
}
