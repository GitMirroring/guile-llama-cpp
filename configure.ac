dnl -*- Autoconf -*-

define(GUILE_LLAMAPCPP_CONFIGURE_COPYRIGHT,[[

Copyright 2024 Li-Cheng (Andy) Tai
atai@atai.org

This file is part of gde_appmenu

guile_llama_cpp is free software; you can redistribute it and/or modify
it under the terms of the GNU LESSER General Public License as
published by the Free Software Foundation; either version 3 of the
License, or (at your option) any later version.

guile_llama_cpp is distributed in the hope that it will be useful, but
WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
General Public License for more details.

You should have received a copy of the GNU General Public
License along with guile_llama_cpp.  If not, see
<https://www.gnu.org/licenses/lgpl.html>.

]])


AC_INIT(guile_llama_cpp, 0.1)
AC_SUBST(VERSION, "\"0.1\"")
AC_SUBST(AUTHOR, "\"Andy Tai\"")
AC_SUBST(COPYRIGHT, "'(2024)")
AC_SUBST(LICENSE, lgpl3+)
AC_COPYRIGHT(GUILE_LLAMAPCPP_CONFIGURE_COPYRIGHT)
AC_CONFIG_SRCDIR(src/guile_llama_cpp.cpp)
AC_CONFIG_AUX_DIR([build-aux])
AM_INIT_AUTOMAKE([1.12 gnu silent-rules subdir-objects  color-tests parallel-tests -Woverride -Wno-portability])
AM_SILENT_RULES([yes])

AC_CONFIG_FILES([Makefile])
AC_CONFIG_FILES([pre-inst-env], [chmod +x pre-inst-env])

dnl Search for 'guile' and 'guild'.  This macro defines
dnl 'GUILE_EFFECTIVE_VERSION'.
GUILE_PKG([3.0])
GUILE_PROGS
GUILE_SITE_DIR
if test "x$GUILD" = "x"; then
   AC_MSG_ERROR(['guild' binary not found; please check your guile-3.x installation.])
fi

dnl Hall auto-generated guile-module dependencies


dnl Installation directories for .scm and .go files.
guilemoduledir="${datarootdir}/guile/site/$GUILE_EFFECTIVE_VERSION"
guileobjectdir="${libdir}/guile/$GUILE_EFFECTIVE_VERSION/site-ccache"
AC_SUBST([guilemoduledir])
AC_SUBST([guileobjectdir])

AC_OUTPUT
