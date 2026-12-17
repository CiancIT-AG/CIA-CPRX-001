CLASS /cia/cprx_cl_job_base DEFINITION PUBLIC ABSTRACT CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_apj_dt_exec_object.
    INTERFACES if_apj_rt_exec_object.

  PROTECTED SECTION.
    DATA mo_log TYPE REF TO /cia/cprx_cl_log.

    METHODS get_subobject ABSTRACT
      RETURNING VALUE(rv_subobject) TYPE string.

    METHODS run ABSTRACT
      IMPORTING it_parameters TYPE if_apj_rt_exec_object=>tt_templ_val
      RAISING   /cia/cprx_cx_error.

    METHODS define_parameters
      RETURNING VALUE(rt_definition) TYPE if_apj_dt_exec_object=>tt_templ_def.

    METHODS default_values
      RETURNING VALUE(rt_values) TYPE if_apj_dt_exec_object=>tt_templ_val.

    METHODS param
      IMPORTING it_parameters   TYPE if_apj_rt_exec_object=>tt_templ_val
                iv_name         TYPE csequence
      RETURNING VALUE(rv_value) TYPE string.

    "! Warning mail for pure warnings (default: ALERT_WARNINGS); setup reports itself
    METHODS alert_on_warnings
      RETURNING VALUE(rv_result) TYPE abap_bool.
ENDCLASS.

CLASS /cia/cprx_cl_job_base IMPLEMENTATION.

  METHOD if_apj_dt_exec_object~get_parameters.
    et_parameter_def = define_parameters( ).
    et_parameter_val = default_values( ).
  ENDMETHOD.

  METHOD if_apj_rt_exec_object~execute.
    mo_log = /cia/cprx_cl_log=>create( iv_subobject = get_subobject( ) ).
    TRY.
        run( it_parameters ).
      CATCH /cia/cprx_cx_error INTO DATA(lx_error).
        mo_log->exception( lx_error ).
      CATCH cx_root INTO DATA(lx_root).
        mo_log->exception( lx_root ).
    ENDTRY.

    " Log visible at the job run in F1240
    mo_log->save( iv_assign_to_job = abap_true ).

    " Errors -> alert mail (bundled, throttled, warnings of the run included)
    " + job status "Failed". Warnings only -> separate warning mail (ALERT_WARNINGS)
    IF mo_log->has_errors( ).
      NEW /cia/cprx_cl_alert( )->send(
        iv_key      = |JOB_{ get_subobject( ) }|
        iv_subject  = |Errors in job { get_subobject( ) }|
        it_errors   = mo_log->get_errors( )
        it_warnings = mo_log->get_warnings( ) ).
      RAISE EXCEPTION NEW cx_apj_rt_content( ).
    ELSEIF mo_log->has_warnings( ) AND alert_on_warnings( ) = abap_true.
      NEW /cia/cprx_cl_alert( )->send(
        iv_key      = |JOB_{ get_subobject( ) }_WARN|
        iv_subject  = |Warnings in job { get_subobject( ) }|
        it_warnings = mo_log->get_warnings( ) ).
    ENDIF.
  ENDMETHOD.

  METHOD alert_on_warnings.
    rv_result = /cia/cprx_cl_alert=>warnings_active( ).
  ENDMETHOD.

  METHOD define_parameters.
    " Default: no parameters
  ENDMETHOD.

  METHOD default_values.
  ENDMETHOD.

  METHOD param.
    READ TABLE it_parameters INTO DATA(ls_parameter) WITH KEY selname = iv_name.
    IF sy-subrc = 0.
      rv_value = condense( CONV string( ls_parameter-low ) ).
    ENDIF.
  ENDMETHOD.

ENDCLASS.
