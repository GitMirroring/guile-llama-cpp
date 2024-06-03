
BUILT_SOURCES =  llama_wrap.cxx

EXTRA_DIST = llama.i guile_typemap.i notes.txt llama_c_header.h

llama_wrap.cxx: $(abs_srcdir)/llama.i $(abs_srcdir)/guile_typemap.i $(abs_srcdir)/llama_c_header.h
	$(SWIG) -c++ -guile -Linkage module -I${C_INCLUDE_PATH} $(abs_srcdir)/llama.i 

# reference: https://stackoverflow.com/a/5674708
# telling this is meant as a plugin (shared library plugin)		
lib_LTLIBRARIES = libguile_llama_cpp.la

libguile_llama_cpp_la_SOURCES = $(BUILT_SOURCES)
libguile_llama_cpp_la_CPPFLAGS =  $(GUILE_CFLAGS) $(LLAMA_CFLAGS) -fPIC 
libguile_llama_cpp_la_LIBADD = $(GUILE_LIBS) $(LLAMA_LIBS) -lm  -lstdc++ 
libguile_llama_cpp_la_LDFLAGS = -module -avoid-version -shared
