#!/bin/sh
# guile-llama-cpp basic tests
# skips (exit 77) when GUILE_LLAMA_CPP_TEST_MODEL is unset or missing

if test -z "$GUILE_LLAMA_CPP_TEST_MODEL" || test ! -f "$GUILE_LLAMA_CPP_TEST_MODEL"; then
    echo "SKIP: set GUILE_LLAMA_CPP_TEST_MODEL to a gguf model file to run tests"
    exit 77
fi

if test -z "$abs_top_srcdir"; then abs_top_srcdir="$(cd "$(dirname "$0")/.." && pwd)"; fi
if test -z "$abs_top_builddir"; then abs_top_builddir="$(pwd)"; fi

GUILE_LOAD_PATH="$abs_top_srcdir:$abs_top_srcdir/src:${GUILE_LOAD_PATH}"
GUILE_LLAMA_CPP_LIB="${abs_top_builddir}/src/.libs/libguile_llama_cpp.so"
GUILE_LLAMA_CPP_QUIET=1

LLAMA_LIBDIR="$(PKG_CONFIG_PATH=$(cd "$abs_top_srcdir" && pwd)/.local-llama/installed/lib/pkgconfig pkg-config --variable=libdir llama 2>/dev/null)"

if test ! -f "$GUILE_LLAMA_CPP_LIB" || test ! -f "$LLAMA_LIBDIR/libllama.so.1"; then
    echo "SKIP: build tree stale -- libguile_llama_cpp.so or libllama.so.1 not found (run configure && make, and point PKG_CONFIG_PATH at llama.cpp)"
    exit 77
fi

LD_LIBRARY_PATH="${LLAMA_LIBDIR}:${LD_LIBRARY_PATH}"
export GUILE_LOAD_PATH GUILE_LOAD_COMPILED_PATH GUILE_LLAMA_CPP_LIB GUILE_LLAMA_CPP_QUIET LD_LIBRARY_PATH

exec guile --no-auto-compile -s "$abs_top_srcdir/tests/test-basic.scm"
