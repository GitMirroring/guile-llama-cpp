#! /bin/sh
# -*- mode: scheme; coding: utf-8 -*-
install_dir=$(dirname $0)/..
export GUILE_LOAD_PATH=${install_dir}/share/guile/site/3.0:${GUILE_LOAD_PATH}
export LD_LIBRARY_PATH=${install_dir}/lib:${LD_LIBRARY_PATH}
exec guile -e main -s "$0" "$@"
!#

;;;     Copyright 2024-2026 Li-Cheng (Andy) Tai
;;;                      atai@atai.org
;;;
;;;     LGPL v3+ -- see src/llama.i for the full license notice.

(use-modules (guile-llama-cpp high)
             (oop goops)
             (ice-9 format)
             (ice-9 match))

(define (main args)
  (match args
    ((_ text model-path)
     (let ((m (make <llama> #:model-path model-path #:n-ctx 512)))
       (let ((tokens (llama-tokenize m text #:parse-special #t)))
         (format #t "~a tokens: ~a~%" (length tokens) tokens)
         (format #t "detokenized: ~a~%" (llama-detokenize m tokens #:unparse-special #t))
         (close-llama m)
         (exit 0))))
    (_
     (format #t "Usage: ~a TEXT MODEL.GGUF~%" (car args))
     (exit 1))))
