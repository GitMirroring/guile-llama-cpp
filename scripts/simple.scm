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

(use-modules (guile-llama-cpp high)
             (oop goops)
             (ice-9 format)
             (ice-9 match))

(define (main args)
  (match args
    ((_ prompt-text model-path)
     (let ((m (make <llama>
                #:model-path model-path
                #:n-ctx 2048
                #:temp 0.8
                #:threads 8
                #:threads-batch 8)))
       (let ((reply (llama-complete m prompt-text
                              #:n-predict 512
                              #:callback (lambda (piece)
                                           (display piece)
                                           (force-output)))))
         (newline)
         (format #t "~%LLM reply: ~a~%" reply)
         (close-llama m)
         (exit 0))))
    (_
     (format #t "Usage: ~a PROMPT MODEL.GGUF~%" (car args))
     (exit 1))))
