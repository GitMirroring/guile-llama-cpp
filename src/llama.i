/* llama.i, copied from llama.h */

%module "guile-llama-cpp"
%include "cpointer.i"
%{
#include "llama.h"
%}
%pointer_functions(int64_t, int64p)
%include "llama_c_header.h"
