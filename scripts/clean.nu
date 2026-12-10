#!/usr/bin/env nu

def main [] {
  if ("build" | path exists) {
    rm -rf build
    print "Removed build/"
  } else {
    print "Nothing to clean."
  }
}
