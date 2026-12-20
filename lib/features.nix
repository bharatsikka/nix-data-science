# What each feature adds to a bundle. Features only set the options of
# options.nix, so they combine with each other and with the bundle's own.
{
  config,
  lib,
  pkgs,
  interpreters,
  ...
}:
let
  inherit (lib) mkIf mkMerge;
  python = interpreters.python config.environments.python.${config.python.environment};
in
{
  config = mkMerge [
    {
      assertions = [
        {
          assertion = config.jupyter.enable -> config.python.enable;
          message = "jupyter.enable needs python.enable: JupyterLab is a Python program";
        }
        {
          assertion = config.spark.enable -> config.python.enable;
          message = "spark.enable needs python.enable: Spark itself comes from PySpark";
        }
        {
          assertion = config.positron.enable -> config.r.enable;
          message = "positron.enable needs r.enable: the package is set up around the bundle's R";
        }
      ];
    }

    (mkIf config.jupyter.enable {
      python.packages = ps: [
        ps.jupyterlab
        ps.ipykernel
      ];
      r.packages = rp: [ rp.IRkernel ];
    })

    # Emacs speaks Python on its own; R needs ESS, also for Org source blocks.
    (mkIf (config.emacs.enable && config.r.enable) {
      emacs.packages = ep: [ ep.ess ];
    })

    (mkIf config.vscode.enable {
      vscode.extensions =
        ve:
        lib.optional config.python.enable ve.ms-python.python
        ++ lib.optional config.jupyter.enable ve.ms-toolsai.jupyter
        # The R extension does not start without it.
        ++ lib.optional config.r.enable ve.reditorsupport.r-syntax;
      # The R extension itself is added in mk-bundle.nix. It gets completion
      # and diagnostics from this package.
      r.packages = rp: [ rp.languageserver ];
    })

    (mkIf config.spark.enable {
      # PySpark's package contains all of Spark, so R uses that copy too:
      # one version, downloaded once.
      python.packages = ps: [ ps.pyspark ];
      r.packages = rp: [ rp.sparklyr ];
      tools = [ pkgs.java-bin ];
      env = {
        SPARK_HOME = "${python.pkgs.pyspark}/${python.sitePackages}/pyspark";
        JAVA_HOME = "${pkgs.jdk17_headless.home}";
      };
    })
  ];
}
