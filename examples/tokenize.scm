#! /bin/sh
# -*- mode: scheme; coding: utf-8 -*-
exec guile -e main -s "$0" "$@"
!#

;;;     Copyright 2024 Li-Cheng (Andy) Tai
;;;                      atai@atai.org
;;;
;;;     gclip_select is free software: you can redistribute it and/or modify it
;;;     under the terms of the GNU Lesser  General Public License as published by the Free
;;;     Software Foundation, either version 3 of the License, or (at your option)
;;;     any later version.
;;;
;;;     gclip_select is distributed in the hope that it will be useful, but WITHOUT
;;;     ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
;;;     FITNESS FOR A PARTICULAR PURPOSE. See the GNU Lesser General Public License for
;;;     more details.
;;;
;;;     You should have received a copy of the GNU Lesser General Public License along with
;;;     gclip_select. If not, see http://www.gnu.org/licenses/.

(use-modules (rnrs)            ; for bytevectors
             (ice-9 iconv)     ; for bytevector to string
             (system foreign)) ; for FFI

;(add-to-load-path (dirname (current-filename)))

(include "init_common.scm")
(use-modules (guile-llama-cpp))

(define* (llama-token-to-piece-return-string ctx token #:optional (special #t))
    (let* ((check #f)
           (results (make-bytevector 8 0))
           (n-tokens (llama-token-to-piece (llama-get-model ctx) token
                   results special))
           (return-results #f))
        (when (< n-tokens 0)
            (begin
                (set! n-tokens (- n-tokens))
                (set! check (llama-token-to-piece (llama-get-model ctx) token
                   (bytevector->pointer results) (bytevector-length results)
                   special))))
        (set! return-results (make-bytevector  n-tokens))
        (bytevector-copy! results 0 return-results 0 n-tokens)
        (bytevector->string return-results "UTF-8")))

(define (tokenize prompt-text model-path) ;model-path is a gguf file path
  (let ((prompt #f)
        (model-params #f)
        (context-params #f)
        (model #f)
        (ctx #f)
        (n-tokens-max #f)
        (tokens #f)
        (n-tokens #f))
    (llama-backend-init)
    (set! model-params (llama-model-default-params))
    (set! model (llama-load-model-from-file model-path model-params))
    (set! context-params (llama-context-default-params))
    (llama-context-params-seed-set context-params 1234)
    (llama-context-params-n-ctx-set context-params 2048)
    (llama-context-params-n-threads-set context-params 8)
    (llama-context-params-n-threads-batch-set context-params 8)

    (set! ctx (llama-new-context-with-model model context-params))
    (set! n-tokens-max (llama-context-params-n-ctx-get context-params))
    (set! tokens (new-llama-token-array n-tokens-max))
    (set! n-tokens (llama-tokenize (llama-get-model ctx) prompt-text (llama-token-array-cast tokens) n-tokens-max  #t #f))
    (format #t "prompt text  '~:a'  prompt length ~:a   n tokens  ~:a ~%"  prompt-text (string-length prompt-text) n-tokens)
    (do ((i 0 (+ i 1)))
        ((>= i  n-tokens) #t)
        (format #t "~:a " (llama-token-array-getitem tokens i))
        (format #t "~:a ~%" (llama-token-to-piece-return-string ctx (llama-token-array-getitem tokens i))))

    (llama-free ctx)
    (llama-free-model model)
    (llama-backend-free)
    n-tokens
  ))
(define (main args)
  (let* ((t #f)
         (prompt-text (cadr args))
         (model-path (caddr args))
       )
    (format #t "args:  '~:a' ~:a ~%"  prompt-text model-path)
    (set! t (llama-time-us))
    (format #t "time  ~:a  ~%"  t)
    (set! t (tokenize prompt-text model-path))
    (format #t "tokenize result: ~:a  ~%"  t)

    (exit 0)))