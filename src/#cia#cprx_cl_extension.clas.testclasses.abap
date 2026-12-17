"! Test double: sets only one custom field at the location (other methods DEFAULT IGNORE)
CLASS ltd_location DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES /cia/cprx_if_extension.
ENDCLASS.

CLASS ltd_location IMPLEMENTATION.
  METHOD /cia/cprx_if_extension~map_location.
    APPEND VALUE #( key = `SOLD_TO` value = is_context-sold_to_party ) TO cs_location-custom_fields.
  ENDMETHOD.
ENDCLASS.

"! Test double: reports an error
CLASS ltd_failing DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES /cia/cprx_if_extension.
ENDCLASS.

CLASS ltd_failing IMPLEMENTATION.
  METHOD /cia/cprx_if_extension~map_location.
    /cia/cprx_cx_error=>raise( iv_text = 'Customer view not readable' iv_permanent = abap_true ).
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_extension DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS teardown.
    METHODS calls_registered_class    FOR TESTING RAISING cx_static_check.
    METHODS ignores_unimplemented     FOR TESTING RAISING cx_static_check.
    METHODS names_class_on_error      FOR TESTING.
    METHODS check_rejects_missing     FOR TESTING.
    METHODS check_rejects_foreign     FOR TESTING.
ENDCLASS.

CLASS ltcl_extension IMPLEMENTATION.
  METHOD teardown.
    /cia/cprx_cl_extension=>refresh( ).
  ENDMETHOD.

  METHOD calls_registered_class.
    DATA ls_location TYPE /cia/cprx_if_extension=>ty_location.
    /cia/cprx_cl_extension=>set_test_instances(
      iv_area      = /cia/cprx_if_extension=>area-location
      it_instances = VALUE #( ( class_name = `LTD_LOCATION` ref = NEW ltd_location( ) ) ) ).
    /cia/cprx_cl_extension=>location( EXPORTING is_context  = VALUE #( sold_to_party = '0022100001' )
                                      CHANGING  cs_location = ls_location ).
    cl_abap_unit_assert=>assert_equals( exp = `0022100001` act = ls_location-custom_fields[ key = `SOLD_TO` ]-value ).
  ENDMETHOD.

  METHOD ignores_unimplemented.
    " map_customer is not implemented in ltd_location (DEFAULT IGNORE)
    DATA ls_customer TYPE /cia/cprx_if_extension=>ty_customer.
    /cia/cprx_cl_extension=>set_test_instances(
      iv_area      = /cia/cprx_if_extension=>area-customer
      it_instances = VALUE #( ( class_name = `LTD_LOCATION` ref = NEW ltd_location( ) ) ) ).
    /cia/cprx_cl_extension=>customer( EXPORTING is_context  = VALUE #( )
                                      CHANGING  cs_customer = ls_customer ).
    cl_abap_unit_assert=>assert_initial( ls_customer ).
  ENDMETHOD.

  METHOD names_class_on_error.
    DATA ls_location TYPE /cia/cprx_if_extension=>ty_location.
    /cia/cprx_cl_extension=>set_test_instances(
      iv_area      = /cia/cprx_if_extension=>area-location
      it_instances = VALUE #( ( class_name = `LTD_FAILING` ref = NEW ltd_failing( ) ) ) ).
    TRY.
        /cia/cprx_cl_extension=>location( EXPORTING is_context  = VALUE #( )
                                          CHANGING  cs_location = ls_location ).
        cl_abap_unit_assert=>fail( 'Extension error expected' ).
      CATCH /cia/cprx_cx_error INTO DATA(lx_error).
        cl_abap_unit_assert=>assert_char_cp( act = lx_error->get_text( )
                                             exp = '*LTD_FAILING*LOCATION*Customer view not readable*' ).
        cl_abap_unit_assert=>assert_true( lx_error->mv_permanent ).
    ENDTRY.
  ENDMETHOD.

  METHOD check_rejects_missing.
    DATA(ls_check) = /cia/cprx_cl_extension=>check_class( 'ZCL_GIBT_ES_NICHT_4711' ).
    cl_abap_unit_assert=>assert_false( ls_check-ok ).
    cl_abap_unit_assert=>assert_char_cp( act = ls_check-message exp = '*ZCL_GIBT_ES_NICHT_4711*' ).
  ENDMETHOD.

  METHOD check_rejects_foreign.
    " existing class without the interface
    DATA(ls_check) = /cia/cprx_cl_extension=>check_class( '/cia/cprx_cl_mapper' ).
    cl_abap_unit_assert=>assert_false( ls_check-ok ).
    cl_abap_unit_assert=>assert_char_cp( act = ls_check-message exp = '*does not implement*' ).
  ENDMETHOD.
ENDCLASS.
