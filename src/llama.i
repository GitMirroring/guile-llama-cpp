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


%include "llama_c_header.h"

%inline %{
llama_token *llama_token_array_create(size_t n) {
    return (llama_token*) malloc(sizeof(llama_token) * n);
}
%}