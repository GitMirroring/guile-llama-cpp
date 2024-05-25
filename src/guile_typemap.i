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

// in arguments

%typemap(in) int64_t {
    $1 = scm_to_int64($input);
}

%typemap(in) uint64_t {
    $1 = scm_to_uint64($input);
}

%typemap(in) int32_t {
    $1 = scm_to_int32($input);
}

%typemap(in) uint32_t {
    $1 = scm_to_uint32($input);
}

%typemap(in) int16_t {
    $1 = scm_to_int16($input);
}

%typemap(in) uint16_t {
    $1 = scm_to_uint16($input);
}

%typemap(in) char {
    $1 = scm_to_int8($input);
}

%typemap(in) unsigned char {
    $1 = scm_to_uint8($input);
}

%typemap(in) int {
    $1 = scm_to_int($input);
}

%typemap(in) uint {
    $1 = scm_to_uint($input);
}

%typemap(in) size_t {
    $1 = scm_to_size_t($input);
}

%typemap(in) bool {
    $1 = scm_to_bool($input);
}

%typemap(in) float {
    $1 = scm_to_float($input);
}

%typemap(in) double {
    $1 = scm_to_double($input);
}

// out arguments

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

%typemap(out) int16_t {
    $result = scm_from_int16($1);
}

%typemap(out) uint16_t {
    $result = scm_from_uint16($1);
}

%typemap(out) char {
    $result = scm_from_int8($1);
}

%typemap(out) unsigned char {
    $result = scm_from_uint8($1);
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
