CLASS ltcl_config DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS defaults_are_unique         FOR TESTING.
    METHODS defaults_cover_all_params   FOR TESTING.
    METHODS defaults_have_descriptions FOR TESTING.
    METHODS categories_are_set FOR TESTING.
ENDCLASS.

CLASS ltcl_config IMPLEMENTATION.
  METHOD defaults_are_unique.
    DATA(lt_defaults) = /cia/cprx_cl_config=>get_defaults( ).
    DATA(lv_lines)    = lines( lt_defaults ).
    SORT lt_defaults BY param.
    DELETE ADJACENT DUPLICATES FROM lt_defaults COMPARING param.
    cl_abap_unit_assert=>assert_equals( exp = lv_lines act = lines( lt_defaults )
                                        msg = 'Duplicate parameter in GET_DEFAULTS' ).
  ENDMETHOD.

  METHOD defaults_have_descriptions.
    LOOP AT /cia/cprx_cl_config=>get_defaults( ) INTO DATA(ls_default).
      cl_abap_unit_assert=>assert_not_initial( act = ls_default-description
                                               msg = |Description missing: { ls_default-param }| ).
      cl_abap_unit_assert=>assert_true( act = xsdbool( strlen( ls_default-description ) <= 200 )
                                        msg = |Description too long: { ls_default-param }| ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_not_initial( /cia/cprx_cl_config=>describe( 'JOB_OUTBOUND' ) ).
  ENDMETHOD.

  METHOD categories_are_set.
    cl_abap_unit_assert=>assert_equals( exp = `TECHNICAL`   act = /cia/cprx_cl_config=>category( 'PRX_SOAP_PATH' ) ).
    cl_abap_unit_assert=>assert_equals( exp = `TECHNICAL`   act = /cia/cprx_cl_config=>category( 'JOB_OUTBOUND' ) ).
    cl_abap_unit_assert=>assert_equals( exp = `TECHNICAL`   act = /cia/cprx_cl_config=>category( 'LAST_FETCH_TS' ) ).
    cl_abap_unit_assert=>assert_equals( exp = `CUSTOMIZING` act = /cia/cprx_cl_config=>category( 'PRX_EVENT_TYPE' ) ).
    cl_abap_unit_assert=>assert_equals( exp = `CUSTOMIZING` act = /cia/cprx_cl_config=>category( 'SO_ONLY_RELEASED' ) ).
    cl_abap_unit_assert=>assert_equals( exp = `CUSTOMIZING` act = /cia/cprx_cl_config=>category( 'AUTO_ADD_PARTS' ) ).
    cl_abap_unit_assert=>assert_equals( exp = `CUSTOMIZING` act = /cia/cprx_cl_config=>category( 'PART_ITEM_CAT' ) ).
    cl_abap_unit_assert=>assert_equals( exp = `CUSTOMIZING` act = /cia/cprx_cl_config=>category( 'CHECK_PLANT' ) ).
    cl_abap_unit_assert=>assert_equals( exp = `CUSTOMIZING` act = /cia/cprx_cl_config=>category( 'MY_OWN_PARAM' ) ).
  ENDMETHOD.

  METHOD defaults_cover_all_params.
    " Every parameter except runtime values/prefixes needs a default,
    " otherwise GET returns an empty value after the installation.
    DATA(lt_defaults) = /cia/cprx_cl_config=>get_defaults( ).
    DATA(lo_struct)   = CAST cl_abap_structdescr(
                          cl_abap_typedescr=>describe_by_data( /cia/cprx_cl_config=>c_param ) ).
    DATA(lt_runtime)  = VALUE /cia/cprx_cl_config=>tt_values(
                          ( CONV #( /cia/cprx_cl_config=>c_param-last_fetch_ts ) )
                          ( CONV #( /cia/cprx_cl_config=>c_param-last_delta_ts ) )
                          ( CONV #( /cia/cprx_cl_config=>c_param-job_prefix ) )
                          ( CONV #( /cia/cprx_cl_config=>c_param-alert_ts_prefix ) ) ).

    LOOP AT lo_struct->components INTO DATA(ls_component).
      ASSIGN COMPONENT ls_component-name OF STRUCTURE /cia/cprx_cl_config=>c_param TO FIELD-SYMBOL(<lv_param>).
      CHECK sy-subrc = 0.
      CHECK NOT line_exists( lt_runtime[ table_line = CONV string( <lv_param> ) ] ).
      cl_abap_unit_assert=>assert_true(
        act = xsdbool( line_exists( lt_defaults[ param = <lv_param> ] ) )
        msg = |No default value for { <lv_param> }| ).
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.
