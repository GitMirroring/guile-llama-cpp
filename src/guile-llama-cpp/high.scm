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
  ;; subbytevector is not exported by (rnrs bytevectors) on all guile 3.0
  ;; releases; bytevector-copy! is, so copy the prefix instead of slicing.
  (let ((buf (make-bytevector 256 0)))
    (let* ((n (swig:llama-model-desc (llama-model self) buf))
           (len (max n 0))
           (out (make-bytevector len 0)))
      (bytevector-copy! buf 0 out 0 len)
      (utf8->string out))))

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

;;; exported names
(export <llama>
        llama-model llama-ctx llama-vocab llama-sampler
        llama-n-ctx llama-n-batch llama-n-vocab llama-model-desc
        llama-pooling llama-embeddings?
        llama-reset close-llama)
