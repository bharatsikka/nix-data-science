# What a bundle may say, and of which type. A misspelt name stops the build.
{ config, lib, ... }:
let
  inherit (lib) mkOption types;

  names =
    description:
    mkOption {
      type = types.listOf types.str;
      default = [ ];
      inherit description;
    };

  language =
    title: environments:
    mkOption {
      type = types.nullOr (
        types.submodule {
          options = {
            environment = mkOption {
              type = types.enum (builtins.attrNames environments);
              description = "A name from environments/.";
            };
            packages = names "${title} packages, by their names in nixpkgs.";
            notOnArmLinux = names "More packages, for every system but ARM Linux.";
            notOnIntelMacs = names "More packages, for every system but Intel Macs.";
          };
        }
      );
      default = null;
      description = "${title}. Leave it out for a bundle without ${title}.";
    };

  # One without lists of packages.
  onlyEnvironment =
    title: environments:
    mkOption {
      type = types.nullOr (
        types.submodule {
          options.environment = mkOption {
            type = types.enum (builtins.attrNames environments);
            description = "A name from environments/.";
          };
        }
      );
      default = null;
      description = "${title}. Leave it out for a bundle without ${title}.";
    };
in
{
  options = {
    name = mkOption {
      type = types.strMatching "[a-z][a-z0-9-]*";
      description = "The bundle's name.";
    };

    systems = mkOption {
      type = types.listOf types.str;
      default = if config.cuda == null then lib.platforms.unix else lib.platforms.linux;
      description = "The systems it is for. NVIDIA has CUDA for Linux only.";
    };

    python = language "Python" (import ../environments/python-environments.nix);
    r = language "R" (import ../environments/r-environments.nix);

    java = onlyEnvironment "Java" (import ../environments/java-environments.nix);

    cuda = onlyEnvironment "CUDA" (import ../environments/cuda-environments.nix);

    system = {
      tools = names "Programs, by their names in nixpkgs.";
      linux = names "Programs on Linux only.";
      darwin = names "Programs on Macs only.";
      notOnIntelMacs = names "Programs for every system but Intel Macs.";
      emacsPackages = names "Packages for Emacs, if `emacs` is one of the tools.";
      vscodeExtensions = names "Extensions for VS Code, if `vscode` is one of the tools.";
    };
  };
}
