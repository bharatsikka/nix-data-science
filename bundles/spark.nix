# One Apache Spark for Python and R.
{
  name = "spark";
  description = "PySpark and sparklyr on the same Spark, with its Java";

  python.enable = true;
  r = {
    enable = true;
    packages = rp: [ rp.dplyr ];
  };
  spark.enable = true;

  tests =
    let
      # The build sandbox has no network, so Spark must not look up the
      # machine's own name.
      local = ''
        export SPARK_LOCAL_IP=127.0.0.1 SPARK_LOCAL_HOSTNAME=localhost
      '';
    in
    {
      pyspark = local + ''
        python - <<'PY'
        from pyspark.sql import SparkSession

        spark = SparkSession.builder.master("local[1]").getOrCreate()
        assert spark.range(100).selectExpr("sum(id)").first()[0] == 4950
        spark.stop()
        PY
      '';

      # nixpkgs' Spark has no Hive support, which sparklyr asks for by default.
      sparklyr = local + ''
        Rscript - <<'RSCRIPT'
        library(sparklyr)
        sc <- spark_connect(master = "local[1]", config = list(sparklyr.connect.enablehivesupport = FALSE))
        stopifnot(sdf_nrow(sdf_len(sc, 100)) == 100)
        spark_disconnect(sc)
        RSCRIPT
      '';
    };
}
