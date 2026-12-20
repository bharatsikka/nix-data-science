# Models in both languages, on the newest Python here.
{
  name = "machine-learning";
  description = "scikit-learn on Python 3.14, and ranger and glmnet in R";

  python = {
    enable = true;
    environment = "python314";
    packages = ps: [
      ps.pandas
      ps.scikit-learn
    ];
  };

  r = {
    enable = true;
    packages = rp: [
      rp.glmnet
      rp.ranger
    ];
  };

  jupyter.enable = true;

  tests = {
    python = ''
      python - <<'PY'
      import sys

      from sklearn.datasets import load_iris
      from sklearn.linear_model import LogisticRegression

      assert sys.version_info[:2] == (3, 14)
      x, y = load_iris(return_X_y=True)
      assert LogisticRegression(max_iter=1000).fit(x, y).score(x, y) > 0.9
      PY
    '';

    r = ''
      Rscript - <<'RSCRIPT'
      library(glmnet, quietly = TRUE)
      model <- ranger::ranger(Species ~ ., iris, seed = 1)
      stopifnot(model$prediction.error < 0.1)
      RSCRIPT
    '';
  };
}
