CLASS ltcl_preflight DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS parses_plain_line       FOR TESTING.
    METHODS parses_export_line      FOR TESTING.
    METHODS keeps_equals_in_value   FOR TESTING.
    METHODS rejects_line_without_eq FOR TESTING.
    METHODS counts_most_frequent    FOR TESTING.
    METHODS detects_time_units      FOR TESTING.
ENDCLASS.

CLASS ltcl_preflight IMPLEMENTATION.
  METHOD parses_plain_line.
    DATA(ls_pair) = /cia/cprx_cl_preflight=>parse_config_line( `  prx_event_type = SE ` ).
    cl_abap_unit_assert=>assert_equals( exp = 'PRX_EVENT_TYPE' act = ls_pair-param ).
    cl_abap_unit_assert=>assert_equals( exp = `SE` act = ls_pair-value ).
  ENDMETHOD.

  METHOD parses_export_line.
    DATA(ls_pair) = /cia/cprx_cl_preflight=>parse_config_line( `CFG MAIN_ITEM_CATS=SVP1,SRVP` ).
    cl_abap_unit_assert=>assert_equals( exp = 'MAIN_ITEM_CATS' act = ls_pair-param ).
    cl_abap_unit_assert=>assert_equals( exp = `SVP1,SRVP` act = ls_pair-value ).
  ENDMETHOD.

  METHOD keeps_equals_in_value.
    DATA(ls_pair) = /cia/cprx_cl_preflight=>parse_config_line( `TECHNICIAN_MAP=jdoe=9980000001,mmax=9980000002` ).
    cl_abap_unit_assert=>assert_equals( exp = 'TECHNICIAN_MAP' act = ls_pair-param ).
    cl_abap_unit_assert=>assert_equals( exp = `jdoe=9980000001,mmax=9980000002` act = ls_pair-value ).
  ENDMETHOD.

  METHOD rejects_line_without_eq.
    cl_abap_unit_assert=>assert_initial( /cia/cprx_cl_preflight=>parse_config_line( `Konfigurationsexport` )-param ).
    cl_abap_unit_assert=>assert_initial( /cia/cprx_cl_preflight=>parse_config_line( `=WERT` )-param ).
  ENDMETHOD.

  METHOD counts_most_frequent.
    DATA lt_counts TYPE /cia/cprx_cl_preflight=>tt_count.
    /cia/cprx_cl_preflight=>add_count( EXPORTING iv_value = 'SVO2' CHANGING ct_counts = lt_counts ).
    /cia/cprx_cl_preflight=>add_count( EXPORTING iv_value = 'SVO1' CHANGING ct_counts = lt_counts ).
    /cia/cprx_cl_preflight=>add_count( EXPORTING iv_value = 'SVO1' CHANGING ct_counts = lt_counts ).
    /cia/cprx_cl_preflight=>add_count( EXPORTING iv_value = ''     CHANGING ct_counts = lt_counts ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( lt_counts ) ).
    cl_abap_unit_assert=>assert_equals( exp = `SVO1 (2), SVO2 (1)`
                                        act = /cia/cprx_cl_preflight=>counts_text( lt_counts ) ).
  ENDMETHOD.

  METHOD detects_time_units.
    cl_abap_unit_assert=>assert_true( /cia/cprx_cl_preflight=>is_time_unit( 'HR' ) ).
    cl_abap_unit_assert=>assert_true( /cia/cprx_cl_preflight=>is_time_unit( 'min' ) ).
    cl_abap_unit_assert=>assert_false( /cia/cprx_cl_preflight=>is_time_unit( 'PC' ) ).
  ENDMETHOD.
ENDCLASS.
