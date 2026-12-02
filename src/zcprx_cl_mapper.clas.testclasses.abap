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
ENDCLASS.

CLASS ltcl_mapper IMPLEMENTATION.
  METHOD converts_durations.
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( 90 )
                                        act = zcprx_cl_mapper=>convert_duration( iv_value = '1.5' iv_from = 'H' iv_to = 'MIN' ) ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '1.5' )
                                        act = zcprx_cl_mapper=>convert_duration( iv_value = '1.5' iv_from = 'H' iv_to = 'HR' ) ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '0.5' )
                                        act = zcprx_cl_mapper=>convert_duration( iv_value = 30 iv_from = 'MIN' iv_to = 'HR' ) ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( 2 )
                                        act = zcprx_cl_mapper=>convert_duration( iv_value = 2 iv_from = 'H' iv_to = 'EA' ) ).
  ENDMETHOD.

  METHOD display_is_readable.
    " 12:00 UTC liegt in jeder Zeitzone zwischen -11 und +11 Stunden am selben Tag
    DATA(lv_text) = zcprx_cl_mapper=>iso_to_display( `2026-11-24T12:00:00Z` ).
    cl_abap_unit_assert=>assert_char_cp( exp = `24.11.2026 *:00:00 *` act = lv_text ).
  ENDMETHOD.

  METHOD display_empty_is_initial.
    cl_abap_unit_assert=>assert_initial( zcprx_cl_mapper=>to_display( VALUE utclong( ) ) ).
  ENDMETHOD.

  METHOD to_iso_appends_utc_marker.
    cl_abap_unit_assert=>assert_equals(
      exp = `2026-11-24T10:15:30Z`
      act = zcprx_cl_mapper=>to_iso( CONV utclong( '2026-11-24T10:15:30' ) ) ).
  ENDMETHOD.

  METHOD from_iso_roundtrip.
    DATA(lv_value) = CONV utclong( '2026-11-24T10:15:30' ).
    cl_abap_unit_assert=>assert_equals(
      exp = lv_value
      act = zcprx_cl_mapper=>from_iso( zcprx_cl_mapper=>to_iso( lv_value ) ) ).
  ENDMETHOD.

  METHOD from_iso_empty_is_initial.
    cl_abap_unit_assert=>assert_initial( zcprx_cl_mapper=>from_iso( `` ) ).
  ENDMETHOD.

  METHOD from_iso_applies_offset.
    " Praxedo liefert Ortszeit mit Offset -> UTC
    cl_abap_unit_assert=>assert_equals(
      exp = CONV utclong( '2026-11-24T09:15:30' )
      act = zcprx_cl_mapper=>from_iso( `2026-11-24T10:15:30.000+01:00` ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = CONV utclong( '2026-11-24T15:15:30' )
      act = zcprx_cl_mapper=>from_iso( `2026-11-24T10:15:30-0500` ) ).
  ENDMETHOD.

  METHOD from_iso_ignores_fraction.
    cl_abap_unit_assert=>assert_equals(
      exp = CONV utclong( '2026-11-24T10:15:30' )
      act = zcprx_cl_mapper=>from_iso( `2026-11-24T10:15:30.123Z` ) ).
  ENDMETHOD.
ENDCLASS.

