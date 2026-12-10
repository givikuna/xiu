{
  description = "xiu - declarative project switcher written in Teal";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    mk-script.url = "github:givikuna/nix-mkScript";
  };

  outputs =
    {
      self,
      nixpkgs,
      mk-script,
    }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      forAllSystems =
        f: nixpkgs.lib.genAttrs supportedSystems (system: f nixpkgs.legacyPackages.${system});

      mkXiu =
        pkgs:
        let
          luaEnv = pkgs.lua5_4.withPackages (ps: [ ps.dkjson ]);
          tlCompiler = pkgs.lua54Packages.tl;
        in
        pkgs.stdenvNoCC.mkDerivation {
          pname = "xiu";
          version = "0.1.0";
          src = self;

          nativeBuildInputs = [
            tlCompiler
            pkgs.makeWrapper
          ];

          buildPhase = ''
            runHook preBuild
            mkdir -p build/xiu
            for f in src/xiu/*.tl; do
              base="$(basename "$f" .tl)"
              tl check "$f"
              tl gen -o "build/xiu/$base.lua" "$f"
            done
            runHook postBuild
          '';

          installPhase = ''
            runHook preInstall
            mkdir -p "$out/share/xiu" "$out/bin"
            cp -r build/xiu "$out/share/xiu/"

            makeWrapper "${luaEnv}/bin/lua" "$out/bin/xiu" \
              --set LUA_PATH "$out/share/xiu/?.lua;$out/share/xiu/?/init.lua;;" \
              --add-flags "$out/share/xiu/xiu/main.lua"
            runHook postInstall
          '';

          meta = {
            description = "Declarative project switcher with direnv/devenv synchronization";
            mainProgram = "xiu";
            license = pkgs.lib.licenses.mit;
            platforms = pkgs.lib.platforms.unix;
          };
        };
    in
    {
      packages = forAllSystems (pkgs: rec {
        xiu = mkXiu pkgs;
        default = xiu;
      });

      overlays.default = final: _prev: {
        xiu = mkXiu final;
      };

      nixosModules = {
        xiu = import ./nix/nixos.nix self;
        default = self.nixosModules.xiu;
      };

      homeManagerModules = {
        xiu = import ./nix/hm.nix self;
        default = self.homeManagerModules.xiu;
      };

      devShells = forAllSystems (
        pkgs:
        let
          luaDevEnv = pkgs.lua5_4.withPackages (ps: [
            ps.tl
            ps.dkjson
          ]);

          mkScript = mk-script.lib.mkScript pkgs { };
        in
        {
          default = pkgs.mkShell {
            packages = [
              luaDevEnv
            ]
            ++ (with pkgs; [
              nushell
              bash
              zsh
              fish
              elvish
              direnv
            ])
            ++ [
              (mkScript "xiu-build" "scripts/build.nu")
              (mkScript "xiu-check" "scripts/check.nu")
              (mkScript "xiu-clean" "scripts/clean.nu")
              (mkScript "xiu-test" "scripts/test.nu")
            ];

            shellHook = ''
              export LUA_PATH="$PWD/build/?.lua;$PWD/build/?/init.lua;;"
              echo "xiu devbox ready (Teal -> Lua 5.4, Nushell scripts in ./scripts/)"
            '';
          };
        }
      );
    };
}
