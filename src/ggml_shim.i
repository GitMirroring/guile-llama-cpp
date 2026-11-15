//     Copyright 2024-2026 Li-Cheng (Andy) Tai
//                      atai@atai.org
/*
    This file is part of guile_llama_cpp.  (LGPL v3+ -- see src/llama.i)
*/

/* Opaque ggml declarations so SWIG can parse llama.h v1.0.0 without the
   ggml headers.  %import-ed: known to SWIG's type matcher, nothing here is
   wrapped or exported to Scheme.  Names must match the real ggml.h because
   generated code compiles against the installed headers. */

struct ggml_tensor;
struct ggml_context;
struct ggml_cgraph;
struct gguf_context;
struct ggml_backend_dev;
struct ggml_backend_buffer_type;
struct ggml_threadpool;

typedef struct ggml_backend_dev * ggml_backend_dev_t;
typedef struct ggml_backend_buffer_type * ggml_backend_buffer_type_t;
typedef struct ggml_threadpool * ggml_threadpool_t;

/* exists only so SWIG recognizes the name in
   llama_adapter_lora_init_from_file_ptr; never compiled */
typedef struct FILE FILE;

enum ggml_type {
    GGML_TYPE_F32 = 0
};

enum ggml_numa_strategy {
    GGML_NUMA_STRATEGY_DISABLED = 0
};

typedef bool (*ggml_abort_callback)(void * data);
typedef bool (*ggml_backend_sched_eval_callback)(struct ggml_context * ctx, bool ask, void * user_data);
typedef void (*ggml_log_callback)(int level, const char * msg, void * user_data);
