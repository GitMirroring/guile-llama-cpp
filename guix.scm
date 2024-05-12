;;;     Copyright 2024 Li-Cheng (Andy) Tai
;;;                      atai@atai.org

;;;     based on guix.scm of guile-gi,
;;;     Copyright (C) 2019 Jan Nieuwenhuizen <janneke@gnu.org>
;;;
;;;     guile_llama_cpp is free software: you can redistribute it and/or modify it
;;;     under the terms of the GNU Lesser General Public License as published by the Free
;;;     Software Foundation, either version 3 of the License, or (at your option)
;;;     any later version.
;;;
;;;     guile_llama_cpp is distributed in the hope that it will be useful, but WITHOUT
;;;     ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
;;;     FITNESS FOR A PARTICULAR PURPOSE. See the GNU Lesser General Public License for
;;;     more details.
;;;
;;;     You should have received a copy of the  GNULesser  General Public License along with
;;;     guile_llama_cpp. If not, see http://www.gnu.org/licenses/.
;;; Commentary:
;;
;; GNU Guix development package.
;;
;; To build and install, run:
;;
;;   guix package -f guix.scm
;;
;; To build it, but not install it, run:
;;
;;   guix build -f guix.scm
;;
;; To use as the basis for a development environment, run:
;;
;;   guix shell -D -f guix.scm
;;
;;; Code:
(use-modules (guix packages)
             ((guix licenses) #:prefix license:)
             (guix git-download)
             (guix gexp)
             (guix build-system cmake)
             (guix build-system gnu)
             (guix utils)
             (gnu packages)
             (gnu packages autotools)
             (gnu packages gettext)
             (gnu packages guile)
             (gnu packages guile-xyz)
             (gnu packages libffi)
             (gnu packages machine-learning)
             (gnu packages pkg-config)
             (gnu packages python)
             (gnu packages python-science)
             (gnu packages python-xyz)
             (gnu packages swig)
             (gnu packages texinfo)
             (ice-9 match))

(define %source-dir (dirname (current-filename)))


(define-public llama-cpp-git  ;embedded a specific version of llama.cpp for ease of development
  (let ((commit "fed0108491a3a3cbec6c6480dc8667ffff9d7659")
        (revision "2"))
    (package
      (name "llama-cpp")
      (version (git-version "0.0.0" revision commit))
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/ggerganov/llama.cpp")
               (commit commit)))
         (file-name (git-file-name name version))
         (sha256
          (base32 "16rm9gy0chd6k07crm8rkl2j3hg7y7h0km7k6c8q7bmm2jrd64la"))))
      (build-system cmake-build-system)
      (arguments
       (list
        #:configure-flags #~'("-DLLAMA_BLAS=ODD"
                              "-DLLAMA_BLAS_VENDOR=OpenBLAS"

                              "-DLLAMA_NATIVE=OFF" ;no '-march=native'
                              "-DLLAMA_FMA=OFF"    ;and no '-mfma', etc.
                              "-DLLAMA_AVX2=OFF"
                              "-DLLAMA_AVX512=OFF"
                              "-DLLAMA_AVX512_VBMI=OFF"
                              "-DLLAMA_AVX512_VNNI=OFF")

        #:modules '((ice-9 textual-ports)
                    (guix build utils)
                    ((guix build python-build-system) #:prefix python:)
                    (guix build cmake-build-system))
        #:imported-modules `(,@%cmake-build-system-modules
                             (guix build python-build-system))
        #:phases
        #~(modify-phases %standard-phases
            (add-after 'unpack 'disable-unrunable-tests
               ; test-eval-callback downloads ML model from network, cannot run
               ; in Guix build environment
               (lambda _
                   (substitute* '("examples/eval-callback/CMakeLists.txt")
                       (("add_test") "#add_test"))
                   (substitute* '("examples/eval-callback/CMakeLists.txt")
                       (("set_property") "#set_property"))
                   #t))
            (add-before 'install 'install-python-scripts
              (lambda _
                (let ((bin (string-append #$output "/bin/")))
                  (define (make-script script)
                    (let ((suffix (if (string-suffix? ".py" script) "" ".py")))
                      (call-with-input-file
                          (string-append "../source/" script suffix)
                        (lambda (input)
                          (call-with-output-file (string-append bin script)
                            (lambda (output)
                              (format output "#!~a/bin/python3\n~a"
                                      #$(this-package-input "python")
                                      (get-string-all input))))))
                      (chmod (string-append bin script) #o555)))
                  (mkdir-p bin)
                  (make-script "convert-hf-to-gguf")
                  (make-script "convert-llama-ggml-to-gguf")
                  (make-script "convert-lora-to-ggml")
                  (make-script "convert-persimmon-to-gguf")
                  (make-script "convert"))))
            (add-after 'install-python-scripts 'wrap-python-scripts
              (assoc-ref python:%standard-phases 'wrap))
            (add-after 'install  'install-main
              (lambda _
                (copy-file "bin/main" (string-append #$output "/bin/llama")))))))
      (inputs (list python))
      (native-inputs (list pkg-config))
      (propagated-inputs
       (list python-numpy  python-sentencepiece))
      (properties '((tunable? . #true))) ;use AVX512, FMA, etc. when available
      (home-page "https://github.com/ggerganov/llama.cpp")
      (synopsis "Port of Facebook's LLaMA model in C/C++")
      (description "This package provides a port to Facebook's LLaMA collection
of foundation language models.  It requires models parameters to be downloaded
independently to be able to run a LLaMA model.")
      (license license:expat))))


(package
  (name "guile_llama_cpp")
  (version "0.1")
  (source (local-file %source-dir
                        #:recursive? #t
                        #:select? (git-predicate %source-dir)))
  (build-system gnu-build-system)
  (arguments `())
  (native-inputs
    (list autoconf
      automake
      pkg-config))
  (inputs (list
  		  guile-3.0
  		  guile-lib
  		  llama-cpp-git
  		  swig-next))
  (synopsis "")
  (description "")
  (home-page "")
  (license license:lgpl3+))

