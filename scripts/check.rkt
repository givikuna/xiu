#!/usr/bin/env racket
#lang racket/base

(require racket/system)

(define (run-or-die . args)
  (unless (apply system* args)
    (eprintf "Check failed: ~a\n" args)
    (exit 1)))

(define cabal (or (find-executable-path "cabal")
                  (error "cabal not found in PATH")))

(displayln "1/2 Checking xiu.cabal metadata...")
(run-or-die cabal "check")

(displayln "2/2 Compiling with -Wall -Werror...")
(run-or-die cabal "build" "all" "--ghc-options=-Wall -Werror")

(displayln "All checks passed.")
