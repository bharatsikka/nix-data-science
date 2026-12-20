# Positron for macOS, from Posit's own builds, set up to find the bundle's R.
#
# nixpkgs' positron-bin has no Intel Mac build and does not know about an R
# that Nix provides. Positron also skips nixpkgs' R command when it looks for
# interpreters, because that is a compiled wrapper: it expects R's shell
# script. So the script goes on PATH here, and R_LIBS_SITE, which the
# compiled wrapper would have set, is set for Positron instead. Its updater is
# off, because it cannot write to the Nix store.
{
  lib,
  stdenvNoCC,
  fetchurl,
  undmg,
  makeWrapper,
  r,
}:
let
  version = "2026.09.1-2";
  sources = {
    aarch64-darwin = {
      arch = "arm64";
      hash = "sha256-+QIAnlikidPkath2DayaWw6pkeT4A/a69W5AMiVha8s=";
    };
    x86_64-darwin = {
      arch = "x64";
      hash = "sha256-Wsu0BTXQJ/xu+MsR+xG21pM8uzkAM3cPRiRCZgxuxco=";
    };
  };
  inherit (stdenvNoCC.hostPlatform) system;
  source = sources.${system} or (throw "positron: no build for ${system}");
in
stdenvNoCC.mkDerivation {
  pname = "positron";
  inherit version;

  src = fetchurl {
    url = "https://cdn.posit.co/positron/releases/mac/${source.arch}/Positron-${version}-${source.arch}.dmg";
    inherit (source) hash;
  };

  sourceRoot = ".";
  nativeBuildInputs = [
    undmg
    makeWrapper
  ];

  # Changing a file inside the app would break Apple's code signature.
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Applications" "$out/bin" "$out/libexec/r"
    cp -R Positron.app "$out/Applications/"
    ln -s ${r}/lib/R/bin/R "$out/libexec/r/R"
    libraries="$(${r}/bin/Rscript --vanilla -e 'cat(Sys.getenv("R_LIBS_SITE"))')"
    makeWrapper "$out/Applications/Positron.app/Contents/MacOS/Positron" "$out/bin/positron" \
      --prefix PATH : "$out/libexec/r" \
      --set R_LIBS_SITE "$libraries" \
      --add-flags --disable-updates
    runHook postInstall
  '';

  meta = {
    description = "Data science IDE for Python and R";
    homepage = "https://positron.posit.co/";
    license = lib.licenses.elastic20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames sources;
    mainProgram = "positron";
  };
}
