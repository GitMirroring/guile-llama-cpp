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
             (system foreign)) ; for FFI

;(add-to-load-path (dirname (current-filename)))

(include "init_common.scm")
(use-modules (guile-llama-cpp))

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
    (set! ctx (llama-new-context-with-model model context-params))
    (set! n-tokens-max (llama-context-params-n-ctx-get context-params))
    (set! tokens (new-llama-token-array n-tokens-max))
    (set! n-tokens (llama-tokenize model prompt-text (llama-token-array-cast tokens) n-tokens-max  #t #t))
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
    (format #t "args:  ~:a ~:a ~%"  prompt-text model-path)
    (set! t (llama-time-us))
    (format #t "time  ~:a  ~%"  t)
    (set! t (tokenize prompt-text model-path))
    (format #t "tokenize result: ~:a  ~%"  t)

    (exit 0)))