/* llama.i, copied from llama.h */

%module "guile-llama-cpp"
%{
#include "llama.h"
%}

%include "guile_typemap.i"

%include "llama_c_header.h"
