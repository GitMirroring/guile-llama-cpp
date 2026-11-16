# guile_llama_cpp

GNU Guile binding for llama.cpp

Version 0.3, Copyright 2024-2026 Li-Cheng (Andy) Tai, atai@atai.org

Guile_llama_cpp wraps around llama.cpp APIs so llama.cpp can be accessed from Guile scripts and programs, in a manner
similar to llama-cpp-python allowing the use of llama.cpp in Python programs.
It provides a high-level GOOPS API modeled on llama-cpp-python's `Llama`
class, a low-level module wrapping the llama.cpp C API near 1:1, and simple
Guile scripts to allow simple "chat" with a LLM in gguf format.

## Project Information

guile_llama_cpp releases are available from http://download.savannah.nongnu.org/releases/guile-llama-cpp/
sources in git repo at https://git.savannah.nongnu.org/git/guile-llama-cpp.git
Bug tracker at https://savannah.nongnu.org/bugs/?group=guile-llama-cpp
Mailing lists can be accessed at https://savannah.nongnu.org/mail/?group=guile-llama-cpp
Currently, we have three mailing lists:
    bug-guile-llama-cpp@nongnu.org for bug reports and general development discussions
    guile-llama-cpp@nongnu.org for general  user discussions
    info-guile-llama-cpp@nongnu.org for release and other announcements

## setup and build

guile_llama_cpp is written in GNU Guile and C++ and requires

Swig 4.0 or later, GNU guile 3.0, and llama.cpp version 1.0 or later
installed on your system, built with its shared libraries and pkg-config
support. Point PKG_CONFIG_PATH at the lib/pkgconfig directory of your
llama.cpp installation, for example:

export PKG_CONFIG_PATH=/path/to/llama.cpp/installed/lib/pkgconfig

From sources, guile_llama_cpp can be built via the usual GNU convention,

./autogen.sh
./configure --prefix=<install dir>
make
make check    # optional; set GUILE_LLAMA_CPP_TEST_MODEL to a gguf file

make install

If ./autogen.sh reports that it cannot find Guile's autoconf macros
(guile.m4), your Guile installation keeps them outside the default aclocal
search path; point ACLOCAL_PATH at them before running ./autogen.sh, for
example:

export ACLOCAL_PATH=/path/to/guile/share/aclocal

If you are running GNU Guix on your system, you can get a shell with all needed dependencies set up with

guix shell -D -f guix.scm

and then use the usual configure && make && make install commands to build.

## using the scheme API

The high-level API is modeled on llama-cpp-python's `Llama` class: one
object of class `<llama>` holds the model, context and sampler chain; all
sampling happens inside llama.cpp.

```scheme
(use-modules (guile-llama-cpp high))

(define m (make <llama> #:model-path "Phi-3-mini-4k-instruct-q4.gguf"
                #:n-ctx 2048 #:temp 0.8))
(llama-complete m "What is GNU?" #:n-predict 128)
(llama-chat m `(("user" . "Hello!")))
(define toks (llama-tokenize m "hello world"))
(llama-detokenize m toks)   ; => the text again
(close-llama m)
```

Constructor keywords, besides `#:model-path`, are `#:n-ctx`, `#:n-batch`,
`#:n-gpu-layers`, `#:threads`, `#:threads-batch`, `#:embeddings`,
`#:pooling`, `#:flash-attn`, `#:seed`, `#:temp`, `#:top-k`, `#:top-p`,
`#:min-p`, `#:typical-p`, `#:repeat-penalty`, `#:repeat-freq`,
`#:repeat-presence`, `#:penalty-last-n`, `#:mirostat`, `#:mirostat-tau`,
`#:mirostat-eta`, `#:grammar` and `#:grammar-root`; defaults and the full
contract are in src/guile-llama-cpp/high.scm. Besides generation and chat,
the class supports `llama-eval`, `llama-embed`, `llama-save-state`,
`llama-restore-state`, `llama-reset`, `close-llama`, and accessors such as
`llama-model`, `llama-ctx`, `llama-vocab`, `llama-n-ctx`, `llama-n-vocab`
and `llama-model-desc`.

`#:callback` in `llama-complete`/`llama-chat` receives the generated text
piece by piece as it is produced; pieces always carry whole UTF-8
characters even when the model splits one across tokens.

For embeddings construct the model with `#:embeddings #t` (usually together
with a `#:pooling` type) and call `llama-embed`:

```scheme
(define e (make <llama> #:model-path model-path
                #:embeddings #t #:pooling 'mean))
(llama-embed e "hello world")   ; => a list of floats
```

