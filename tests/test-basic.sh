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

# locate libllama: (i) ask pkg-config with the AMBIENT PKG_CONFIG_PATH (the
# installation configure used, wherever the user put it), (ii) the
# .local-llama dev-provisioning directory; accept whichever directory
# actually contains the library (soname .so.1 or bare .so)
LLAMA_LIBDIR=""
for dir in "$(pkg-config --variable=libdir llama 2>/dev/null)" \
           "$(PKG_CONFIG_PATH="$abs_top_srcdir/.local-llama/installed/lib/pkgconfig" pkg-config --variable=libdir llama 2>/dev/null)"; do
    if test -n "$dir" && { test -e "$dir/libllama.so.1" || test -e "$dir/libllama.so"; }; then
        LLAMA_LIBDIR="$dir"
        break
    fi
done

if test ! -f "$GUILE_LLAMA_CPP_LIB" || test -z "$LLAMA_LIBDIR"; then
    echo "SKIP: libguile_llama_cpp.so or libllama.so not found -- run configure && make, with PKG_CONFIG_PATH pointing at the lib/pkgconfig directory of your llama.cpp installation (also probed $abs_top_srcdir/.local-llama/installed/lib/pkgconfig)"
    exit 77
fi

LD_LIBRARY_PATH="${LLAMA_LIBDIR}:${LD_LIBRARY_PATH}"
export GUILE_LOAD_PATH GUILE_LOAD_COMPILED_PATH GUILE_LLAMA_CPP_LIB GUILE_LLAMA_CPP_QUIET LD_LIBRARY_PATH

exec guile --no-auto-compile -s "$abs_top_srcdir/tests/test-basic.scm"
