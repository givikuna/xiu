#!/usr/bin/env racket
#lang racket/base

(require json
         racket/file
         racket/port
         racket/string
         racket/system)

(define cabal (or (find-executable-path "cabal")
                  (error "cabal not found in PATH")))

(define (run-or-die . args)
  (unless (apply system* args)
    (eprintf "Command failed: ~a\n" args)
    (exit 1)))

(define (capture-stdout . args)
  (define out (open-output-string))
  (define ok? (parameterize ([current-output-port out])
                (apply system* args)))
  (unless ok?
    (eprintf "Command failed: ~a\n" args)
    (exit 1))
  (string-trim (get-output-string out)))

(define (assert-eq actual expected label)
  (unless (equal? actual expected)
    (eprintf "FAIL [~a]: expected ~s, got ~s\n" label expected actual)
    (exit 1)))

(displayln "Running cabal unit tests...")
(run-or-die cabal "test" "--test-show-details=direct")

(define xiu-bin (capture-stdout cabal "list-bin" "exe:xiu"))
(printf "Running end-to-end tests against ~a...\n" xiu-bin)

(define tmp-cfg (make-temporary-file "xiu-test-~a.json"))

(dynamic-wind
  void
  (lambda ()
    (define sample
      (hasheq 'projects
              (hasheq 'alpha (hasheq 'location "~/Projects/alpha"
                                     'editor "nvim")
                      'beta  (hasheq 'location "~/Projects/beta"
                                     'editor #f
                                     'hook-script "docker compose up -d")
                      'gamma (hasheq 'location "~/Projects/gamma"))
              'config
              (hasheq 'default-editor "vscode")))

    (call-with-output-file tmp-cfg #:exists 'truncate
      (lambda (p) (write-json sample p)))

    (putenv "XIU_CONFIG" (path->string tmp-cfg))

    (define (resolve-json proj)
      (string->jsexpr (capture-stdout xiu-bin "__resolve" "json" proj)))

    (define alpha (resolve-json "alpha"))
    (assert-eq (hash-ref alpha 'editor) "nvim ." "alpha editor override")

    (define beta (resolve-json "beta"))
    (assert-eq (hash-ref beta 'editor) "" "beta editor disabled via false")
    (assert-eq (hash-ref beta 'hook_script) "docker compose up -d" "beta hook-script preserved")

    (define gamma (resolve-json "gamma"))
    (assert-eq (hash-ref gamma 'editor) "code ." "gamma inherits default-editor")

    (define home (getenv "HOME"))
    (when home
      (assert-eq (hash-ref gamma 'location)
                 (string-append home "/Projects/gamma")
                 "tilde expansion"))

    (for ([sh (in-list '("bash" "zsh" "fish" "nushell" "elvish"))])
      (define script (capture-stdout xiu-bin "init" sh "--bin" xiu-bin))
      (when (string=? script "")
        (eprintf "FAIL: empty init script for ~a\n" sh)
        (exit 1)))

    (displayln "All xiu end-to-end tests passed."))
  (lambda ()
    (when (file-exists? tmp-cfg)
      (delete-file tmp-cfg))))
