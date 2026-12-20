# What a bundle can declare. The module system checks the types, merges
# several modules into one bundle, and refuses an option that is misspelt.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkEnableOption mkOption types;

  # `ps: [ ps.numpy ]`, as withPackages takes it. Two modules that both set
  # one are merged: the bundle gets the packages of both.
  packagesFrom =
    example:
    mkOption {
      type = types.functionTo (types.listOf types.package);
      default = _: [ ];
      defaultText = lib.literalExpression "_: [ ]";
      example = lib.literalExpression example;
      description = "Packages, chosen from the package set given as the argument.";
    };
in
{
  options = {
    name = mkOption {
      type = types.strMatching "[a-z][a-z0-9-]*";
      description = "The bundle's name, used for its store path.";
    };

    description = mkOption {
      type = types.str;
      default = "";
      description = "One line on what the bundle is for.";
    };

    platforms = mkOption {
      type = types.listOf types.str;
      default = lib.platforms.unix;
      defaultText = lib.literalExpression "lib.platforms.unix";
      description = "The systems the bundle supports. The flake leaves it out on others.";
    };

    python = {
      enable = mkEnableOption "Python";
      environment = mkOption {
        type = types.enum (builtins.attrNames config.environments.python);
        default = "python313";
        example = "python312";
        description = "Which Python environment to use, by name.";
      };
      packages = packagesFrom "ps: [ ps.numpy ps.pandas ]";
    };

    r = {
      enable = mkEnableOption "R";
      environment = mkOption {
        type = types.enum (builtins.attrNames config.environments.r);
        default = "r45";
        example = "r44";
        description = "Which R environment to use, by name.";
      };
      packages = packagesFrom "rp: [ rp.dplyr rp.ggplot2 ]";
    };

    jupyter.enable = mkEnableOption "JupyterLab, with a kernel for each language in the bundle";

    spark.enable = mkEnableOption "Apache Spark, shared by PySpark and sparklyr";

    positron.enable = mkEnableOption "the Positron IDE, set up to find the bundle's R (macOS only)";

    emacs = {
      enable = mkEnableOption "Emacs, set up to find the bundle's Python and R";
      package = mkOption {
        type = types.package;
        default = pkgs.emacs;
        defaultText = lib.literalExpression "pkgs.emacs";
        example = lib.literalExpression "pkgs.emacs-nox";
        description = "The Emacs to use.";
      };
      packages = packagesFrom "ep: [ ep.magit ]";
    };

    vscode = {
      enable = mkEnableOption "VS Code, with extensions for the bundle's languages";
      package = mkOption {
        type = types.package;
        default = pkgs.vscode;
        defaultText = lib.literalExpression "pkgs.vscode";
        example = lib.literalExpression "pkgs.vscodium";
        description = "The VS Code to use.";
      };
      extensions = packagesFrom "ve: [ ve.jnoortheen.nix-ide ]";
    };

    tools = mkOption {
      type = types.listOf types.package;
      default = [ ];
      example = lib.literalExpression "[ pkgs.git ]";
      description = "Other programs to put in the bundle.";
    };

    env = mkOption {
      type = types.attrsOf types.str;
      default = { };
      description = "Environment variables for the bundle's programs. A value the user has already set wins.";
    };

    tests = mkOption {
      type = types.attrsOf types.lines;
      default = { };
      description = "Shell scripts that `nix flake check` runs with only the bundle on PATH.";
    };
  };
}
