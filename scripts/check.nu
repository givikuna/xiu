#!/usr/bin/env nu

def main [] {
  let files: list = (glob "src/**/*.tl")
  if ($files | is-empty) {
    error make { msg: "No .tl files found under src/" }
  }

  for file in $files {
    print $"Checking ($file)..."
    ^tl check $file
  }
  print "All Teal checks passed."
}
