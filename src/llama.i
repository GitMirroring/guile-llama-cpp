/* llama.i, copied from llama.h */

%module "guile-llama-cpp"
%{
#include "llama.h"
%}

%include typemaps.i

%typemap(out) int64_t {
    $result = scm_from_int64($1);
}

%typemap(out) uint64_t {
    $result = scm_from_uint64($1);
}

%typemap(out) int32_t {
    $result = scm_from_int32($1);
}

%typemap(out) uint32_t {
    $result = scm_from_uint32($1);
}

%typemap(out) int {
    $result = scm_from_int($1);
}

%typemap(out) uint {
    $result = scm_from_uint($1);
}

%typemap(out) size_t {
    $result = scm_from_size_t($1);
}

%typemap(out) bool {
    $result = scm_from_bool($1);
}

%typemap(out) float {
    $result = scm_from_float($1);
}

%typemap(out) double {
    $result = scm_from_double($1);
}


%include "llama_c_header.h"
