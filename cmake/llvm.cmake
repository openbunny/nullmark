# SPDX-License-Identifier: MIT
# NULLMARK_LLVM_BIN overrides the Homebrew LLVM prefix. CI leaves it unset.
if(DEFINED ENV{NULLMARK_LLVM_BIN} AND NOT "$ENV{NULLMARK_LLVM_BIN}" STREQUAL "")
  set(_nullmark_llvm "$ENV{NULLMARK_LLVM_BIN}")
else()
  set(_nullmark_llvm "/opt/homebrew/opt/llvm/bin")
endif()

set(CMAKE_C_COMPILER "${_nullmark_llvm}/clang" CACHE FILEPATH "C compiler" FORCE)

if(NOT CMAKE_OSX_SYSROOT)
  execute_process(
    COMMAND /usr/bin/xcrun --sdk macosx --show-sdk-path
    OUTPUT_VARIABLE _nullmark_sdk
    OUTPUT_STRIP_TRAILING_WHITESPACE
    COMMAND_ERROR_IS_FATAL ANY)
  set(CMAKE_OSX_SYSROOT "${_nullmark_sdk}" CACHE PATH "macOS SDK" FORCE)
endif()

if(NULLMARK_ANALYZERS)
  if(DEFINED ENV{NULLMARK_CPPCHECK} AND NOT "$ENV{NULLMARK_CPPCHECK}" STREQUAL "")
    set(_nullmark_cppcheck "$ENV{NULLMARK_CPPCHECK}")
  else()
    set(_nullmark_cppcheck "cppcheck")
  endif()
  get_filename_component(_nullmark_root "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
  set(CMAKE_C_CLANG_TIDY "${_nullmark_llvm}/clang-tidy;--quiet" CACHE STRING "clang-tidy" FORCE)
  set(CMAKE_C_CPPCHECK
    "${_nullmark_cppcheck};--std=c11;--language=c;--enable=warning,performance,portability,style;--inline-suppr;--suppressions-list=${_nullmark_root}/CTask4PDF/cppcheck-suppressions.txt;--error-exitcode=2;--quiet"
    CACHE STRING "cppcheck" FORCE)
endif()
