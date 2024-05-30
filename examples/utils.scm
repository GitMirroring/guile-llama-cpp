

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

;; file meant to be included from other scm files; not standard along script file

(use-modules (ice-9 iconv))     ; for bytevector to string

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
        (utf8->string return-results)))

