# Xiu

Shell utility for quickly navigating between projects through terminal commands.

To install, use a flake:

```nix
{
    inputs = {
        xiu.url = "github:givikuna/xiu";
    };
}
```

and then in the outputs you can include either:

- `inputs.xiu.homeManagerModules.default`
- `inputs.xiu.nixosModules.default`

based on what you want.

Example configuration:

```nix
{
  programs.xiu = {
    enable = true;

    config = {
      default-editor = "vscode";
    };

    projects = {
      api = {
        location = "~/Projects/api";
        editor = "nvim";
      };

      infra = {
        location = "$HOME/Projects/infra";
        editor = false; # overrides default-editor; opens no editor
        hook-script = "docker compose up -d";
      };

      web = {
        location = "~/Projects/web";
        # inherits default-editor ("vscode" -> "code .")
      };
    };
  };
}
```

All the options:

| Option                                 | Type                 | Default       | Description                                                              |
| -------------------------------------- | -------------------- | ------------- | ------------------------------------------------------------------------ |
| programs.xiu.enable                    | bool                 | false         | Enables xiu, installs the package, and writes config.json.               |
| programs.xiu.package                   | package              | flake package | Overrides the xiu derivation (also available via overlays.default).      |
| programs.xiu.enableBashIntegration     | bool                 | true          | Injects the Bash wrapper function.                                       |
| programs.xiu.enableZshIntegration      | bool                 | true          | Injects the Zsh wrapper function.                                        |
| programs.xiu.enableFishIntegration     | bool                 | true          | Injects the Fish wrapper function.                                       |
| programs.xiu.enableNushellIntegration  | bool                 | true          | Generates and hooks (HM) or installs /etc/xiu/init.nu (NixOS).           |
| programs.xiu.enableElvishIntegration   | bool                 | true          | Installs xiu.elv for Elvish.                                             |
| programs.xiu.config.default-editor     | null \| str \| false | null          | Fallback editor for projects that omit editor.                           |
| programs.xiu.projects.<id>.location    | str                  | (required)    | Target directory. Expands leading ~ and $VAR / ${VAR}.                   |
| programs.xiu.projects.<id>.editor      | null \| str \| false | null          | Per-project editor command, false to disable, or null to inherit.        |
| programs.xiu.projects.<id>.hook-script | null \| str          | null          | Shell command run via sh -c after cd and env loading, before the editor. |

## Without Nix

This also works without nix.

Just have a file at `~/.config/xiu/config.json` (or a symlink to it) and include the same options as a JSON file.

Example:

```json
{
  "projects": {
    "some-project": {
      "location": "~/Projects/some-project",
      "editor": "vscode"
    },
    "no-editor-project": {
      "location": "~/Projects/no-editor",
      "editor": false
    },
    "docker-project": {
      "location": "~/Projects/docker-app",
      "hook-script": "docker compose up -d"
    }
  },
  "config": {
    "default-editor": "vscode"
  }
}
```

For manual shell integration:

BASH:

```BASH
eval "$(xiu init bash)"
```

ZSH:

```zsh
eval "$(xiu init zsh)"
```

Fish:

```Fish
xiu init fish | source
```

Nushell:

```Nushell
# generate once (or regenerate after updates):
xiu init nushell | save -f ~/.config/nushell/xiu.nu
# then add to config.nu:
source ~/.config/nushell/xiu.nu
```

Elvish:

```Elvish
xiu list
```

To jump to a project just run:

```bash
xiu some-project
```

## Roadmap

I'll be adding a proper fuzzy finding and all soon
