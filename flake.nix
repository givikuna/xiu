{
  description = "xiu - Declarative project switcher written in Haskell";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      forAllSystems =
        f:
        nixpkgs.lib.genAttrs supportedSystems (
          system:
          f {
            inherit system;
            pkgs = import nixpkgs {
              inherit system;
              overlays = [ self.overlays.default ];
            };
          }
        );
    in
    {
      overlays.default = final: prev: {
        xiu = (final.haskellPackages.callCabal2nix "xiu" ./. { }).overrideAttrs (old: {
          meta = (old.meta or { }) // {
            mainProgram = "xiu";
          };
        });
      };

      packages = forAllSystems (
        { pkgs, ... }:
        {
          xiu = pkgs.xiu;
          default = pkgs.xiu;
        }
      );

      checks = forAllSystems (
        { pkgs, ... }:
        {
          xiu = pkgs.xiu;
        }
      );

      devShells = forAllSystems (
        { pkgs, ... }:
        {
          default = pkgs.haskellPackages.shellFor {
            packages = p: [
              (p.callCabal2nix "xiu" ./. { })
            ];
            withHoogle = true;
            buildInputs = with pkgs; [
              cabal-install
              haskell-language-server
              stylish-haskell
              racket
              direnv
            ];
          };
        }
      );

      homeManagerModules = {
        xiu = import ./nix/hm.nix self;
        default = self.homeManagerModules.xiu;
      };

      nixosModules = {
        xiu = import ./nix/nixos.nix self;
        default = self.nixosModules.xiu;
      };
    };
}
