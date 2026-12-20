# R's pdftools does not build as nixpkgs has it: poppler's pkg-config file
# requires poppler-data's, which is not among the build's inputs.
pkgs: _: prev: {
  pdftools = prev.pdftools.overrideAttrs (old: {
    nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.poppler_data ];
  });
}
