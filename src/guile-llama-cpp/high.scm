;;;     Copyright 2024-2026 Li-Cheng (Andy) Tai
;;;                      atai@atai.org
;;;
;;;     guile_llama_cpp is free software: you can redistribute it and/or modify it
;;;     under the terms of the GNU Lesser General Public License as published by the
;;;     Free Software Foundation, either version 3 of the License, or (at your
;;;     option) any later version.
;;;
;;;     guile_llama_cpp is distributed in the hope that it will be useful, but
;;;     WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY
;;;     or FITNESS FOR A PARTICULAR PURPOSE. See the GNU Lesser General Public
;;;     License for more details.
;;;
;;;     You should have received a copy of the GNU Lesser General Public License
;;;     along with guile_llama_cpp. If not, see <https://www.gnu.org/licenses/>.

;;; high-level GOOPS interface to llama.cpp, mirroring llama-cpp-python's
;;; Llama class.  All sampling happens in C via the llama.cpp sampler chain.

(define-module (guile-llama-cpp high)
  #:use-module (oop goops)
  #:use-module (ice-9 format)
  #:use-module (ice-9 iconv)
  #:use-module ((ice-9 receive) #:select (receive))
  #:use-module ((rnrs base) #:select (let*-values))
  #:use-module (rnrs bytevectors))

(use-modules (guile-llama-cpp loader))
(use-modules ((guile-llama-cpp) #:prefix swig:))

;; Guile >= 3.0.10 removed (ice-9 finalize) and its add-finalizer, which took
;; a two-argument finalizer (obj data).  The %add-finalizer! primitive that
;; libguile's foreign-object loader registers when (system foreign-object) is
;; loaded is present on all guile 3.0 releases but is not exported, and calls
;; its finalizer with one argument (obj); resolve and adapt accordingly.
(define %add-finalizer!
  (module-ref (resolve-module '(system foreign-object)) '%add-finalizer!))

(define (add-finalizer obj finalizer . data)
  (%add-finalizer! obj (lambda (o) (apply finalizer o data))))

;; enum values, llama.h v1.0.0; kept in sync by hand (documented in README)
(define %pooling-types '((none . 0) (mean . 1) (cls . 2) (last . 3)))
(define %flash-attn-types '((disabled . 0) (enabled . 1)))

(define-class <llama> ()
  (model-path    #:accessor llama-model-path    #:init-keyword #:model-path #:init-value #f)
  (model         #:accessor llama-model         #:init-value #f)
  (vocab         #:accessor llama-vocab         #:init-value #f)
  (ctx           #:accessor llama-ctx           #:init-value #f)
  (sampler       #:accessor llama-sampler       #:init-value #f)
  (n-ctx         #:accessor llama-n-ctx         #:init-keyword #:n-ctx         #:init-value 512)
  (n-batch       #:accessor llama-n-batch       #:init-keyword #:n-batch       #:init-value 512)
  (n-gpu-layers  #:accessor llama-n-gpu-layers  #:init-keyword #:n-gpu-layers  #:init-value 0)
  (threads       #:accessor llama-threads       #:init-keyword #:threads       #:init-value 0)
  (threads-batch #:accessor llama-threads-batch #:init-keyword #:threads-batch #:init-value 0)
  (embeddings?   #:accessor llama-embeddings?   #:init-keyword #:embeddings    #:init-value #f)
  (pooling       #:accessor llama-pooling       #:init-keyword #:pooling       #:init-value 'none)
  (flash-attn    #:accessor llama-flash-attn    #:init-keyword #:flash-attn    #:init-value 'auto)
  (seed          #:accessor llama-seed          #:init-keyword #:seed          #:init-value 0)
  (temp          #:accessor llama-temp          #:init-keyword #:temp          #:init-value 0.8)
  (top-k         #:accessor llama-top-k         #:init-keyword #:top-k         #:init-value 40)
  (top-p         #:accessor llama-top-p         #:init-keyword #:top-p         #:init-value 0.95)
  (min-p         #:accessor llama-min-p         #:init-keyword #:min-p         #:init-value 0.05)
  (typical-p     #:accessor llama-typical-p     #:init-keyword #:typical-p     #:init-value 1.0)
  (repeat-penalty  #:accessor llama-repeat-penalty  #:init-keyword #:repeat-penalty  #:init-value 1.0)
  (repeat-freq     #:accessor llama-repeat-freq     #:init-keyword #:repeat-freq     #:init-value 0.0)
  (repeat-presence #:accessor llama-repeat-presence #:init-keyword #:repeat-presence #:init-value 0.0)
  (penalty-last-n  #:accessor llama-penalty-last-n  #:init-keyword #:penalty-last-n  #:init-value 64)
  (mirostat      #:accessor llama-mirostat      #:init-keyword #:mirostat      #:init-value #f)
  (mirostat-tau  #:accessor llama-mirostat-tau  #:init-keyword #:mirostat-tau  #:init-value 5.0)
  (mirostat-eta  #:accessor llama-mirostat-eta  #:init-keyword #:mirostat-eta  #:init-value 0.1)
  (grammar       #:accessor llama-grammar       #:init-keyword #:grammar       #:init-value #f)
  (grammar-root  #:accessor llama-grammar-root  #:init-keyword #:grammar-root  #:init-value "root")
  (released?     #:accessor llama-released?     #:init-value #f))

;;; ---- native resource management ----

(define (release-native! self)
  (when (not (llama-released? self))
    (let ((sampler (llama-sampler self))
          (ctx (llama-ctx self))
          (model (llama-model self)))
      (when sampler (swig:llama-sampler-free sampler))
      (when ctx     (swig:llama-free ctx))
      (when model   (swig:llama-model-free model))
      (slot-set! self 'sampler #f)
      (slot-set! self 'ctx #f)
      (slot-set! self 'model #f)
      (slot-set! self 'vocab #f)
      (slot-set! self 'released? #t))))

(define-method (close-llama (self <llama>))
  (release-native! self))

;;; ---- construction ----

(define-method (initialize (self <llama>) initargs)
  (next-method self initargs)
  (cond
   ((not (llama-model-path self))
    (error "guile-llama-cpp: <llama> requires #:model-path"))
   ((not (file-exists? (llama-model-path self)))
    (error "guile-llama-cpp: model file not found" (llama-model-path self))))
  (swig:llama-backend-init)
  (load-model! self)
  (init-context! self)
  (build-sampler! self)
  (add-finalizer self release-native!))

(define (load-model! self)
  (let* ((params (swig:llama-model-default-params)))
    (swig:llama-model-params-n-gpu-layers-set params (llama-n-gpu-layers self))
    (let ((model (swig:llama-model-load-from-file (llama-model-path self) params)))
      (when (not model)
        (error "guile-llama-cpp: failed to load model" (llama-model-path self)))
      (slot-set! self 'model model)
      (slot-set! self 'vocab (swig:llama-model-get-vocab model)))))

(define (init-context! self)
  (let ((params (swig:llama-context-default-params)))
    (swig:llama-context-params-n-ctx-set params (llama-n-ctx self))
    (swig:llama-context-params-n-batch-set params (llama-n-batch self))
    (when (> (llama-threads self) 0)
      (swig:llama-context-params-n-threads-set params (llama-threads self)))
    (when (> (llama-threads-batch self) 0)
      (swig:llama-context-params-n-threads-batch-set params (llama-threads-batch self)))
    (swig:llama-context-params-embeddings-set params (llama-embeddings? self))
    (let ((pool (assq (llama-pooling self) %pooling-types)))
      (when (not pool)
        (release-native! self)
        (error "guile-llama-cpp: unknown #:pooling" (llama-pooling self)))
      (swig:llama-context-params-pooling-type-set params (cdr pool)))
    (cond
     ((assq (llama-flash-attn self) %flash-attn-types)
      => (lambda (a) (swig:llama-context-params-flash-attn-type-set params (cdr a))))
     ((not (eq? (llama-flash-attn self) 'auto))
      (release-native! self)
      (error "guile-llama-cpp: unknown #:flash-attn (use 'auto 'enabled 'disabled)"
             (llama-flash-attn self))))
    (let ((ctx (swig:llama-init-from-model (llama-model self) params)))
      (when (not ctx)
        (swig:llama-model-free (llama-model self))
        (slot-set! self 'model #f)
        (error "guile-llama-cpp: failed to create llama context"))
      (slot-set! self 'ctx ctx)
      ;; llama.cpp may clamp n-ctx/n-batch; keep slots reflecting the actual context
      (slot-set! self 'n-ctx (swig:llama-n-ctx ctx))
      (slot-set! self 'n-batch (swig:llama-n-batch ctx)))))

(define (build-sampler! self)
  (let ((chain (swig:llama-sampler-chain-init
                (swig:llama-sampler-chain-default-params))))
    (define (add s)
      (when (not s)
        (swig:llama-sampler-free chain)
        (release-native! self)
        (error "guile-llama-cpp: failed to build sampler chain"))
      (swig:llama-sampler-chain-add chain s))
    (when (not chain)
      (release-native! self)
      (error "guile-llama-cpp: failed to create sampler chain"))
    (when (llama-grammar self)
      (add (swig:llama-sampler-init-grammar (llama-vocab self)
                                            (llama-grammar self)
                                            (llama-grammar-root self))))
    (when (or (> (llama-repeat-penalty self) 1.0)
              (> (llama-repeat-freq self) 0.0)
              (> (llama-repeat-presence self) 0.0))
      (add (swig:llama-sampler-init-penalties
            (llama-n-vocab self) (llama-penalty-last-n self)
            (llama-repeat-penalty self) (llama-repeat-freq self)
            (llama-repeat-presence self))))
    (when (> (llama-top-k self) 0)
      (add (swig:llama-sampler-init-top-k (llama-top-k self))))
    (when (< (llama-typical-p self) 1.0)
      (add (swig:llama-sampler-init-typical (llama-typical-p self) 1)))
    (when (< (llama-top-p self) 1.0)
      (add (swig:llama-sampler-init-top-p (llama-top-p self) 1)))
    (when (> (llama-min-p self) 0.0)
      (add (swig:llama-sampler-init-min-p (llama-min-p self) 1)))
    (when (and (not (llama-mirostat self))
               (> (llama-temp self) 0.0)
               (not (= (llama-temp self) 1.0)))
      (add (swig:llama-sampler-init-temp (llama-temp self))))
    (cond
     ((eq? (llama-mirostat self) 1)
      (add (swig:llama-sampler-init-mirostat (llama-n-vocab self)
                                             (llama-seed self)
                                             (llama-mirostat-tau self)
                                             (llama-mirostat-eta self)
                                             100)))
     ((eq? (llama-mirostat self) 2)
      (add (swig:llama-sampler-init-mirostat-v2 (llama-seed self)
                                                (llama-mirostat-tau self)
                                                (llama-mirostat-eta self))))
     ((eq? (llama-mirostat self) #f)
      (add (if (<= (llama-temp self) 0.0)
               (swig:llama-sampler-init-greedy)
               (swig:llama-sampler-init-dist (llama-seed self)))))
     (else
      (swig:llama-sampler-free chain)
      (release-native! self)
      (error "guile-llama-cpp: #:mirostat must be #f, 1 or 2" (llama-mirostat self))))
    (slot-set! self 'sampler chain)))

;;; ---- accessors / info ----

(define-method (llama-n-vocab (self <llama>))
  (swig:llama-vocab-n-tokens (llama-vocab self)))

(define-method (llama-model-desc (self <llama>))
  ;; llama.cpp 1.0 llama_model_desc returns the FULL description length and
  ;; truncates the buffer (verified: 13 for any cap <= 13), so n >= cap means
  ;; "did not fit" -- grow and retry as in chat-render; "" covers a genuinely
  ;; empty description and the -1 failure (output buffer cleared).
  ;; subbytevector is not exported by (rnrs bytevectors) on all guile 3.0
  ;; releases; bytevector-copy! is, so copy the prefix instead of slicing.
  (let retry ((cap 64))
    (let ((buf (make-bytevector cap 0)))
      (let ((n (swig:llama-model-desc (llama-model self) buf)))
        (cond
         ((< n 0) "")
         ((>= n cap) (retry (* 2 (+ n 1))))
         (else
          (let ((out (make-bytevector n 0)))
            (bytevector-copy! buf 0 out 0 n)
            (utf8->string out))))))))

;;; ---- reset ----

(define-method (llama-reset (self <llama>))
  (swig:llama-memory-clear (swig:llama-get-memory (llama-ctx self)) #t)
  (swig:llama-sampler-reset (llama-sampler self)))

;;; ---- low-level shared utilities (used by Task 5 methods) ----

(define (list->token-array tokens)
  "store a list of integer token ids into a fresh carrays llama_token array;
returns (values array count)"
  (let* ((n (length tokens))
         (arr (swig:new-llama-token-array (max n 1))))
    (let fill ((i 0) (rest tokens))
      (when (< i n)
        (swig:llama-token-array-setitem arr i (car rest))
        (fill (+ i 1) (cdr rest))))
    (values arr n)))

(define (decode-checked self batch)
  (let ((r (swig:llama-decode (llama-ctx self) batch)))
    (when (not (= r 0))
      (error "guile-llama-cpp: llama-decode failed with code" r))))

(define (join-bytevectors bvs)
  "concatenate a list of bytevectors; (rnrs bytevectors) does not export
   bytevector-append on all guile 3.0 releases, so do it with bytevector-copy!"
  (let* ((total (apply + (map bytevector-length bvs)))
         (out (make-bytevector total 0)))
    (let loop ((bvs bvs) (pos 0))
      (when (pair? bvs)
        (let ((len (bytevector-length (car bvs))))
          (bytevector-copy! (car bvs) 0 out pos len)
          (loop (cdr bvs) (+ pos len)))))
    out))

;;; ---- tokenization ----

(define* (llama-tokenize self text #:key (add-special #t) (parse-special #f))
  (let retry ((cap (max 32 (* 4 (+ 1 (string-length text))))))
    (let ((arr (swig:new-llama-token-array cap)))
      (let ((n (swig:llama-tokenize (llama-vocab self) text
                                    (swig:llama-token-array-cast arr) cap
                                    add-special parse-special)))
        (if (< n 0)
            (begin
              (swig:delete-llama-token-array arr)
              (retry (- n)))
            (let collect ((i 0) (acc '()))
              (if (>= i n)
                  (begin
                    (swig:delete-llama-token-array arr)
                    (reverse acc))
                  (collect (+ i 1)
                           (cons (swig:llama-token-array-getitem arr i) acc)))))))))

(define* (llama-detokenize self tokens #:key (remove-special #t) (unparse-special #f))
  (receive (arr n) (list->token-array tokens)
    (let retry ((cap (max 64 (* 8 (+ 1 n)))))
      (let ((buf (make-bytevector cap 0)))
        (let ((r (swig:glc-detokenize (llama-vocab self)
                                      (swig:llama-token-array-cast arr) n
                                      buf remove-special unparse-special)))
          (if (< r 0)
              (retry (- r))
              (begin
                (swig:delete-llama-token-array arr)
                (let ((out (make-bytevector r 0)))
                  (bytevector-copy! buf 0 out 0 r)
                  (utf8->string out)))))))))

;;; ---- evaluation and generation ----

(define-method (llama-eval (self <llama>) tokens)
  (when (null? tokens)
    (error "guile-llama-cpp: llama-eval called with empty token list"))
  (let ((chunk-size (max 1 (llama-n-batch self))))
    (let outer ((rest tokens))
      (when (pair? rest)
        (let*-values (((chunk tail) (split-at-most rest chunk-size)))
          (receive (arr n) (list->token-array chunk)
            (decode-checked self
              (swig:glc-batch-get-one (swig:llama-token-array-cast arr) n))
            (swig:delete-llama-token-array arr))
          (outer tail))))))

(define (split-at-most lst n)
  (let loop ((lst lst) (i 0) (acc '()))
    (if (or (null? lst) (>= i n))
        (values (reverse acc) lst)
        (loop (cdr lst) (+ i 1) (cons (car lst) acc)))))

(define (token-piece self token)
  "bytevector of the UTF-8 text of one token piece"
  (let ((n (swig:llama-token-to-piece (llama-vocab self) token
                                      (make-bytevector 8 0) 0 #f)))
    (cond
     ((> n 0)
      (let ((buf (make-bytevector 8 0)))
        (swig:llama-token-to-piece (llama-vocab self) token buf 0 #f)
        (let ((out (make-bytevector n 0)))
          (bytevector-copy! buf 0 out 0 n)
          out)))
     ((= n 0) (make-bytevector 0))
     (else
      (let ((buf (make-bytevector (- n) 0)))
        (swig:llama-token-to-piece (llama-vocab self) token buf 0 #f)
        buf)))))

(define (split-decodable-utf8 bv)
  "decode the longest valid UTF-8 prefix of bv; returns (values string carry-bytevector).
generated pieces may split multi-byte characters, so a trailing carry is expected and
must be prepended to the next piece; bytes that never decode (invalid lead bytes left
after a complete prefix, or a sequence still truncated at end of stream) stay in carry"
  (let ((len (bytevector-length bv)))
    (let loop ((k len))
      (if (zero? k)
          (values "" bv)
          (let ((head (catch 'decoding-error
                        (lambda ()
                          (let ((tmp (make-bytevector k)))
                            (bytevector-copy! bv 0 tmp 0 k)
                            (utf8->string tmp)))
                        (lambda args #f))))
            (if head
                (let ((carry (make-bytevector (- len k))))
                  (bytevector-copy! bv k carry 0 (- len k))
                  (values head carry))
                (loop (- k 1))))))))

(define (generate! self n-predict callback)
  "sampling loop after the prompt has been evaluated; returns list of piece bytevectors.
when callback is set, pieces are streamed as complete UTF-8 strings: a pending
bytevector carries bytes of a character split across piece boundaries; the raw
bytevectors are still accumulated unchanged for the final joined decode"
  (let loop ((count 0) (pieces '()) (pending (make-bytevector 0)))
    (let ((id (swig:llama-sampler-sample (llama-sampler self)
                                         (llama-ctx self) -1)))
      (cond
       ((or (>= count n-predict)
            (swig:llama-vocab-is-eog (llama-vocab self) id))
        ;; final flush of a character truncated by end-of-generation; if even the
        ;; longest prefix does not decode, the tail is corrupt model output and
        ;; is dropped silently (the callback only ever sees valid strings)
        (when (and callback (> (bytevector-length pending) 0))
          (receive (text) (split-decodable-utf8 pending)
            (when (> (string-length text) 0)
              (callback text))))
        (reverse pieces))
       (else
        (let ((piece (token-piece self id)))
          ;; pending is only threaded when a callback consumes decoded text;
          ;; without one, skip the merge/decode machinery entirely
          (let ((pending
                 (if callback
                      (let ((merged (if (zero? (bytevector-length pending))
                                        piece
                                        (join-bytevectors (list pending piece)))))
                        (receive (text carry) (split-decodable-utf8 merged)
                          (when (> (string-length text) 0)
                            (callback text))
                          carry))
                      pending)))
            (receive (arr n) (list->token-array (list id))
              (decode-checked self
                (swig:glc-batch-get-one (swig:llama-token-array-cast arr) n))
              (swig:delete-llama-token-array arr))
            (loop (+ count 1) (cons piece pieces) pending))))))))

(define* (llama-complete self prompt
           #:key (n-predict 128) (add-special #t) (parse-special #f)
           (callback #f))
  (llama-reset self)
  (llama-eval self
    (llama-tokenize self prompt
      #:add-special add-special #:parse-special parse-special))
  (let ((pieces (generate! self n-predict callback)))
    (if (null? pieces)
        ""
        (utf8->string (join-bytevectors pieces)))))

;;; ---- chat ----

(define (chat-render tmpl messages add-ass)
  (let ((roles (map car messages))
        (contents (map cdr messages)))
    (let retry ((cap 256))
      (let ((buf (make-bytevector cap 0)))
        (let ((n (swig:glc-chat-apply-template tmpl roles contents add-ass buf)))
          (cond
           ((< n 0)
            (error "guile-llama-cpp: chat template rendering failed" n tmpl))
           ((>= n cap)
            ;; v1.0.0 returns the full needed size and truncates the buffer
            (retry (* 2 (+ n 1))))
           (else
            (let ((out (make-bytevector n 0)))
              (bytevector-copy! buf 0 out 0 n)
              (utf8->string out)))))))))

(define* (llama-chat self messages
           #:key (n-predict 128) (callback #f) (add-generation-prompt #t))
  (let ((tmpl (swig:glc-model-chat-template (llama-model self))))
    (when (or (not tmpl) (string-null? tmpl))
      (error "guile-llama-cpp: model provides no chat template; use llama-complete"))
    (llama-complete self
      (chat-render tmpl messages add-generation-prompt)
      #:n-predict n-predict
      #:callback callback
      #:parse-special #t)))

;;; ---- embeddings ----

(define-method (llama-embed (self <llama>) text)
  (when (not (llama-embeddings? self))
    (error "guile-llama-cpp: llama-embed requires #:embeddings #t at construction"))
  (llama-reset self)
  (llama-eval self (llama-tokenize self text))
  (let* ((n (swig:llama-model-n-embd (llama-model self)))
         (ptr (if (memq (llama-pooling self) '(mean cls last))
                  (swig:llama-get-embeddings-seq (llama-ctx self) 0)
                  (swig:llama-get-embeddings-ith (llama-ctx self) -1))))
    (when (not ptr)
      (error "guile-llama-cpp: no embeddings available for pooling" (llama-pooling self)))
    (let ((arr (swig:float-array-frompointer ptr)))
      (let loop ((i 0) (acc '()))
        (if (>= i n)
            (reverse acc)
            (loop (+ i 1) (cons (swig:float-array-getitem arr i) acc)))))))

;;; ---- state ----

(define* (llama-save-state self path #:key (tokens '()))
  (receive (arr n) (list->token-array tokens)
    (let ((ok (swig:llama-state-save-file (llama-ctx self) path
                                          (swig:llama-token-array-cast arr) n)))
      (swig:delete-llama-token-array arr)
      (when (not ok)
        (error "guile-llama-cpp: failed to save state" path))
      #t)))

(define-method (llama-restore-state (self <llama>) path)
  (let* ((cap (+ (llama-n-ctx self) (llama-n-batch self)))
         (arr (swig:new-llama-token-array cap)))
    (let ((n (swig:glc-state-load-file (llama-ctx self) path
                                       (swig:llama-token-array-cast arr) cap)))
      (let ((tokens (let collect ((i 0) (acc '()))
                      (if (>= i n)
                          (reverse acc)
                          (collect (+ i 1)
                                   (cons (swig:llama-token-array-getitem arr i) acc))))))
        (swig:delete-llama-token-array arr)
        (when (zero? n)
          (error "guile-llama-cpp: failed to restore state" path))
        tokens))))

;;; exported names
(export <llama>
        llama-model llama-ctx llama-vocab llama-sampler
        llama-n-ctx llama-n-batch llama-n-vocab llama-model-desc
        llama-pooling llama-embeddings?
        llama-reset close-llama
        llama-tokenize llama-detokenize llama-eval
        llama-complete llama-chat llama-embed
        llama-save-state llama-restore-state)
