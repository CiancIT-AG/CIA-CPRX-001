CLASS ltcl_mapper DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS to_iso_appends_utc_marker FOR TESTING.
    METHODS from_iso_roundtrip        FOR TESTING.
    METHODS from_iso_empty_is_initial FOR TESTING.
    METHODS from_iso_applies_offset   FOR TESTING.
    METHODS from_iso_ignores_fraction FOR TESTING.
    METHODS display_is_readable       FOR TESTING.
    METHODS display_empty_is_initial  FOR TESTING.
    METHODS converts_durations        FOR TESTING.
    METHODS internal_unit_keeps_input FOR TESTING.
    METHODS duration_in_seconds       FOR TESTING.
ENDCLASS.

CLASS ltcl_mapper IMPLEMENTATION.
  METHOD converts_durations.
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( 90 )
                                        act = /cia/cprx_cl_mapper=>convert_duration( iv_value = '1.5' iv_from = 'H' iv_to = 'MIN' ) ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '1.5' )
                                        act = /cia/cprx_cl_mapper=>convert_duration( iv_value = '1.5' iv_from = 'H' iv_to = 'HR' ) ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '0.5' )
                                        act = /cia/cprx_cl_mapper=>convert_duration( iv_value = 30 iv_from = 'MIN' iv_to = 'HR' ) ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( 2 )
                                        act = /cia/cprx_cl_mapper=>convert_duration( iv_value = 2 iv_from = 'H' iv_to = 'EA' ) ).
  ENDMETHOD.

  METHOD duration_in_seconds.
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( 2826 )
                                        act = /cia/cprx_cl_mapper=>duration_seconds( iv_value = '0.785' iv_unit = 'HR' ) ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( 90 )
                                        act = /cia/cprx_cl_mapper=>duration_seconds( iv_value = '1.5' iv_unit = 'MIN' ) ).
    cl_abap_unit_assert=>assert_initial( /cia/cprx_cl_mapper=>duration_seconds( iv_value = 2 iv_unit = 'PC' ) ).
  ENDMETHOD.

  METHOD internal_unit_keeps_input.
    cl_abap_unit_assert=>assert_initial( /cia/cprx_cl_mapper=>internal_unit( `` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Q9#` act = /cia/cprx_cl_mapper=>internal_unit( `Q9#` ) ).
  ENDMETHOD.

  METHOD display_is_readable.
    " 12:00 UTC is on the same day in every time zone between -11 and +11 hours
    DATA(lv_text) = /cia/cprx_cl_mapper=>iso_to_display( `2026-11-24T12:00:00Z` ).
    cl_abap_unit_assert=>assert_char_cp( exp = `24.11.2026 *:00:00 *` act = lv_text ).
  ENDMETHOD.

  METHOD display_empty_is_initial.
    cl_abap_unit_assert=>assert_initial( /cia/cprx_cl_mapper=>to_display( VALUE utclong( ) ) ).
  ENDMETHOD.

  METHOD to_iso_appends_utc_marker.
    cl_abap_unit_assert=>assert_equals(
      exp = `2026-11-24T10:15:30Z`
      act = /cia/cprx_cl_mapper=>to_iso( CONV utclong( '2026-11-24T10:15:30' ) ) ).
  ENDMETHOD.

  METHOD from_iso_roundtrip.
    DATA(lv_value) = CONV utclong( '2026-11-24T10:15:30' ).
    cl_abap_unit_assert=>assert_equals(
      exp = lv_value
      act = /cia/cprx_cl_mapper=>from_iso( /cia/cprx_cl_mapper=>to_iso( lv_value ) ) ).
  ENDMETHOD.

  METHOD from_iso_empty_is_initial.
    cl_abap_unit_assert=>assert_initial( /cia/cprx_cl_mapper=>from_iso( `` ) ).
  ENDMETHOD.

  METHOD from_iso_applies_offset.
    " Praxedo delivers local time with offset -> UTC
    cl_abap_unit_assert=>assert_equals(
      exp = CONV utclong( '2026-11-24T09:15:30' )
      act = /cia/cprx_cl_mapper=>from_iso( `2026-11-24T10:15:30.000+01:00` ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = CONV utclong( '2026-11-24T15:15:30' )
      act = /cia/cprx_cl_mapper=>from_iso( `2026-11-24T10:15:30-0500` ) ).
  ENDMETHOD.

  METHOD from_iso_ignores_fraction.
    cl_abap_unit_assert=>assert_equals(
      exp = CONV utclong( '2026-11-24T10:15:30' )
      act = /cia/cprx_cl_mapper=>from_iso( `2026-11-24T10:15:30.123Z` ) ).
  ENDMETHOD.
ENDCLASS.
