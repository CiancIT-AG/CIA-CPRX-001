CLASS ltcl_alert_counts DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS errors_and_warnings FOR TESTING.
    METHODS only_warnings       FOR TESTING.
    METHODS readable_sources    FOR TESTING.
ENDCLASS.

CLASS ltcl_alert_counts IMPLEMENTATION.
  METHOD errors_and_warnings.
    cl_abap_unit_assert=>assert_equals( exp = `3 error(s), 2 warning(s)`
                                        act = /cia/cprx_cl_alert=>counts_text( iv_errors = 3 iv_warnings = 2 ) ).
  ENDMETHOD.

  METHOD readable_sources.
    cl_abap_unit_assert=>assert_equals( exp = `Job POST` act = /cia/cprx_cl_alert=>source_text( 'JOB_POST' ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Job OUTBOUND` act = /cia/cprx_cl_alert=>source_text( 'JOB_OUTBOUND_WARN' ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Queue (background processing)` act = /cia/cprx_cl_alert=>source_text( 'QUEUE_WARN' ) ).
  ENDMETHOD.

  METHOD only_warnings.
    cl_abap_unit_assert=>assert_equals( exp = `1 warning(s)`
                                        act = /cia/cprx_cl_alert=>counts_text( iv_errors = 0 iv_warnings = 1 ) ).
  ENDMETHOD.
ENDCLASS.
