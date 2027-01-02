# From a bundle's lists to one package. The package also has `.shell`, for
# `nix develop`, and `.pythonPackages` and `.rPackages`, the sets its
# packages come from.
given: bundle:
let
  inherit (given.pkgs) lib;
  inherit (pkgs.stdenv.hostPlatform)
    isAarch64
    isDarwin
    isLinux
    isx86_64
    ;

  inherit
    (lib.evalModules {
      modules = [
        ./options.nix
        bundle
      ];
    })
    config
    ;

  find =
    what: set: name:
    set.${name} or (throw "bundle ${config.name}: no ${what} named ${name}");

  hasPython = config.python != null;
  hasR = config.r != null;
  hasJava = config.java != null;
  hasCuda = config.cuda != null;

  # With CUDA, everything that can use it is built for it, with the
  # environment's version.
  cudaEnvironment = (import ../environments/cuda-environments.nix).${config.cuda.environment};
  pkgs = if hasCuda then given.pkgs.pkgsCuda.${cudaEnvironment.package}.pkgs else given.pkgs;

  packagesOf =
    language:
    language.packages
    ++ lib.optionals (!(isLinux && isAarch64)) language.notOnArmLinux
    ++ lib.optionals (!(isDarwin && isx86_64)) language.notOnIntelMacs;
  hasPythonPackage = name: hasPython && builtins.elem name (packagesOf config.python);
  hasRPackage = name: hasR && builtins.elem name (packagesOf config.r);

  # An environment's interpreter, if it has the version the file says.
  interpreterOf =
    environment:
    let
      interpreter = pkgs.${environment.package};
    in
    if interpreter.version == environment.version then
      interpreter
    else
      throw "environments/: ${environment.package} is ${interpreter.version}, not ${environment.version}";

  # `replace.pandas = "pandas_3"` as an overlay.
  replacements =
    environment: final: _:
    lib.mapAttrs (_: version: final.${version}) (environment.replace or { });

  # Python: its own package set takes overlays. Without replacements it is
  # nixpkgs' own, so the public cache has it.
  pythonInterpreter =
    let
      environment = (import ../environments/python-environments.nix).${config.python.environment};
      interpreter = interpreterOf environment;
      self = interpreter.override {
        inherit self;
        packageOverrides = replacements environment;
      };
    in
    if environment ? replace then self else interpreter;

  python = pythonInterpreter.withPackages (
    packages: map (find "Python package" packages) (packagesOf config.python)
  );

  # R: nixpkgs takes only a plain set of changes. `fix` gives them the same
  # final and prev as overlays have, and passing R builds the packages for it.
  rEnvironment = (import ../environments/r-environments.nix).${config.r.environment};
  rInterpreter = interpreterOf rEnvironment;
  rPackages =
    let
      packagesWith =
        overrides:
        pkgs.rPackages.override {
          R = rInterpreter;
          inherit overrides;
        };
      byName = import ./by-name.nix {
        inherit lib;
        callPackageFrom = packages: lib.callPackageWith (pkgs // packages);
      };
      changes = lib.composeManyExtensions [
        (byName ../pkgs/r-packages/by-name)
        (import ../overlays/r-overlays.nix pkgs)
        (replacements rEnvironment)
      ];
    in
    lib.fix (final: packagesWith (changes final (packagesWith { })));

  r = pkgs.rWrapper.override {
    R = rInterpreter;
    packages = map (find "R package" rPackages) (packagesOf config.r);
    recommendedPackages = map (
      package: rPackages.${lib.removePrefix "r-" (lib.getName package)}
    ) pkgs.rWrapper.recommendedPackages;
  };

  # Java: nixpkgs' build of Azul's JDK, with the version and the download from
  # the environment. The recipe is the same for every Java.
  jdk =
    let
      environment = (import ../environments/java-environments.nix).${config.java.environment};
      inherit (pkgs.stdenv.hostPlatform) system;
    in
    pkgs.zulu17.override {
      gtkSupport = false;
      dists.${system} = {
        zuluVersion = environment.zulu;
        jdkVersion = environment.version;
        hash = environment.hashes.${system};
      };
    };

  # CUDA: nixpkgs' merged folder of the compiler and the libraries, with the C++
  # compiler that this nvcc supports, which is older than nixpkgs' own.
  cuda =
    let
      inherit (pkgs) cudaPackages;
    in
    if cudaPackages.cudaMajorMinorVersion == cudaEnvironment.version then
      {
        toolkit = cudaPackages.cudatoolkit;
        compiler = cudaPackages.backendStdenv.cc;
      }
    else
      throw "environments/: ${cudaEnvironment.package} is ${cudaPackages.cudaMajorMinorVersion}, not ${cudaEnvironment.version}";

  # CUDA programs need the machine's own NVIDIA driver, and programs from Nix do
  # not look for it where other Linux distributions have it. Only the driver's
  # libraries are linked: with the whole folder on the path, Nix's programs would
  # load the machine's C library and fail.
  findDriver = ''
    if [ -d /run/opengl-driver/lib ]; then # NixOS
      driver=/run/opengl-driver/lib
    elif [ -d /usr/lib/wsl/lib ]; then # Windows
      driver=/usr/lib/wsl/lib
    else
      driver="''${XDG_CACHE_HOME:-$HOME/.cache}/nix-data-science/nvidia-driver"
      mkdir -p "$driver"
      # An update of the driver leaves links to files that have gone.
      rm -f "$driver"/*.so*
      for folder in /usr/lib/${pkgs.stdenv.hostPlatform.parsed.cpu.name}-linux-gnu /usr/lib64 /usr/lib; do
        [ -e "$folder/libcuda.so.1" ] || continue
        ln -sf "$folder"/libcuda*.so* "$folder"/libnvidia*.so* "$driver/"
        break
      done
    fi
    export LD_LIBRARY_PATH="$driver''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    unset driver folder
  '';

  languages =
    lib.optional hasPython python
    ++ lib.optional hasR r
    ++ lib.optional hasJava (pkgs.callPackage ../pkgs/java-bin.nix { inherit jdk; })
    ++ lib.optionals hasCuda [
      cuda.toolkit
      cuda.compiler
    ];

  # Editors are set up for the bundle's languages. Every other tool is
  # nixpkgs' own.
  withExtensions =
    vscode:
    pkgs.vscode-with-extensions.override {
      inherit vscode;
      vscodeExtensions = map extension config.system.vscodeExtensions;
    };

  extension =
    name:
    if name == "reditorsupport.r" && hasR then
      # nixpkgs writes the path of its plain R, which has none of the bundle's
      # packages, into this extension, also for its terminal (radian).
      pkgs.vscode-extensions.reditorsupport.r.override {
        R = r;
        radian = r;
        inherit (rPackages) languageserver;
      }
    else
      lib.attrByPath (lib.splitString "." name)
        (throw "bundle ${config.name}: no VS Code extension named ${name}")
        pkgs.vscode-extensions;

  editors = {
    emacs = (pkgs.emacsPackagesFor pkgs.emacs).withPackages (
      packages: map (find "Emacs package" packages) config.system.emacsPackages
    );
    positron =
      if hasR then
        pkgs.positron.override { inherit r; }
      else
        throw "bundle ${config.name}: positron needs R in the bundle";
    vscode = withExtensions pkgs.vscode;
    vscodium = withExtensions pkgs.vscodium;
  };

  toolNames =
    config.system.tools
    ++ lib.optionals isLinux config.system.linux
    ++ lib.optionals isDarwin config.system.darwin
    ++ lib.optionals (!(isDarwin && isx86_64)) config.system.notOnIntelMacs;
  chosen = lib.partition (name: editors ? ${name}) toolNames;
  tools = map (
    name:
    lib.attrByPath (lib.splitString "." name) (throw "bundle ${config.name}: no program named ${name}")
      pkgs
  ) chosen.wrong;

  # Kernels are part of the bundle. Nothing is registered in the user's home
  # directory, where a kernel outlives the environment it points to.
  kernel = displayName: language: argv: {
    inherit displayName language argv;
    logo32 = null;
    logo64 = null;
  };
  kernels = pkgs.jupyter-kernel.create {
    definitions =
      lib.optionalAttrs (hasPythonPackage "ipykernel") {
        python3 = kernel "Python (${config.name})" "python" [
          (lib.getExe python)
          "-m"
          "ipykernel_launcher"
          "-f"
          "{connection_file}"
        ];
      }
      // lib.optionalAttrs (hasRPackage "IRkernel") {
        ir = kernel "R (${config.name})" "R" [
          "${r}/bin/R"
          "--slave"
          "-e"
          "IRkernel::main()"
          "--args"
          "{connection_file}"
        ];
      };
  };

  variables =
    # Programs from Nix do not find the languages of other Linux distributions,
    # and R then warns about en_US.UTF-8.
    lib.optionalAttrs isLinux {
      LOCALE_ARCHIVE = "${pkgs.glibcLocales}/lib/locale/locale-archive";
    }
    // lib.optionalAttrs (hasPythonPackage "jupyterlab") { JUPYTER_PATH = "${kernels}"; }
    // lib.optionalAttrs hasJava { JAVA_HOME = "${jdk.home}"; }
    # nvcc looks for headers and libraries next to itself, where nixpkgs has
    # only its own. The other two are for CMake and for Python packages.
    // lib.optionalAttrs hasCuda {
      CUDA_HOME = "${cuda.toolkit}";
      CUDAToolkit_ROOT = "${cuda.toolkit}";
      NVCC_PREPEND_FLAGS = "-I${cuda.toolkit}/include -L${cuda.toolkit}/lib";
    }
    # Otherwise each report sends its size, the system and the versions to
    # ydata's server. Set it to an empty value to send them.
    // lib.optionalAttrs (hasPythonPackage "ydata-profiling") { YDATA_PROFILING_NO_ANALYTICS = "1"; }
    # `ray start` reports its use to Ray's makers. Set it to 1 to allow that.
    // lib.optionalAttrs (hasPythonPackage "ray") { RAY_USAGE_STATS_ENABLED = "0"; }
    # MLflow and Prefect's server report theirs too. Set them the other way
    # around to allow that.
    // lib.optionalAttrs (hasPythonPackage "mlflow") { MLFLOW_DISABLE_TELEMETRY = "true"; }
    // lib.optionalAttrs (hasPythonPackage "prefect") { PREFECT_SERVER_ANALYTICS_ENABLED = "false"; }
    # So do Gradio's apps and Hugging Face's libraries.
    // lib.optionalAttrs (hasPythonPackage "gradio") { GRADIO_ANALYTICS_ENABLED = "False"; }
    // lib.optionalAttrs (hasPythonPackage "transformers") { HF_HUB_DISABLE_TELEMETRY = "1"; }
    # pyannote counts the models and the length of the files. Importing
    # unstructured reports its version and the kind of machine.
    // lib.optionalAttrs (hasPythonPackage "pyannote-audio") { PYANNOTE_METRICS_ENABLED = "false"; }
    // lib.optionalAttrs (hasPythonPackage "unstructured") { SCARF_NO_ANALYTICS = "true"; }
    # Unsloth downloads a file for each model it loads, by which its makers count
    # the kinds of machines. Unset it to allow that.
    // lib.optionalAttrs (hasPythonPackage "unsloth") { UNSLOTH_DISABLE_STATISTICS = "1"; }
    # On Macs, PyTorch has its own copy of the OpenMP library. Python crashes when
    # OpenCV or scikit-learn has loaded nixpkgs' before it, so all get that one.
    // lib.optionalAttrs (isDarwin && hasPythonPackage "torch") {
      DYLD_LIBRARY_PATH = "${pkgs.linkFarm "libomp" {
        "libomp.dylib" = "${pkgs.llvmPackages.openmp}/lib/libomp.dylib";
      }}";
    }
    # PySpark contains all of Spark, so sparklyr uses that copy too.
    // lib.optionalAttrs (hasPythonPackage "pyspark") {
      SPARK_HOME =
        if hasJava then
          "${pythonInterpreter.pkgs.pyspark}/${pythonInterpreter.sitePackages}/pyspark"
        else
          throw "bundle ${config.name}: pyspark needs Java in the bundle";
    };

  package = pkgs.symlinkJoin {
    inherit (config) name;
    paths = languages ++ map (name: editors.${name}) chosen.right ++ tools;
    nativeBuildInputs = [ pkgs.makeBinaryWrapper ];

    # The variables travel with the programs, so `nix run` and
    # `nix profile install` behave like the shell.
    postBuild = ''
      for program in python python3 R Rscript cmake gradio jupyter jupyter-lab jupytext mlflow nvcc pandas_profiling prefect pyannote-audio quarto ray ydata_profiling emacs code codium positron; do
        [ -e "$out/bin/$program" ] || continue
        target="$(readlink -f "$out/bin/$program")"
        rm "$out/bin/$program"
        arguments=(${
          lib.concatStringsSep " " (
            lib.mapAttrsToList (name: value: "--set-default ${name} ${lib.escapeShellArg value}") variables
          )
        })
        # Editors look for languages and tools on PATH, and are often started
        # where PATH has no bundle.
        case "$program" in
          emacs | code | codium | positron)
            arguments+=(--prefix PATH : ${lib.escapeShellArg (lib.makeBinPath (languages ++ tools))})
            ;;
        esac
        # VS Code's updater would replace the app inside the Nix store, where
        # every other bundle uses the same copy. Positron's is off already.
        case "$program" in
          code | codium) arguments+=(--add-flags --disable-updates) ;;
        esac
        makeBinaryWrapper "$target" "$out/bin/$program" "''${arguments[@]}"
      done
    '';

    passthru = {
      inherit rPackages;
      pythonPackages = pythonInterpreter.pkgs;
      shell = pkgs.mkShellNoCC {
        name = "${config.name}-shell";
        packages = [ package ];
        shellHook =
          lib.concatStrings (
            lib.mapAttrsToList (name: value: ''
              export ${name}="''${${name}:-${value}}"
            '') variables
          )
          + lib.optionalString hasCuda findDriver;
      };
    };

    meta.platforms = config.systems;
  };
in
package
