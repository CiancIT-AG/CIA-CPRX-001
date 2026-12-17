CLASS /cia/cprx_cl_job_setup DEFINITION PUBLIC FINAL CREATE PUBLIC
  INHERITING FROM /cia/cprx_cl_job_base.
  PROTECTED SECTION.
    METHODS get_subobject     REDEFINITION.
    METHODS run               REDEFINITION.
    METHODS define_parameters REDEFINITION.
    METHODS default_values    REDEFINITION.
    METHODS alert_on_warnings REDEFINITION.
ENDCLASS.

CLASS /cia/cprx_cl_job_setup IMPLEMENTATION.
  METHOD get_subobject.
    rv_subobject = /cia/cprx_if_constants=>log-sub_setup.
  ENDMETHOD.

  METHOD alert_on_warnings.
    " The CHECK notes of the setup are already in the result mail
    rv_result = abap_false.
  ENDMETHOD.

  METHOD define_parameters.
    rt_definition = VALUE #(
      ( selname = 'P_MODE'  kind = if_apj_dt_exec_object=>parameter datatype = 'C' length = 1
        param_text = 'I/P/E/M/A/U (guide section 6.6)' changeable_ind = abap_true mandatory_ind = abap_true )
      ( selname = 'P_MD'    kind = if_apj_dt_exec_object=>parameter datatype = 'C' length = 1
        param_text = 'Send product groups/equipment types (X)' changeable_ind = abap_true )
      ( selname = 'P_JOBS'  kind = if_apj_dt_exec_object=>parameter datatype = 'C' length = 1
        param_text = 'Schedule periodic jobs (X)' changeable_ind = abap_true )
      ( selname = 'P_FORCE' kind = if_apj_dt_exec_object=>parameter datatype = 'C' length = 1
        param_text = 'Reschedule jobs / despite errors (X)' changeable_ind = abap_true )
      ( selname = 'P_CFG'   kind = if_apj_dt_exec_object=>select_option datatype = 'C' length = 200
        param_text = 'Import (M): PARAM=VALUE lines from the export' changeable_ind = abap_true ) ).
  ENDMETHOD.

  METHOD default_values.
    rt_values = VALUE #(
      ( selname = 'P_MODE' kind = if_apj_dt_exec_object=>parameter sign = 'I' option = 'EQ' low = 'I' )
      ( selname = 'P_MD'   kind = if_apj_dt_exec_object=>parameter sign = 'I' option = 'EQ' low = 'X' )
      ( selname = 'P_JOBS' kind = if_apj_dt_exec_object=>parameter sign = 'I' option = 'EQ' low = 'X' ) ).
  ENDMETHOD.

  METHOD run.
    DATA lt_cfg TYPE /cia/cprx_cl_config=>tt_values.
    DATA(lo_installer) = NEW /cia/cprx_cl_installer( mo_log ).

    CASE to_upper( param( it_parameters = it_parameters iv_name = 'P_MODE' ) ).
      WHEN 'U'.
        lo_installer->uninstall( ).
        RETURN.
      WHEN 'P'.
        lo_installer->check( ).
        RETURN.
      WHEN 'E'.
        lo_installer->export_config( ).
        RETURN.
      WHEN 'A'.
        lo_installer->test_alert( ).
        RETURN.
      WHEN 'M'.
        LOOP AT it_parameters INTO DATA(ls_cfg) WHERE selname = 'P_CFG'.
          APPEND CONV string( ls_cfg-low ) TO lt_cfg.
        ENDLOOP.
        lo_installer->import_config( lt_cfg ).
        RETURN.
    ENDCASE.

    lo_installer->install(
      iv_masterdata = xsdbool( param( it_parameters = it_parameters iv_name = 'P_MD' )    = 'X' )
      iv_schedule   = xsdbool( param( it_parameters = it_parameters iv_name = 'P_JOBS' )  = 'X' )
      iv_force      = xsdbool( param( it_parameters = it_parameters iv_name = 'P_FORCE' ) = 'X' ) ).
  ENDMETHOD.
ENDCLASS.
