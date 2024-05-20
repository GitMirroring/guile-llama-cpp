//     Copyright 2024 Li-Cheng (Andy) Tai
//                      atai@atai.org
//
//     gclip_select is free software: you can redistribute it and/or modify it
//     under the terms of the GNU Lesser  General Public License as published by the Free
//     Software Foundation, either version 3 of the License, or (at your option)
//     any later version.
//
//     gclip_select is distributed in the hope that it will be useful, but WITHOUT
//     ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
//     FITNESS FOR A PARTICULAR PURPOSE. See the GNU Lesser General Public License for
//     more details.
//
//     You should have received a copy of the GNU Lesser General Public License along with
//     gclip_select. If not, see http://www.gnu.org/licenses/.


%include typemaps.i

%typemap(in) (const char * text, size_t text_len) {
  size_t temp;
  $1 = SWIG_Guile_scm2newstr($input,&temp);
  $2 = temp;
}
%apply (const char * text, size_t text_len) { (const char * text, int32_t text_len) };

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
