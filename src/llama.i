/* llama.i, copied from llama.h */

%module "guile-llama-cpp"
%{
#include "llama.h"
%}

%include typemaps.i

%typemap(out) int64_t {
    $result = scm_from_int64($1);
}

%include "llama_c_header.h"
