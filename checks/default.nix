# Everything `nix flake check` runs.
{
  bundles,
  mkBundle,
  pkgs,
}:
let
  inherit (pkgs) lib;

  # A script that runs with a bundle's programs on PATH.
  run =
    name: bundle: script:
    pkgs.runCommand name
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
      '';

  # bundles.nix: `spark-bundle.pyspark` becomes the check spark-bundle-pyspark.
  bundleChecks = lib.concatMapAttrs (
    bundle:
    lib.mapAttrs' (
      test: script:
      lib.nameValuePair "${bundle}-${test}" (run "${bundle}-${test}" bundles.${bundle} script)
    )
  ) (import ./bundles.nix { inherit lib pkgs; });

  # Every environment loads the versions its file says.
  pythonEnvironments = lib.mapAttrs' (
    environment:
    {
      version,
      replace ? { },
      ...
    }:
    let
      packages = builtins.attrNames replace;
      bundle = mkBundle {
        name = environment;
        python = { inherit environment packages; };
      };
    in
    lib.nameValuePair "environment-${environment}" (
      run "environment-${environment}" bundle ''
        python - <<'PY'
        import platform
        from importlib.metadata import version

        assert platform.python_version() == "${version}"
        ${lib.concatMapStrings (name: ''
          assert version("${name}") == "${bundle.pythonPackages.${replace.${name}}.version}"
        '') packages}
        PY
      ''
    )
  ) (import ../environments/python-environments.nix);

  rEnvironments = lib.mapAttrs' (
    environment:
    {
      version,
      replace ? { },
      ...
    }:
    let
      packages = builtins.attrNames replace;
      bundle = mkBundle {
        name = environment;
        r = {
          inherit environment;
          packages = packages ++ [ "jsonlite" ];
        };
      };
    in
    lib.nameValuePair "environment-${environment}" (
      run "environment-${environment}" bundle ''
        Rscript - <<'RSCRIPT'
        stopifnot(getRversion() == "${version}", jsonlite::fromJSON("[42]") == 42)
        ${lib.concatMapStrings (name: ''
          stopifnot(packageVersion("${name}") == "${bundle.rPackages.${replace.${name}}.version}")
        '') packages}
        # R packages work only with the minor version of R they were built for.
        stopifnot(startsWith(installed.packages()[, "Built"], "${lib.versions.majorMinor version}"))
        RSCRIPT
      ''
    )
  ) (import ../environments/r-environments.nix);

  javaEnvironments = lib.mapAttrs' (
    environment:
    { version, ... }:
    lib.nameValuePair "environment-${environment}" (
      run "environment-${environment}"
        (mkBundle {
          name = environment;
          java = { inherit environment; };
        })
        ''
          cat > Version.java <<'JAVA'
          class Version {
            public static void main(String[] arguments) {
              System.out.println(System.getProperty("java.version"));
            }
          }
          JAVA
          javac Version.java
          test "$(java Version)" = "${version}"
        ''
    )
  ) (import ../environments/java-environments.nix);

  cudaEnvironments = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux (
    lib.mapAttrs' (
      environment:
      { version, ... }:
      lib.nameValuePair "environment-${environment}" (
        run "environment-${environment}" (mkBundle {
          name = environment;
          cuda = { inherit environment; };
        }) ''nvcc --version | grep -F "release ${version},"''
      )
    ) (import ../environments/cuda-environments.nix)
  );

  # A mistake in a bundle has to stop the build.
  refused = bundle: !(builtins.tryEval (mkBundle bundle).drvPath).success;
  mistakes = {
    "a misspelt name" = {
      name = "bundle";
      pyhton = { };
    };
    "an environment that does not exist" = {
      name = "bundle";
      python.environment = "python27";
    };
    "a Python package that does not exist" = {
      name = "bundle";
      python = {
        environment = "python313";
        packages = [ "pnadas" ];
      };
    };
    "an R package that does not exist" = {
      name = "bundle";
      r = {
        environment = "r45";
        packages = [ "dpylr" ];
      };
    };
    "PySpark without Java" = {
      name = "bundle";
      python = {
        environment = "python313";
        packages = [ "pyspark" ];
      };
    };
    "Positron without R" = {
      name = "bundle";
      system.tools = [ "positron" ];
    };
  };
  accepted = builtins.attrNames (lib.filterAttrs (_: bundle: !refused bundle) mistakes);
in
bundleChecks
// pythonEnvironments
// rEnvironments
// javaEnvironments
// cudaEnvironments
// {
  mistakes =
    if accepted == [ ] then
      pkgs.runCommand "mistakes" { } "touch $out"
    else
      throw "not refused: ${lib.concatStringsSep ", " accepted}";

  # flake.nix and flake.lock name the same commits as pin.json. Flakes cannot
  # read their inputs from another file, so flake.nix has them too.
  pin =
    let
      pins = lib.importJSON ../pin.json;
      lock = lib.importJSON ../flake.lock;
      flake = builtins.readFile ../flake.nix;
      locked = name: lock.nodes.${lock.nodes.root.inputs.${name}}.locked;
      differ =
        lib.optional (
          !lib.hasInfix ''inputs.nixpkgs.url = "github:NixOS/nixpkgs/${pins.nixpkgs.rev}";'' flake
        ) "the nixpkgs commit in flake.nix"
        ++ lib.optional (
          !lib.hasInfix ''inputs.hermeval.url = "github:bharatsikka/hermeval/${pins.hermeval.tag}";'' flake
        ) "hermeval's tag in flake.nix"
        ++
          lib.concatMap
            (
              name:
              lib.optional (
                (locked name).rev != pins.${name}.rev || (locked name).narHash != pins.${name}.narHash
              ) "${name} in flake.lock"
            )
            [
              "nixpkgs"
              "hermeval"
            ];
    in
    if differ == [ ] then
      pkgs.runCommand "pin" { } "touch $out"
    else
      throw "not as in pin.json: ${lib.concatStringsSep ", " differ}";

  lint =
    pkgs.runCommand "lint"
      {
        nativeBuildInputs = [
          pkgs.deadnix
          pkgs.nixfmt
          pkgs.statix
        ];
        src = lib.fileset.toSource {
          root = ../.;
          fileset = lib.fileset.fileFilter (file: file.hasExt "nix") ../.;
        };
      }
      ''
        find "$src" -name '*.nix' -print0 | xargs -0 nixfmt --check
        statix check "$src"
        deadnix --fail "$src"
        touch "$out"
      '';
}
