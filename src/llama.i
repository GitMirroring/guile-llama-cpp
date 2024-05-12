/* llama.i, copied from llama.h */

%module "guile-llama-cpp"
%{
#include "llama.h"
%}

%include "llama_c_header.h"
