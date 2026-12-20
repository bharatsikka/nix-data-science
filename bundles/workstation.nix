# A desk for data work: everything in `analysis`, with Emacs and VS Code on
# every system, and the Positron IDE on Macs.
{ lib, pkgs, ... }:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin;
in
{
  imports = [ ./analysis.nix ];

  name = lib.mkForce "workstation";
  description = lib.mkForce "The analysis bundle with Emacs and VS Code, and Positron on Macs";

  positron.enable = isDarwin;
  vscode.enable = true;

  emacs = {
    enable = true;
    packages = ep: [
      ep.magit
      ep.markdown-mode
      ep.nix-mode
      ep.poly-R
    ];
  };

  r.packages = rp: [
    rp.devtools
    rp.testthat
    rp.lintr
  ];

  tools = [
    pkgs.git
    pkgs.gh
    pkgs.jq
    pkgs.ripgrep
  ];

  # `analysis` already tests the rest.
  tests = lib.mkForce (
    {
      # Runs a Python and an R block of an Org file, and loads Magit, which
      # stops without git. PATH has none of them here, as when Emacs is started
      # from a desktop, so Emacs must find the bundle's.
      emacs = ''
        cat > notes.org <<'ORG'
        #+begin_src python :results output
        import pandas
        print("python:", 6 * 7)
        #+end_src

        #+begin_src R :results output
        library(dplyr, warn.conflicts = FALSE)
        cat("R:", 6 * 7)
        #+end_src
        ORG

        emacs="$(command -v emacs)"
        PATH=${lib.makeBinPath [ pkgs.coreutils ]}:/bin "$emacs" --batch notes.org --eval '
          (progn
            (dolist (library (list "ess-site" "magit" "markdown-mode" "nix-mode" "poly-R"))
              (require (intern library)))
            (org-babel-do-load-languages (quote org-babel-load-languages)
                                         (quote ((python . t) (R . t))))
            (setq org-confirm-babel-evaluate nil)
            (org-babel-execute-buffer)
            (save-buffer))'
        grep -q "^: python: 42" notes.org
        grep -q "^: R: 42" notes.org
      '';

      vscode = ''
        grep -aq -- --disable-updates "$(command -v code)"
        code --list-extensions > extensions
        for extension in ms-python.python ms-toolsai.jupyter reditorsupport.r reditorsupport.r-syntax; do
          grep -qi "^$extension$" extensions
        done
      '';
    }
    // lib.optionalAttrs isDarwin {
      positron = ''
        # The bundle's command starts the package's, which has the settings.
        positron="$(grep -aoE '/nix/store/[^/]*-positron-[^/]*/bin/positron' "$(command -v positron)" | head -1)"
        r="$(dirname "$positron")/../libexec/r/R"
        # Positron accepts only R's shell script, not a compiled wrapper.
        head -c 2 "$r" | grep -q '#!'
        # With the libraries Positron gets, that R has the bundle's packages.
        eval "$(grep '^export R_LIBS_SITE=' "$positron")"
        "$r" --slave -e 'library(dplyr)'
      '';
    }
  );
}
