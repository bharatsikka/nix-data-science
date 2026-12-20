# A package older than nixpkgs': ggplot2 3.5, from overlays/r/ggplot2-3.nix.
{
  name = "older-ggplot2";
  description = "R 4.5 with ggplot2 3.5, from before its move to S7";

  r = {
    enable = true;
    environment = "r45-ggplot2-3";
    packages = rp: [
      rp.ggplot2
      rp.ggrepel
    ];
  };

  # ggrepel depends on ggplot2, and has to get the same one.
  tests.version = ''
    Rscript - <<'RSCRIPT'
    library(ggrepel)
    stopifnot(packageVersion("ggplot2") == "3.5.2", !isS4(ggplot()), is.list(ggplot()))
    ggsave("plot.pdf", ggplot(mtcars, aes(wt, mpg, label = rownames(mtcars))) + geom_text_repel())
    RSCRIPT
  '';
}
