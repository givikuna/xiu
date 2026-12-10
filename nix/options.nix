{
  lib,
  pkgs,
  defaultPackage,
}:

let
  jsonFormat = pkgs.formats.json { };

  editorType = lib.types.nullOr (lib.types.either lib.types.str (lib.types.enum [ false ]));

  projectSubmodule = lib.types.submodule {
    options = {
      location = lib.mkOption {
        type = lib.types.str;
        description = "Path to the project directory (supports ~ and environment variables).";
        example = "~/Projects/some-project";
      };

      editor = lib.mkOption {
        type = editorType;
        default = null;
        description = ''
          Editor to launch for this project.
          Set to `false` to disable launching an editor, or leave `null` to inherit `config.default-editor`.
        '';
        example = "vscode";
      };

      hook-script = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional script to run once inside the project directory (e.g., nix develop, docker compose).";
        example = "docker compose up -d";
      };
    };
  };

  stripNulls = attrs: lib.filterAttrs (_: v: v != null) attrs;

  mkConfigJson =
    cfg:
    let
      renderedProjects = lib.mapAttrs (
        _: proj:
        stripNulls {
          inherit (proj) location editor hook-script;
        }
      ) cfg.projects;

      renderedConfig = stripNulls {
        inherit (cfg.config) default-editor;
      };
    in
    jsonFormat.generate "xiu-config.json" {
      projects = renderedProjects;
      config = renderedConfig;
    };
in
{
  inherit mkConfigJson;

  options = {
    enable = lib.mkEnableOption "xiu declarative project switcher";

    package = lib.mkOption {
      type = lib.types.package;
      default = defaultPackage;
      description = "The xiu package to install.";
    };

    enableBashIntegration = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to enable Bash integration for xiu.";
    };

    enableZshIntegration = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to enable Zsh integration for xiu.";
    };

    enableFishIntegration = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to enable Fish integration for xiu.";
    };

    enableNushellIntegration = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to enable Nushell integration for xiu.";
    };

    enableElvishIntegration = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to enable Elvish integration for xiu.";
    };

    config = {
      default-editor = lib.mkOption {
        type = editorType;
        default = null;
        description = "Default editor launched for projects unless overridden or set to `false`.";
        example = "vscode";
      };
    };

    projects = lib.mkOption {
      type = lib.types.attrsOf projectSubmodule;
      default = { };
      description = "Declared projects keyed by their ID / name.";
    };
  };
}
