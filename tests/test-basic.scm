;;; basic binding tests for guile-llama-cpp
;;;
;;;     Copyright 2024-2026 Li-Cheng (Andy) Tai
;;;     LGPL v3+ -- see src/llama.i for the full notice

(use-modules (srfi srfi-64)
             (oop goops)
             (guile-llama-cpp high)
             ((guile-llama-cpp) #:prefix swig:))

(define model-path (getenv "GUILE_LLAMA_CPP_TEST_MODEL"))

(test-begin "guile-llama-cpp")

(test-assert "low-level version string"
  (and (string? (swig:llama-version)) (> (string-length (swig:llama-version)) 0)))

(test-assert "system info mentions CPU"
  (and (string? (swig:llama-print-system-info))
       (string-contains (swig:llama-print-system-info) "CPU")))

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

;; test-end returns the runner; test-runner-current is #f afterwards
;; (verified against Guile 3.0 srfi-64)
(define runner (test-end "guile-llama-cpp"))
(exit (if (> (test-runner-fail-count runner) 0) 1 0))
