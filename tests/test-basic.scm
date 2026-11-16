;;; basic binding tests for guile-llama-cpp
;;;
;;;     Copyright 2024-2026 Li-Cheng (Andy) Tai
;;;     LGPL v3+ -- see src/llama.i for the full notice

(use-modules (srfi srfi-64)
             (srfi srfi-1)
             (oop goops)
             ((ice-9 receive) #:select (receive))
             (rnrs bytevectors)
             (guile-llama-cpp high)
             ((guile-llama-cpp) #:prefix swig:))

(define model-path (getenv "GUILE_LLAMA_CPP_TEST_MODEL"))

(test-begin "guile-llama-cpp")

(test-assert "low-level version string"
  (and (string? (swig:llama-version)) (> (string-length (swig:llama-version)) 0)))

(test-assert "system info mentions CPU"
  (and (string? (swig:llama-print-system-info))
       (string-contains (swig:llama-print-system-info) "CPU")))

(test-group "NULL pointer becomes #f"
  ;; a file that exists but is not a loadable GGUF: llama_model_load_from_file
  ;; returns NULL.  The binding must surface #f (not a typed-NULL pointer
  ;; object) so the low-level guard sees falsy and the high-level <llama>
  ;; constructor raises instead of dereferencing NULL and segfaulting
  (let ((junk (string-append "/tmp/glcjunk-" (number->string (getpid)) ".gguf")))
    (call-with-output-file junk (lambda (p) (display "not a gguf\n" p)))
    (test-assert "low-level NULL model -> #f"
      (not (swig:llama-model-load-from-file junk (swig:llama-model-default-params))))
    (test-assert "high-level bad model path raises"
      (catch #t
        (lambda () (make <llama> #:model-path junk #:n-ctx 32) #f)
        (lambda args #t)))
    (delete-file junk)))

(define llama #f)

(test-group "model construction"
  (set! llama
    (make <llama>
      #:model-path model-path
      #:n-ctx 512
      #:temp 0
      #:threads 8
      #:threads-batch 8))
  (test-assert "context created" (not (not (llama-ctx llama))))
  (test-assert "vocab created"   (not (not (llama-vocab llama))))
  (test-assert "sampler created" (not (not (llama-sampler llama))))
  (test-assert "n-vocab positive" (> (llama-n-vocab llama) 0))
  (test-assert "effective n-ctx"  (>= (llama-n-ctx llama) 128))
  (test-assert "model desc"
    (and (string? (llama-model-desc llama)) (> (string-length (llama-model-desc llama)) 0))))

(test-group "embeddings"
  ;; embeddings must be requested at context construction, so use a separate
  ;; small instance; the vector must have exactly n_embd real components,
  ;; queried from the model itself
  (let ((emb (make <llama> #:model-path model-path #:embeddings #t #:n-ctx 64)))
    (let ((vec (llama-embed emb "hello")))
      (test-assert "embedding is n-embd reals"
        (and (pair? vec)
             (every real? vec)
             (= (length vec) (swig:llama-model-n-embd (llama-model emb))))))
    (close-llama emb)))

(test-group "tokenize round trip"
  (define text "The quick brown fox jumps over the lazy dog.")
  (define toks (llama-tokenize llama text))
  (test-assert "tokens produced" (and (> (length toks) 3) (every integer? toks)))
  (test-assert "detokenize contains words"
    (let ((back (llama-detokenize llama toks)))
      (and (string? back) (string-contains back "quick") (string-contains back "lazy")))))

(test-group "greedy completion"
  (define seen '())
  (define out
    (llama-complete llama "One, two, three, four,"
      #:n-predict 8
      #:callback (lambda (piece) (set! seen (cons piece seen)))))
  (test-assert "returns a string" (and (string? out) (> (string-length out) 0)))
  (test-assert "callback fired" (> (length seen) 0)))

(test-group "chat"
  ;; skip gracefully if the test model provides no built-in chat template,
  ;; but never silently pass when a template exists
  (let ((tmpl (swig:glc-model-chat-template (llama-model llama))))
    (cond
     ((or (not tmpl) (string-null? tmpl))
      (format (current-error-port) "note: test model has no chat template; chat skipped\n"))
     (else
      (let ((reply (llama-chat llama `(("user" . "Reply with the single word OK."))
                               #:n-predict 8)))
        (test-assert "reply is a string" (string? reply)))))))

(test-group "state save/restore"
  ;; llama.cpp persists exactly the token list handed to llama-state-save-file,
  ;; so save the prompt tokens that were evaluated into the context; restoring
  ;; after a reset must give a non-empty token list back
  (let ((path (string-append "/tmp/glcstate-" (number->string (getpid)) ".bin"))
        (ptoks (llama-tokenize llama "Remember this number: 42.")))
    (llama-eval llama ptoks)
    (llama-save-state llama path #:tokens ptoks)
    (llama-reset llama)
    (let ((toks (llama-restore-state llama path)))
      (test-assert "restored tokens" (> (length toks) 0)))
    (delete-file path)))

(test-group "streaming utf8 split decode"
  ;; unit-test the internal streaming decoder that lets generate! hand the
  ;; callback only complete UTF-8 characters across piece boundaries
  ;; module-local-variable returns the <variable> (or #f) on guile 3.0
  (define var
    (module-local-variable (resolve-module '(guile-llama-cpp high))
                           'split-decodable-utf8))
  (when (not var)
    (error "split-decodable-utf8 not found in (guile-llama-cpp high)"))
  (define helper (variable-ref var))
  (receive (s carry) (helper (string->utf8 "abc"))
    (test-assert "valid utf8 fully decoded, empty carry"
      (and (string=? s "abc") (zero? (bytevector-length carry)))))
  (receive (s carry) (helper #vu8(226 130)) ; truncated 3-byte char
    (test-assert "truncated tail carried undecoded"
      (and (string=? s "") (= (bytevector-length carry) 2))))
  ;; e + combining tilde U+0301, with the lead CC byte dropped: 65 CC 81 6F 6B
  ;; becomes 65 81 6F 6B -- decodable prefix "A" (65), carry the rest
  (receive (s carry) (helper #vu8(#x41 #x81 #x6F #x6B))
    (test-assert "decodes complete prefix before invalid byte"
      (and (string=? s "A")
           (= (bytevector-length carry) 3)
           (= (bytevector-u8-ref carry 0) #x81)))))

;; test-end returns the runner; test-runner-current is #f afterwards
;; (verified against Guile 3.0 srfi-64)
(define runner (test-end "guile-llama-cpp"))
(exit (if (> (test-runner-fail-count runner) 0) 1 0))
