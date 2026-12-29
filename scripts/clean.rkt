#!/usr/bin/env racket
#lang racket/base

(require racket/file)

(for ([target (in-list '("dist-newstyle" "build" "result"))])
  (when (or (file-exists? target) (directory-exists? target) (link-exists? target))
    (delete-directory/files target)
    (printf "Removed ~a\n" target)))

(displayln "Clean complete.")
