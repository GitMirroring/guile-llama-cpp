/* llama.i */
/*
    This file is part of guile_llama_cpp.

    guile_llama_cpp is free software: you can redistribute it and/or modify it
    under the terms of the GNU Lesser General Public License as published by the
    Free Software Foundation, either version 3 of the License, or (at your
    option) any later version.

    guile_llama_cpp is distributed in the hope that it will be useful, but
    WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY
    or FITNESS FOR A PARTICULAR PURPOSE. See the GNU Lesser General Public
    License for more details.

    You should have received a copy of the GNU Lesser General Public License
    along with guile_llama_cpp. If not, see <https://www.gnu.org/licenses/>.

*/

%module "guile-llama-cpp"
%{
#include "llama.h"
#include <vector>
#include <string>

void llama_batch_add(
                 struct llama_batch & batch,
                        llama_token   id,
                          llama_pos   pos,
    const std::vector<llama_seq_id> & seq_ids,
                               bool   logits) {
    batch.token   [batch.n_tokens] = id;
    batch.pos     [batch.n_tokens] = pos;
    batch.n_seq_id[batch.n_tokens] = seq_ids.size();
    for (size_t i = 0; i < seq_ids.size(); ++i) {
        batch.seq_id[batch.n_tokens][i] = seq_ids[i];
    }
    batch.logits  [batch.n_tokens] = logits;

    batch.n_tokens++;
}

llama_token_data * llama_token_data_vector_data(std::vector<llama_token_data> &array)  {
    return array.data();
}

/* ---- llama.cpp 1.0 marshaling helpers ---- */

struct llama_batch glc_batch_get_one(llama_token * tokens, int32_t n_tokens) {
    return llama_batch_get_one(tokens, n_tokens);
}

/* renamed buffer arguments so the (char * buf, int32_t length) bytevector
   typemap applies; llama_detokenize's "text" argument is an output */
int32_t glc_detokenize(const llama_vocab * vocab,
                       const llama_token * tokens,
                       int32_t n_tokens,
                       char * buf,
                       int32_t length,
                       bool remove_special,
                       bool unparse_special) {
    return llama_detokenize(vocab, tokens, n_tokens, buf, length,
                            remove_special, unparse_special);
}

int32_t glc_chat_apply_template(const char * tmpl,
                                std::vector<std::string> roles,
                                std::vector<std::string> contents,
                                bool add_ass,
                                char * buf,
                                int32_t length) {
    if (roles.size() != contents.size()) {
        return -2;
    }
    std::vector<llama_chat_message> msgs(roles.size());
    for (size_t i = 0; i < roles.size(); ++i) {
        msgs[i].role    = roles[i].c_str();
        msgs[i].content = contents[i].c_str();
    }
    return llama_chat_apply_template(tmpl, msgs.data(), msgs.size(),
                                     add_ass, buf, length);
}

const char * glc_model_chat_template(const llama_model * model) {
    return llama_model_chat_template(model, nullptr);
}

int32_t glc_state_load_file(struct llama_context * ctx,
                            const char * path_session,
                            llama_token * tokens_out,
                            int32_t n_token_capacity) {
    size_t n_token_count_out = 0;
    bool ok = llama_state_load_file(ctx, path_session, tokens_out,
                                    (size_t) n_token_capacity,
                                    &n_token_count_out);
    return ok ? (int32_t) n_token_count_out : 0;
}
%}

%import "ggml_shim.i"
%include "guile_typemap.i"
%include "std_string.i"

%typemap(in) (char *buf, int32_t length) {
    $1 = (char*) SCM_BYTEVECTOR_CONTENTS($input);
    $2 = SCM_BYTEVECTOR_LENGTH($input);
}

/* llama_model_desc / llama_model_meta_* use (buf, buf_size) naming */
%typemap(in) (char * buf, size_t buf_size) {
    $1 = (char*) SCM_BYTEVECTOR_CONTENTS($input);
    $2 = (size_t) SCM_BYTEVECTOR_LENGTH($input);
}

%typemap(in) (const char * text, size_t text_len) {
  size_t temp;
  $1 = SWIG_Guile_scm2newstr($input,&temp);
  $2 = temp + 1; // for some reason the temp is set to strlen()input) -1, see ./Lib/guile/guile_scm_run.swg
}
%apply (const char * text, size_t text_len) { (const char * text, int32_t text_len) };

/* Documented binding semantic: when a llama.cpp constructor/accessor returns
   NULL (e.g. llama_model_load_from_file on a non-loadable file), the guile
   backend's default SWIGTYPE * out typemap would wrap the NULL pointer as a
   typed pointer object (truthy), so Scheme guards like (when (not model) ...)
   never fire and later calls dereference NULL and segfault.  Override the
   default so any NULL SWIGTYPE * becomes #f.  The guile backend has no
   $1_isnull and no SWIG_as_voidptr (those are python/php constructs); its
   SWIG_NewPointerObj macro already casts to (void*), so test $1 directly.
   This also covers float * (llama_get_embeddings*).  The NULL-guarded entry
   points (model/ctx/sampler constructors) are non-const returns, but
   const-qualified pointer returns (e.g. llama_model_get_vocab) map NULL to #f
   the same way: SWIG strips const when resolving out-typemaps, so this rule
   applies unchanged.  All Scheme-side guards test falsiness, so #f is the
   correct value in every case. */
%typemap(out) SWIGTYPE * %{
  if ($1)
    $result = SWIG_NewPointerObj($1, $1_descriptor, 0);
  else
    $result = SCM_BOOL_F;
%}

%include "llama_c_header.h"

namespace std {
    %template(llama_seq_id_vector) vector<llama_seq_id>;
    %template(llama_token_data_vector) vector<llama_token_data>;
    %template(string_vector) vector<std::string>;
}

extern void llama_batch_add(
                 struct llama_batch & batch,
                        llama_token   id,
                          llama_pos   pos,
    const std::vector<llama_seq_id> & seq_ids,
                               bool   logits);
extern llama_token_data * llama_token_data_vector_data(std::vector<llama_token_data> &array);

extern struct llama_batch glc_batch_get_one(llama_token * tokens, int32_t n_tokens);
extern int32_t glc_detokenize(const llama_vocab * vocab, const llama_token * tokens,
                              int32_t n_tokens, char * buf, int32_t length,
                              bool remove_special, bool unparse_special);
extern int32_t glc_chat_apply_template(const char * tmpl,
                                       std::vector<std::string> roles,
                                       std::vector<std::string> contents,
                                       bool add_ass, char * buf, int32_t length);
extern const char * glc_model_chat_template(const llama_model * model);
extern int32_t glc_state_load_file(struct llama_context * ctx, const char * path_session,
                                   llama_token * tokens_out, int32_t n_token_capacity);
