
BUILT_SOURCES =  llama_wrap.cxx

EXTRA_DIST = llama.i guile_typemap.i notes.txt

llama_wrap.cxx: llama.i guile_typemap.i llama_c_header.h
	swig -c++ -guile -Linkage module -I${C_INCLUDE_PATH}  llama.i
		
lib_LTLIBRARIES = libguile_llama_cpp.la

libguile_llama_cpp_la_SOURCES = $(BUILT_SOURCES)
libguile_llama_cpp_la_CPPFLAGS =  $(GUILE_CFLAGS) -fPIC 
libguile_llama_cpp_la_LIBADD = $(GUILE_LIBS) -lllama -lm  -lstdc++ 
libguile_llama_cpp_la_LDFLAGS = 

CLEANFILES = llama_wrap.cxx
