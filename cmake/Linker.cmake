macro(vmed_configure_linker project_name)
  set(vmed_USER_LINKER_OPTION
    "DEFAULT"
      CACHE STRING "Linker to be used")
    set(vmed_USER_LINKER_OPTION_VALUES "DEFAULT" "SYSTEM" "LLD" "GOLD" "BFD" "MOLD" "SOLD" "APPLE_CLASSIC" "MSVC")
  set_property(CACHE vmed_USER_LINKER_OPTION PROPERTY STRINGS ${vmed_USER_LINKER_OPTION_VALUES})
  list(
    FIND
    vmed_USER_LINKER_OPTION_VALUES
    ${vmed_USER_LINKER_OPTION}
    vmed_USER_LINKER_OPTION_INDEX)

  if(${vmed_USER_LINKER_OPTION_INDEX} EQUAL -1)
    message(
      STATUS
        "Using custom linker: '${vmed_USER_LINKER_OPTION}', explicitly supported entries are ${vmed_USER_LINKER_OPTION_VALUES}")
  endif()

  set_target_properties(${project_name} PROPERTIES LINKER_TYPE "${vmed_USER_LINKER_OPTION}")
endmacro()