The low-level C API is wrapped in module `(guile-llama-cpp)`, reflecting
the llama.cpp 1.0 API with kebab-case names, e.g. llama-model-load-from-file,
llama-model-get-vocab, llama-sampler-chain-init. The module
`(guile-llama-cpp loader)` locates and loads the extension library; set
`GUILE_LLAMA_CPP_LIB` if libguile_llama_cpp.so is installed in a nonstandard
place, otherwise the dynamic linker must find it (together with the
llama.cpp shared libraries) via LD_LIBRARY_PATH — `make install` into the
default libdir, or `./pre-inst-env` from the build tree, take care of this.
When llama.cpp returns NULL (e.g. `llama-model-load-from-file` on a file that
exists but is not a loadable GGUF) the low-level binding returns `#f`; the
high-level `<llama>` constructor turns such a failure into a descriptive
Scheme error instead of dereferencing NULL.

## environment variables

| variable | purpose |
| --- | --- |
| PKG_CONFIG_PATH | at build time, must find llama.pc from your llama.cpp installation |
| LD_LIBRARY_PATH | at run time, must include the directory holding the llama.cpp shared libraries (libllama.so); set up by pre-inst-env when running from the build tree |
| GUILE_LLAMA_CPP_LIB | full path of libguile_llama_cpp.so when it is not on the dynamic linker path |
| GUILE_LLAMA_CPP_QUIET | set to 1 to suppress the banner printed when the library loads |
| GUILE_LLAMA_CPP_TEST_MODEL | gguf file used by the `make check` test suite (tests skip when unset) |

## run

To use guile_llama_cpp to chat with a LLM (Large Language Model), you need to first download a LLM in gguf format.
See instructions on the web such as https://stackoverflow.com/questions/67595500/how-to-download-a-model-from-huggingface

As an example, using a "smaller" LLM "Phi-3-mini" from Microsoft; we would first download the model in gguf format via wget:

wget https://huggingface.co/microsoft/Phi-3-mini-4k-instruct-gguf/resolve/main/Phi-3-mini-4k-instruct-q4.gguf

then, after `make install`, you can chat with it:

simple.scm "What is llama.cpp?" Phi-3-mini-4k-instruct-q4.gguf

running from the build tree instead, prefix the command with

./pre-inst-env

as it sets up the needed paths and environment variables for proper guile invocation, e.g.

./pre-inst-env scripts/simple.scm "What is llama.cpp?" Phi-3-mini-4k-instruct-q4.gguf

The general form to do a chat with a model is to invoke the script scripts/simple.scm

simple.scm prompt_text model_file_path

The script chat.scm provides more complete control over the chat parameters,
using the model's chat template and keeping multi-turn history with -i

chat.scm [-v] [-h]
 [-c context_length]
 [-n prediction_length]
 [-t temperature]
 -m model_path
 [-p prompt]
 [-i]

It also accepts a long option --repeat-penality (misspelling preserved for
compatibility with earlier releases, omitted from the help text) that sets
the repetition penalty.

The script tokenize.scm shows the token ids of a text and the round-tripped
detokenized text

tokenize.scm text model_file_path

## roadmap

* support for interactive, continuous chat
* support for expose the LLM as a web end point, using a web server built in Guile, so
  the LLM can be exposed via a web interface, to allow chatting with remote users
* support for embedding LLMs in Guile programs for scenarios like LLM driven software
  agents

## license

Copyright 2024-2026 Li-Cheng (Andy) Tai
atai@atai.org

guile_llama_cpp is free software: you can redistribute it and/or modify it
under the terms of the GNU Lesser General Public License as published by the
Free Software Foundation, either version 3 of the License, or (at your
option) any later version.

guile_llama_cpp is distributed in the hope that it will be useful, but
WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY
or FITNESS FOR A PARTICULAR PURPOSE. See the GNU Lesser General Public
License for more details.

You should have received a copy of the GNU Lesser General Public License
along with guile_llama_cpp. If not, see <https://www.gnu.org/licenses/>.

Hopefully this program is useful to you.

## changes
   version 0.3      20261115
      * ported to llama.cpp 1.0: new model/context lifecycle, vocab API,
        sampler-chain sampling in C (replacing the sample free functions
        removed upstream; the old loader and context-creation entry points
        are gone)
      * new high-level GOOPS API (guile-llama-cpp high): <llama> class with
        llama-complete, llama-chat, llama-embed, llama-tokenize/detokenize,
        llama-save-state/restore-state, modeled on llama-cpp-python
      * module split: (guile-llama-cpp) keeps the raw SWIG bindings; new
        (guile-llama-cpp loader) loads the extension library
      * keyword-taking entry points (llama-complete, llama-chat, ...) are
        plain procedures rather than GOOPS generics, as Guile 3.0 cannot
        parse define-method together with keyword arguments
      * build: llama.cpp detected via pkg-config; test suite with make check
      * chat scripts rewritten on the high-level API; the old --embedding
        script flag is gone, embeddings are available via llama-embed

   version 0.2      20240629
      * introduction of chat.scm, with more control over char parameters
      * chat scripts now output long replies from LLM

   version 0.1.2    20240604
      * further fixes for license consistency

   Version 0.1.1    20240603
      * fixing packaging issues, license notices and typos

   Version 0.1      20240602
      * initial release
