{ pkgs, ... }:
let
  hpkgs = pkgs.haskell.packages.ghc910;
in
{
  languages.haskell = {
    enable = true;
    package = hpkgs.ghc;
    cabal.enable = true;
    lsp.enable = false;
  };

  packages = [
    hpkgs.haskell-language-server
    pkgs.racket
  ];

  scripts = {
    xiu-build = {
      description = "Build xiu with Cabal";
      exec = ''
        cd "$DEVENV_ROOT"
        exec racket scripts/build.rkt "$@"
      '';
    };

    xiu-check = {
      description = "Run cabal check and build with -Wall -Werror";
      exec = ''
        cd "$DEVENV_ROOT"
        exec racket scripts/check.rkt "$@"
      '';
    };

    xiu-test = {
      description = "Run unit tests and end-to-end CLI tests";
      exec = ''
        cd "$DEVENV_ROOT"
        exec racket scripts/test.rkt "$@"
      '';
    };

    xiu-clean = {
      description = "Remove build artifacts";
      exec = ''
        cd "$DEVENV_ROOT"
        exec racket scripts/clean.rkt "$@"
      '';
    };
  };
}
