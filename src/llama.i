/* llama.i, copied from llama.h */

%module guile_llama_cpp
%{
#include "llama.h"
%}

%include "llama_c_header.h"

%scheme %{ (load-extension "./libguile_llama_cpp.so" "SWIG_init") %}