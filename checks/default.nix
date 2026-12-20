# Everything `nix flake check` runs.
{
  pkgs,
  self,
  bundles,
}:
let
  inherit (pkgs) lib;
  mk = modules: self.lib.mkBundle { inherit pkgs modules; };

  # name-test for every test a bundle declares.
  bundleTests = lib.concatMapAttrs (
    bundle: package: lib.mapAttrs' (test: lib.nameValuePair "${bundle}-${test}") package.tests
  ) bundles;

  # True when evaluating the bundle stops with an error.
  refused = module: !(builtins.tryEval (mk [ module ]).drvPath).success;

  # What the builder promises, checked by evaluation alone.
  promises = {
    "a minimal bundle evaluates" =
      !refused {
        name = "minimal";
        python.enable = true;
      };
    "a misspelt option is refused" = refused {
      name = "typo";
      pyhton.enable = true;
    };
    "a bad name is refused" = refused { name = "Not a name"; };
    "Jupyter without Python is refused" = refused {
      name = "jupyter-only";
      jupyter.enable = true;
    };
    "Spark without Python is refused" = refused {
      name = "spark-only";
      r.enable = true;
      spark.enable = true;
    };
    "modules merge their packages" =
      let
        merged = mk [
          {
            name = "merged";
            python.enable = true;
            python.packages = ps: [ ps.numpy ];
          }
          { python.packages = ps: [ ps.pandas ]; }
        ];
        names = map lib.getName (merged.config.python.packages pkgs.python3Packages);
      in
      lib.all (name: lib.elem name names) [
        "numpy"
        "pandas"
      ];
    "an unknown environment is refused" = refused {
      name = "unknown";
      python.enable = true;
      python.environment = "python27";
    };
    "a bundle can define its own environment" =
      !refused (
        { pkgs, ... }:
        {
          name = "own-environment";
          environments.python.mine = {
            interpreter = pkgs.python313;
            overlays = [ (_: prev: { mine = prev.numpy; }) ];
          };
          python = {
            enable = true;
            environment = "mine";
            packages = ps: [ ps.mine ];
          };
        }
      );
    "extend changes the environment" =
      (bundles.analysis.extend { python.environment = "python312"; }).config.python.environment
      == "python312";
    "the template evaluates" =
      (builtins.tryEval (mk [ ../templates/project/bundle.nix ]).drvPath).success;
  }
  // everyEnvironment;

  # Each environment in environments/ gives a bundle that evaluates.
  everyEnvironment = lib.concatMapAttrs (
    language: environments:
    lib.mapAttrs' (
      environment: _:
      lib.nameValuePair "${language} environment ${environment} evaluates" (
        !refused {
          name = "environment";
          ${language} = {
            enable = true;
            inherit environment;
          };
        }
      )
    ) environments
  ) bundles.analysis.config.environments;

  broken = builtins.attrNames (lib.filterAttrs (_: holds: !holds) promises);
in
bundleTests
// {
  builder =
    if broken == [ ] then
      pkgs.runCommand "builder-promises" { } "touch $out"
    else
      throw "broken promises: ${lib.concatStringsSep ", " broken}";

  lint =
    pkgs.runCommand "lint"
      {
        nativeBuildInputs = [
          pkgs.nixfmt
          pkgs.statix
          pkgs.deadnix
        ];
      }
      ''
        find ${self} -name '*.nix' -print0 | xargs -0 nixfmt --check
        statix check ${self}
        deadnix --fail ${self}
        touch "$out"
      '';
}
