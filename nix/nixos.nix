self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  defaultPackage = pkgs.xiu or self.packages.${pkgs.stdenv.hostPlatform.system}.xiu;

  shared = import ./options.nix { inherit lib pkgs defaultPackage; };
  cfg = config.programs.xiu;
  xiuBin = lib.getExe cfg.package;
  configJson = shared.mkConfigJson cfg;

  xiuInitNu = pkgs.runCommand "xiu-init.nu" { } ''
    ${xiuBin} init nushell --bin ${xiuBin} > "$out"
  '';

  xiuInitElv = pkgs.runCommand "xiu.elv" { } ''
    ${xiuBin} init elvish --bin ${xiuBin} > "$out"
  '';
in
{
  options.programs.xiu = shared.options;

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    environment.etc."xiu/config.json".source = configJson;

    programs.bash.interactiveShellInit = lib.mkIf cfg.enableBashIntegration ''
      eval "$(${xiuBin} init bash --bin ${xiuBin})"
    '';

    programs.zsh.interactiveShellInit = lib.mkIf cfg.enableZshIntegration ''
      eval "$(${xiuBin} init zsh --bin ${xiuBin})"
    '';

    programs.fish.interactiveShellInit = lib.mkIf cfg.enableFishIntegration ''
      ${xiuBin} init fish --bin ${xiuBin} | source
    '';

    environment.etc."xiu/init.nu" = lib.mkIf cfg.enableNushellIntegration {
      source = xiuInitNu;
    };

    environment.etc."xiu/xiu.elv" = lib.mkIf cfg.enableElvishIntegration {
      source = xiuInitElv;
    };
  };
}
