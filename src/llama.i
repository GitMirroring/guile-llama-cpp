/* llama.i, copied from llama.h */

%module "guile-llama-cpp"
%{
#include "llama.h"
%}

%include "guile_typemap.i"

%typemap(in) (const char * text, size_t text_len) {
  size_t temp;
  $1 = SWIG_Guile_scm2newstr($input,&temp);
  $2 = temp;
}
%apply (const char * text, size_t text_len) { (const char * text, int32_t text_len) };

%include "carrays.i" // Include SWIG's carrays.i library
%array_class(llama_token, llama_token_array);  // Make a typemap for arrays of llama_token
%array_class(llama_token_data, llama_token_data_carray);  // Make a typemap for C style arrays of llama_token
 // note use "carray" instead of "aray" to avoid name clash with existing struct llama_token_data_array

%include "llama_c_header.h"
