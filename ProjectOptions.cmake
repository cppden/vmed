include(cmake/LibFuzzer.cmake)
include(CMakeDependentOption)
include(CheckCXXCompilerFlag)


include(CheckCXXSourceCompiles)


macro(vmed_supports_sanitizers)
  # Emscripten doesn't support sanitizers
  if(EMSCRIPTEN)
    set(SUPPORTS_UBSAN OFF)
    set(SUPPORTS_ASAN OFF)
  elseif((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND NOT WIN32)

    message(STATUS "Sanity checking UndefinedBehaviorSanitizer, it should be supported on this platform")
    set(TEST_PROGRAM "int main() { return 0; }")

    # Check if UndefinedBehaviorSanitizer works at link time
    set(CMAKE_REQUIRED_FLAGS "-fsanitize=undefined")
    set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=undefined")
    check_cxx_source_compiles("${TEST_PROGRAM}" HAS_UBSAN_LINK_SUPPORT)

    if(HAS_UBSAN_LINK_SUPPORT)
      message(STATUS "UndefinedBehaviorSanitizer is supported at both compile and link time.")
      set(SUPPORTS_UBSAN ON)
    else()
      message(WARNING "UndefinedBehaviorSanitizer is NOT supported at link time.")
      set(SUPPORTS_UBSAN OFF)
    endif()
  else()
    set(SUPPORTS_UBSAN OFF)
  endif()

  if((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND WIN32)
    set(SUPPORTS_ASAN OFF)
  else()
    if (NOT WIN32)
      message(STATUS "Sanity checking AddressSanitizer, it should be supported on this platform")
      set(TEST_PROGRAM "int main() { return 0; }")

      # Check if AddressSanitizer works at link time
      set(CMAKE_REQUIRED_FLAGS "-fsanitize=address")
      set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=address")
      check_cxx_source_compiles("${TEST_PROGRAM}" HAS_ASAN_LINK_SUPPORT)

      if(HAS_ASAN_LINK_SUPPORT)
        message(STATUS "AddressSanitizer is supported at both compile and link time.")
        set(SUPPORTS_ASAN ON)
      else()
        message(WARNING "AddressSanitizer is NOT supported at link time.")
        set(SUPPORTS_ASAN OFF)
      endif()
    else()
      set(SUPPORTS_ASAN ON)
    endif()
  endif()
endmacro()

macro(vmed_setup_options)
  option(vmed_ENABLE_HARDENING "Enable hardening" ON)
  option(vmed_ENABLE_COVERAGE "Enable coverage reporting" OFF)
  cmake_dependent_option(
    vmed_ENABLE_GLOBAL_HARDENING
    "Attempt to push hardening options to built dependencies"
    ON
    vmed_ENABLE_HARDENING
    OFF)

  vmed_supports_sanitizers()

  if(NOT PROJECT_IS_TOP_LEVEL OR vmed_PACKAGING_MAINTAINER_MODE)
    option(vmed_ENABLE_IPO "Enable IPO/LTO" OFF)
    option(vmed_WARNINGS_AS_ERRORS "Treat Warnings As Errors" OFF)
    option(vmed_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" OFF)
    option(vmed_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(vmed_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" OFF)
    option(vmed_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(vmed_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(vmed_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(vmed_ENABLE_CLANG_TIDY "Enable clang-tidy" OFF)
    option(vmed_ENABLE_CPPCHECK "Enable cpp-check analysis" OFF)
    option(vmed_ENABLE_PCH "Enable precompiled headers" OFF)
    option(vmed_ENABLE_CACHE "Enable ccache" OFF)
  else()
    option(vmed_ENABLE_IPO "Enable IPO/LTO" ON)
    option(vmed_WARNINGS_AS_ERRORS "Treat Warnings As Errors" ON)
    option(vmed_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" ${SUPPORTS_ASAN})
    option(vmed_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(vmed_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" ${SUPPORTS_UBSAN})
    option(vmed_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(vmed_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(vmed_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(vmed_ENABLE_CLANG_TIDY "Enable clang-tidy" ON)
    option(vmed_ENABLE_CPPCHECK "Enable cpp-check analysis" ON)
    option(vmed_ENABLE_PCH "Enable precompiled headers" OFF)
    option(vmed_ENABLE_CACHE "Enable ccache" ON)
  endif()

  if(NOT PROJECT_IS_TOP_LEVEL)
    mark_as_advanced(
      vmed_ENABLE_IPO
      vmed_WARNINGS_AS_ERRORS
      vmed_ENABLE_SANITIZER_ADDRESS
      vmed_ENABLE_SANITIZER_LEAK
      vmed_ENABLE_SANITIZER_UNDEFINED
      vmed_ENABLE_SANITIZER_THREAD
      vmed_ENABLE_SANITIZER_MEMORY
      vmed_ENABLE_UNITY_BUILD
      vmed_ENABLE_CLANG_TIDY
      vmed_ENABLE_CPPCHECK
      vmed_ENABLE_COVERAGE
      vmed_ENABLE_PCH
      vmed_ENABLE_CACHE)
  endif()

  vmed_check_libfuzzer_support(LIBFUZZER_SUPPORTED)
  if(LIBFUZZER_SUPPORTED AND (vmed_ENABLE_SANITIZER_ADDRESS OR vmed_ENABLE_SANITIZER_THREAD OR vmed_ENABLE_SANITIZER_UNDEFINED))
    set(DEFAULT_FUZZER ON)
  else()
    set(DEFAULT_FUZZER OFF)
  endif()

  option(vmed_BUILD_FUZZ_TESTS "Enable fuzz testing executable" ${DEFAULT_FUZZER})

endmacro()

macro(vmed_global_options)
  if(vmed_ENABLE_IPO)
    include(cmake/InterproceduralOptimization.cmake)
    vmed_enable_ipo()
  endif()

  vmed_supports_sanitizers()

  if(vmed_ENABLE_HARDENING AND vmed_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN 
       OR vmed_ENABLE_SANITIZER_UNDEFINED
       OR vmed_ENABLE_SANITIZER_ADDRESS
       OR vmed_ENABLE_SANITIZER_THREAD
       OR vmed_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    message("${vmed_ENABLE_HARDENING} ${ENABLE_UBSAN_MINIMAL_RUNTIME} ${vmed_ENABLE_SANITIZER_UNDEFINED}")
    vmed_enable_hardening(vmed_options ON ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()
endmacro()

macro(vmed_local_options)
  if(PROJECT_IS_TOP_LEVEL)
    include(cmake/StandardProjectSettings.cmake)
  endif()

  add_library(vmed_warnings INTERFACE)
  add_library(vmed_options INTERFACE)

  include(cmake/CompilerWarnings.cmake)
  vmed_set_project_warnings(
    vmed_warnings
    ${vmed_WARNINGS_AS_ERRORS}
    ""
    ""
    ""
    "")

  include(cmake/Linker.cmake)
  # Must configure each target with linker options, we're avoiding setting it globally for now

  if(NOT EMSCRIPTEN)
    include(cmake/Sanitizers.cmake)
    vmed_enable_sanitizers(
      vmed_options
      ${vmed_ENABLE_SANITIZER_ADDRESS}
      ${vmed_ENABLE_SANITIZER_LEAK}
      ${vmed_ENABLE_SANITIZER_UNDEFINED}
      ${vmed_ENABLE_SANITIZER_THREAD}
      ${vmed_ENABLE_SANITIZER_MEMORY})
  endif()

  set_target_properties(vmed_options PROPERTIES UNITY_BUILD ${vmed_ENABLE_UNITY_BUILD})

  if(vmed_ENABLE_PCH)
    target_precompile_headers(
      vmed_options
      INTERFACE
      <vector>
      <string>
      <utility>)
  endif()

  if(vmed_ENABLE_CACHE)
    include(cmake/Cache.cmake)
    vmed_enable_cache()
  endif()

  include(cmake/StaticAnalyzers.cmake)
  if(vmed_ENABLE_CLANG_TIDY)
    vmed_enable_clang_tidy(vmed_options ${vmed_WARNINGS_AS_ERRORS})
  endif()

  if(vmed_ENABLE_CPPCHECK)
    vmed_enable_cppcheck(${vmed_WARNINGS_AS_ERRORS} "" # override cppcheck options
    )
  endif()

  if(vmed_ENABLE_COVERAGE)
    include(cmake/Tests.cmake)
    vmed_enable_coverage(vmed_options)
  endif()

  if(vmed_WARNINGS_AS_ERRORS)
    check_cxx_compiler_flag("-Wl,--fatal-warnings" LINKER_FATAL_WARNINGS)
    if(LINKER_FATAL_WARNINGS)
      # This is not working consistently, so disabling for now
      # target_link_options(vmed_options INTERFACE -Wl,--fatal-warnings)
    endif()
  endif()

  if(vmed_ENABLE_HARDENING AND NOT vmed_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN 
       OR vmed_ENABLE_SANITIZER_UNDEFINED
       OR vmed_ENABLE_SANITIZER_ADDRESS
       OR vmed_ENABLE_SANITIZER_THREAD
       OR vmed_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    vmed_enable_hardening(vmed_options OFF ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()

endmacro()
