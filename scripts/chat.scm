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
             (ice-9 rdelim)
             (ice-9 getopt-long)
             (ice-9 match))

(define (stream-piece piece)
  (display piece)
  (force-output))

;; messages kept newest-first; llama-chat wants oldest-first
(define (ask m history prompt-text n-predict)
  (let* ((user-msg (cons "user" prompt-text))
         (messages (append (reverse history) (list user-msg))))
    (let ((reply (llama-chat m messages
                       #:n-predict n-predict
                       #:callback stream-piece)))
      (cons (cons "assistant" reply) (cons user-msg history)))))

(define (main args)
  (let* ((option-spec '((version (single-char #\v))
                        (help    (single-char #\h))
                        (prompt  (single-char #\p) (value #t))
                        (model   (single-char #\m) (value #t))
                        (ctx-size (single-char #\c) (value #t))
                        (n-predict (single-char #\n) (value #t))
                        (temperature (single-char #\t) (value #t))
                        (interactive (single-char #\i))
                        (repeat-penality (value #t))))
         (options (getopt-long args option-spec))
         (help-wanted (option-ref options 'help #f))
         (version-wanted (option-ref options 'version #f))
         (interactive (option-ref options 'interactive #f))
         (prompt-text (option-ref options 'prompt ""))
         (model-path (option-ref options 'model ""))
         (ctx-size (string->number (option-ref options 'ctx-size "2048")))
         (n-predict (string->number (option-ref options 'n-predict "1024")))
         (temperature (string->number (option-ref options 'temperature "0.8")))
         (repeat-penalty (string->number (option-ref options 'repeat-penality "1.1"))))
    (if help-wanted
        (begin
          (format #t "Usage: ~a [-v] [-h]~% [-c context_length] [-n prediction_length] [-t temperature]~% -m model_path [-p prompt] [-i]~%" (car args))
          (exit 0)))
    (if version-wanted (exit 0))
    (when (string-null? model-path)
      (format #t "error: -m model_path is required~%")
      (exit 1))
    (let ((m (make <llama>
               #:model-path model-path
               #:n-ctx ctx-size
               #:temp temperature
               #:repeat-penalty repeat-penalty
               #:threads 8
               #:threads-batch 8)))
      (let loop ((history '()) (prompt-text prompt-text))
        (let ((pt (if (string-null? prompt-text)
                      (begin
                        (display "Please enter prompt: ")
                        (read-line))
                      prompt-text)))
          (if (eof-object? pt)
              (begin
                (close-llama m)
                (exit 0))
              (begin
                (let ((new-history (ask m history pt n-predict)))
                  (newline)
                  (if interactive
                      (loop new-history "")
                      (begin
                        (close-llama m)
                        (exit 0)))))))))))
