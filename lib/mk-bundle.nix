# mkBundle { pkgs, modules }: one package with everything the modules
# declare. Besides the package it gives, as attributes:
#
#   .shell    the same as a `nix develop` shell
#   .tests    the bundle's tests, one derivation each
#   .config   the evaluated options, for other Nix code to read
#   .extend   the bundle with one more module:
#             analysis.extend { python.environment = "python312"; }
{ pkgs, modules }:
let
  inherit (pkgs) lib;
  interpreters = import ./interpreters.nix { inherit pkgs; };

  evaluated = lib.evalModules {
    modules = [
      (pkgs.path + "/nixos/modules/misc/assertions.nix")
      ./environments.nix
      ./options.nix
      ./features.nix
      { _module.args = { inherit pkgs interpreters; }; }
    ]
    ++ modules;
  };

  failed = builtins.filter (a: !a.assertion) evaluated.config.assertions;
  config =
    if failed == [ ] then
      evaluated.config
    else
      throw "bundle: ${lib.concatMapStringsSep "; " (a: a.message) failed}";

  python =
    (interpreters.python config.environments.python.${config.python.environment}).withPackages
      config.python.packages;
  rEnvironment = interpreters.r config.environments.r.${config.r.environment};
  r = rEnvironment.withPackages config.r.packages;

  # Kernels are part of the bundle. Nothing is registered in the user's home
  # directory, where a kernel outlives the environment it points to.
  kernels = pkgs.jupyter-kernel.create {
    definitions =
      lib.optionalAttrs config.python.enable {
        python3 = {
          displayName = "Python (${config.name})";
          language = "python";
          argv = [
            (lib.getExe python)
            "-m"
            "ipykernel_launcher"
            "-f"
            "{connection_file}"
          ];
          logo32 = null;
          logo64 = null;
        };
      }
      // lib.optionalAttrs config.r.enable {
        ir = {
          displayName = "R (${config.name})";
          language = "R";
          argv = [
            "${r}/bin/R"
            "--slave"
            "-e"
            "IRkernel::main()"
            "--args"
            "{connection_file}"
          ];
          logo32 = null;
          logo64 = null;
        };
      };
  };

  env = config.env // lib.optionalAttrs config.jupyter.enable { JUPYTER_PATH = "${kernels}"; };

  emacs = (pkgs.emacsPackagesFor config.emacs.package).withPackages config.emacs.packages;

  # nixpkgs writes the path of its plain R, which has none of the bundle's
  # packages, into this extension. It gets the bundle's R instead, for its
  # terminal too (by default radian).
  rExtension = pkgs.vscode-extensions.reditorsupport.r.override {
    R = r;
    radian = r;
    inherit (rEnvironment.rPackages) languageserver;
  };

  vscode = pkgs.vscode-with-extensions.override {
    vscode = config.vscode.package;
    vscodeExtensions = lib.unique (
      config.vscode.extensions pkgs.vscode-extensions ++ lib.optional config.r.enable rExtension
    );
  };

  languages = lib.optional config.python.enable python ++ lib.optional config.r.enable r;

  paths =
    languages
    ++ lib.optional config.emacs.enable emacs
    ++ lib.optional config.vscode.enable vscode
    ++ lib.optional config.positron.enable (pkgs.positron.override { inherit r; })
    ++ config.tools;

  bundle = pkgs.symlinkJoin {
    inherit (config) name;
    inherit paths;
    nativeBuildInputs = [ pkgs.makeBinaryWrapper ];

    # The variables travel with the programs, so `nix run` and
    # `nix profile install` behave like the shell.
    postBuild = ''
      for program in python python3 R Rscript jupyter jupyter-lab emacs code codium positron; do
        if [ -e "$out/bin/$program" ]; then
          target="$(readlink -f "$out/bin/$program")"
          rm "$out/bin/$program"
          arguments=(${
            lib.concatStringsSep " " (
              lib.mapAttrsToList (name: value: "--set-default ${name} ${lib.escapeShellArg value}") env
            )
          })
          # Editors look for languages and tools on PATH, and are often
          # started where PATH has no bundle.
          case "$program" in
            emacs | code | codium | positron)
              arguments+=(--prefix PATH : ${
                lib.escapeShellArg (lib.makeBinPath (languages ++ config.tools))
              })
              ;;
          esac
          # VS Code's updater would replace the app inside the Nix store, where
          # every other bundle uses the same copy. Positron's is off already.
          case "$program" in
            code | codium) arguments+=(--add-flags --disable-updates) ;;
          esac
          makeBinaryWrapper "$target" "$out/bin/$program" "''${arguments[@]}"
        fi
      done
    '';

    passthru = {
      inherit config;
      extend =
        module:
        import ./mk-bundle.nix {
          inherit pkgs;
          modules = modules ++ [ module ];
        };
      shell = pkgs.mkShellNoCC {
        name = "${config.name}-shell";
        packages = [ bundle ];
        shellHook = lib.concatStrings (
          lib.mapAttrsToList (name: value: ''
            export ${name}="''${${name}:-${value}}"
          '') env
        );
      };
      tests = lib.mapAttrs (
        name: script:
        pkgs.runCommand "${config.name}-test-${name}"
          {
            nativeBuildInputs = [ bundle ];
            # Jupyter and Spark talk to themselves over localhost.
            __darwinAllowLocalNetworking = true;
          }
          ''
            export HOME="$TMPDIR/home"
            mkdir -p "$HOME"
            ${script}
            touch "$out"
          ''
      ) config.tests;
    };

    meta = {
      inherit (config) description platforms;
    };
  };
in
bundle
