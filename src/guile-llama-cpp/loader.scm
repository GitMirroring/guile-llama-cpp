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

;;; Loading of the SWIG-generated extension module (guile-llama-cpp).
;;; The shared library is located via the GUILE_LLAMA_CPP_LIB environment
;;; variable, or by the dynamic linker (set LD_LIBRARY_PATH, or install into
;;; a directory known to ld.so).  Set GUILE_LLAMA_CPP_QUIET=1 to suppress
;;; the banner.

(define-module (guile-llama-cpp loader))

(if (not (getenv "GUILE_LLAMA_CPP_QUIET"))
    (begin
      (display "guile_llama_cpp 0.3 Copyright 2024-2026 Li-Cheng (Andy) Tai\n")
      (display "License: GNU LGPL3+\n")))

(load-extension (or (getenv "GUILE_LLAMA_CPP_LIB") "libguile_llama_cpp.so")
                "scm_init_guile_llama_cpp_module")
