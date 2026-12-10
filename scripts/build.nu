#!/usr/bin/env nu

def main [] {
  nu scripts/check.nu

  mkdir build/xiu
  let files = (glob "src/xiu/*.tl")

  for file in $files {
    let stem = ($file | path parse | get stem)
    let target = $"build/xiu/($stem).lua"
    print $"Compiling ($file) -> ($target)"
    ^tl gen -o $target $file
  }

  print "Build complete: build/xiu/main.lua"
}
