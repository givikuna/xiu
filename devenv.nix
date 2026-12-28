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
  ];
}
