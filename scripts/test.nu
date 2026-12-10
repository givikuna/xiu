#!/usr/bin/env nu

def main [] {
  nu scripts/build.nu

  let tmp_cfg = (mktemp --suffix ".json")
  let sample = {
    projects: {
      alpha: {
        location: "~/Projects/alpha"
        editor: "nvim"
      }
      beta: {
        location: "~/Projects/beta"
        editor: false
        "hook-script": "docker compose up -d"
      }
      gamma: {
        location: "~/Projects/gamma"
      }
    }
    config: {
      "default-editor": "vscode"
    }
  }
  $sample | to json | save -f $tmp_cfg

  let lua_path = $"($env.PWD)/build/?.lua;($env.PWD)/build/?/init.lua;;"

  def run_xiu [...args: string] {
    with-env { XIU_CONFIG: $tmp_cfg, LUA_PATH: $lua_path } {
      ^lua build/xiu/main.lua ...$args
    }
  }

  # 1. Override editor
  let alpha = (run_xiu __resolve json alpha | from json)
  assert_eq $alpha.editor "nvim ." "alpha editor override"

  let beta = (run_xiu __resolve json beta | from json)
  assert_eq $beta.editor "" "beta editor disabled via false"
  assert_eq $beta.hook_script "docker compose up -d" "beta hook-script preserved"

  let gamma = (run_xiu __resolve json gamma | from json)
  assert_eq $gamma.editor "code ." "gamma inherits default-editor"

  for sh in ["bash", "zsh", "fish", "nushell", "elvish"] {
    let init_script = (run_xiu init $sh)
    if ($init_script | str trim | is-empty) {
      error make { msg: $"Empty init output for ($sh)" }
    }
  }

  rm -f $tmp_cfg
  print "All xiu tests passed."
}

def assert_eq [actual: string, expected: string, label: string] {
  if $actual != $expected {
    error make { msg: $"FAIL [($label)]: expected '($expected)', got '($actual)'" }
  }
}
