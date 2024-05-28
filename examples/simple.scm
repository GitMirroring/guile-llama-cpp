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
; debug option
(debug-set! width 400)

(include "init_common.scm")
(use-modules (guile-llama-cpp))

(define (llama-batch-add batch id pos seq_ids logits)
  (let ((batch-token (llama-token-array-frompointer (llama-batch-token-get batch)))
        (batch-pos (llama-pos-array-frompointer (llama-batch-pos-get batch)))
        (batch-n-seq-id (int32-array-frompointer (llama-batch-n-seq-id-get batch)))
        (batch-seq-id  (llama-seq-id-ptr-array-frompointer (llama-batch-seq-id-get batch)))
        (batch-logits  (int8-array-from-pointer (llama-batch-logits-get batch)))
        (n-tokens (llama-batch-n-tokens-get batch)))

    (llama-token-array-setitem batch-token n-tokens  id )
    (llama-pos-array-set n-tokens batch-pos pos)
    (int32-array-set batch-n-seq-id n-tokens (array-length seq_ids) )
    (let ((i 0))
      (array-for-each (lambda (id)
        (let ((a (llama-seq-id-ptr-array-getitem batch-seq-id n-tokens)))
         (llama-seq-id-array-setitem a i id)
         (set! i (+ i 1)))
           seq-ids)))

    (int8-array-set batch-logits n-tokens logits)
    (llama-batch-n-tokens-set batch (+ 1 n-tokens))
    (format #t "current n_tokens ~:a  ~%"  (llama-batch-n-tokens-get batch)) ; atai

    ))

(define* (llama-token-to-piece-return-string ctx token #:optional (special #t))
    (let* ((check #f)
           (results (make-bytevector 8 0))
           (n-tokens (llama-token-to-piece (llama-get-model ctx) token
                   (bytevector->pointer results) (bytevector-length results)
                   special))
           (return-results #f))
        (when (< n-tokens 0)
            (begin
                (set! n-tokens (- n-tokens))
                (set! check (llama-token-to-piece (llama-get-model ctx) token
                   (bytevector->pointer results) (bytevector-length results)
                   special))))
        (set! return-results (make-bytevector  n-tokens))
        (bytevector-copy! results 0 return-results 0 n-tokens)
        (utf8->string return-results)))



(define (prompt prompt-text model-path) ;model-path is a gguf file path
  (let ((prompt #f)
        (model-params #f)
        (context-params #f)
        (model #f)
        (ctx #f)
        (n-tokens-max #f)
        (tokens #f)
        (tokens-as-byte-vector #f)
        (zero-token-array-as-byte-vector #f)
        (n-tokens #f)
        (n-kv-req #f)
        (n-len 32)  ; total length of the sequence including the prompt
        (batch #f)
        (r #f)
        (result #f)
        (n-cur #f)
        (n-decode #f))
    (llama-backend-init)
    (set! model-params (llama-model-default-params))
    (set! model (llama-load-model-from-file model-path model-params))
    (set! context-params (llama-context-default-params))
    (set! ctx (llama-new-context-with-model model context-params))
    (set! n-tokens-max (llama-context-params-n-ctx-get context-params))
    (set! tokens (new-llama-token-array n-tokens-max))
    (set! n-tokens (llama-tokenize model prompt-text (llama-token-array-cast tokens) n-tokens-max  #t #t))
    (format #t "current n_tokens ~:a  n_tokens max ~:a ~%"  n-tokens n-tokens-max) ; atai
    (if (> n-tokens (- n-tokens-max 4))
        ((format #t "The prompt size exceeds the context window size and cannot be processed."))
        (begin
            (set! n-kv-req n-len)
            (set! batch (llama-batch-init n-tokens-max 0 1))
            ; note in llama.h, in C: typedef int32_t llama_token;
            (set! zero-token-array-as-byte-vector (make-bytevector 4 0))
            (do ((i 0 (+ i 1)))
                ((>= i n-tokens) #t)
                (llama-batch-add
                    batch (llama-token-array-getitem tokens i) i zero-token-array-as-byte-vector #f))
            (let ((logits (int8-array-frompointer (llama-batch-logits-get batch))))
                (format #t "index to set: ~:a ~%" (- (llama-batch-n-tokens-get batch) 1))
                   (int8-array-setitem logits
                      (- (llama-batch-n-tokens-get batch) 1) #t))
            (set! r (llama-decode ctx batch))
            (if (not (eq? r 0))
                ((format #t "llama-decode failed"))

                ; main loop
                (begin
                    (set! n-cur (llama-batch-n-tokens-get batch))
                    (set! n-decode 0)

                    (do () ((> n-cur n-len) #t)
                                 ;  sample the next token
                        (let ((n-vocab (llama-n-vocab model))
                              (logits (llama-get-logits-ith ctx (+ (llama-batch-n-tokens-get batch) 1)))
                              (candidates new-llama-token-data-carray)
                              (candidate-p #f)
                              (new-token-id #f)
                              (eog #f))
                            (llama-token-data-array-size-set candidates n-vocab)
                            (do ((token-id 0 (+ token-id 1)))
                                 ((>= token-id n-vocab) #t)
                                 (let ((token-data (new-llama-token-data)))
                                     (llama-token-data-set-id token-data token-id)
                                     (llama-token-data-set-logit token-data (array-ref logits token-id))
                                     (llama-token-data-set-p token-data 0.0)

                                     (llama-token-data-carray-setitem candidates token-id token-data)))
                            (set!  candidates-p (new-llama-token-data-array))
                            (llama-token-data-array-set-data candidates-p (llama-token-data-carray-cast candidates))
                            (llama-token-data-array-set-size candidates-p n-vocab)
                            (llama-token-data-array-set-aorted candidate-p #f)
                            (set! new-token-id (llama-sample-token-greedy ctx candidates-p))
                            (set! eog (llama-token-is-eog model new-token-id))
                            (if (or eog (eq? n-cur n-len))
                                (format #t "~%")  ; end of generation
                                (begin
                                  (set! result (string-append result (llama-token-to-piece-return-string ctx new-token-id)))
                                )))
                        )))

            (llama-batch-free batch)))

    (delete-llama-token-carray tokens)
    (llama-free ctx)
    (llama-free-model model)
    (llama-backend-free)
    result
  ))

(define (main args)
  (let* ((reply #f)
         (prompt-text (cadr args))
         (model-path (caddr args))
       )
    (format #t "args:  ~:a ~:a ~%"  prompt-text model-path)
    (set! reply (prompt prompt-text model-path))
    (format #t "llm reply: ~:a  ~%"  reply)

    (exit 0)))