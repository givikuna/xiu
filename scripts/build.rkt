#!/usr/bin/env racket
#lang racket/base

(require racket/system)

(define (run-or-die . args)
  (unless (apply system* args)
    (eprintf "Command failed: ~a\n" args)
    (exit 1)))

(define cabal (or (find-executable-path "cabal")
                  (error "cabal not found in PATH — enter the flake devShell first")))

(displayln "Building xiu with cabal...")
(run-or-die cabal "build" "all")
(displayln "Build complete.")
