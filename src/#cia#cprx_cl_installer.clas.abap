CLASS /cia/cprx_cl_installer DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    " Periodicity according to CL_APJ_RT_API=>TY_SCHEDULING_INFO (verify values)
    CONSTANTS:
      BEGIN OF c_granularity,
        minutes TYPE c LENGTH 2 VALUE 'MI',
        hours   TYPE c LENGTH 2 VALUE 'H',
        days    TYPE c LENGTH 2 VALUE 'D',
      END OF c_granularity.

    TYPES:
      BEGIN OF ty_job,
        name        TYPE c LENGTH 10,
        template    TYPE c LENGTH 30,
        text        TYPE c LENGTH 120,
        granularity TYPE c LENGTH 2,
        value       TYPE i,
        start_time  TYPE t,            " initial = start immediately
        parameters  TYPE cl_apj_rt_api=>tt_job_parameter_value,
      END OF ty_job,
      tt_job TYPE STANDARD TABLE OF ty_job WITH EMPTY KEY.

    METHODS constructor
      IMPORTING io_log TYPE REF TO /cia/cprx_cl_log.

    METHODS install
      IMPORTING iv_masterdata TYPE abap_bool DEFAULT abap_true
                iv_schedule   TYPE abap_bool DEFAULT abap_true
                iv_force      TYPE abap_bool DEFAULT abap_false.

    METHODS uninstall.

    "! Check only, change nothing: connections, parameter proposals, master data
    METHODS check.

    "! Customer values as lines "CFG PARAM=VALUE" into the log
    METHODS export_config.

    "! Test alert in the format of a real error mail, without throttling and without business effect
    METHODS test_alert.

    "! Take over lines "PARAM=VALUE" from the job parameter P_CFG
    METHODS import_config
      IMPORTING it_lines TYPE /cia/cprx_cl_config=>tt_values.

    METHODS get_job_catalog
      RETURNING VALUE(rt_jobs) TYPE tt_job.

  PRIVATE SECTION.
    DATA mo_log TYPE REF TO /cia/cprx_cl_log.

    METHODS step_config.
    METHODS step_connectivity
      RETURNING VALUE(rv_ok) TYPE abap_bool.
    METHODS step_customer_settings.
    METHODS step_masterdata.
    METHODS step_schedule
      IMPORTING iv_force TYPE abap_bool.
    METHODS step_alerting.
    METHODS step_authorization.
    METHODS cancel_job
      IMPORTING iv_param TYPE csequence.
    METHODS next_start
      IMPORTING iv_time      TYPE t
      RETURNING VALUE(rv_ts) TYPE timestamp.
    METHODS job_param
      IMPORTING iv_name         TYPE csequence
      RETURNING VALUE(rv_param) TYPE string.
    METHODS timezone
      RETURNING VALUE(rv_timezone) TYPE timezone.
ENDCLASS.

CLASS /cia/cprx_cl_installer IMPLEMENTATION.

  METHOD constructor.
    mo_log = io_log.
  ENDMETHOD.

  METHOD install.
    mo_log->info( 'Installation of Praxedo adapter /CIA/CPRX started' ).

    step_config( ).
    step_authorization( ).
    DATA(lv_connected) = step_connectivity( ).
    DATA(lo_preflight) = NEW /cia/cprx_cl_preflight( mo_log ).
    IF lv_connected = abap_true.
      lo_preflight->discover( iv_apply = abap_true ).
    ENDIF.
    step_customer_settings( ).
    lo_preflight->check_masterdata( ).

    IF iv_masterdata = abap_true.
      IF lv_connected = abap_true.
        step_masterdata( ).
      ELSE.
        mo_log->warning( 'Master data skipped: connection missing. Run job SETUP again after setup.' ).
      ENDIF.
    ENDIF.

    IF iv_schedule = abap_true.
      IF lv_connected = abap_true OR iv_force = abap_true.
        step_schedule( iv_force ).
      ELSE.
        mo_log->warning( 'Jobs not scheduled: connection missing (P_FORCE = X schedules anyway).' ).
      ENDIF.
    ENDIF.

    step_alerting( ).

    mo_log->info( 'Remains manual: create a business role from /CIA/CPRX_BC_ADMIN + /CIA/CPRX_BC_JOBS and assign it to users' ).
    mo_log->info( 'Optional (real time SAP->Praxedo): Event Mesh + arrangement /CIA/CPRX_CS_EVENT_IN, otherwise delta job' ).
  ENDMETHOD.

  METHOD check.
    mo_log->info( 'Check run Praxedo adapter (P_MODE = P): nothing is changed' ).
    DATA(lv_connected) = step_connectivity( ).
    DATA(lo_preflight) = NEW /cia/cprx_cl_preflight( mo_log ).
    IF lv_connected = abap_true.
      lo_preflight->discover( iv_apply = abap_false ).
    ENDIF.
    step_customer_settings( ).
    lo_preflight->check_masterdata( ).
  ENDMETHOD.

  METHOD export_config.
    NEW /cia/cprx_cl_preflight( mo_log )->export_config( ).
  ENDMETHOD.

  METHOD test_alert.
    DATA(lo_alert) = NEW /cia/cprx_cl_alert( ).
    IF lo_alert->is_configured( ) = abap_false.
      mo_log->warning( 'Test alert not sent: ALERT_ACTIVE is not X or ALERT_RECIPIENTS is empty' ).
      RETURN.
    ENDIF.
    DATA(lt_lines) = VALUE /cia/cprx_cl_log=>tt_text(
      ( |TEST ALERT – not a real error. Triggered via the setup job (P_MODE = A) by { cl_abap_context_info=>get_user_technical_name( ) }.| )
      ( `This is what an error mail looks like: one error message per line from the job run or the queue.` )
      ( `Example: Event 8000000017: Material not in service order 8000000017: SP001 (11 PC)` ) ).
    DATA(lt_warnings) = VALUE /cia/cprx_cl_log=>tt_text(
      ( |TEST WARNING – not a real warning. Warnings are { COND string( WHEN /cia/cprx_cl_alert=>warnings_active( ) = abap_true
                                                                          THEN `reported (ALERT_WARNINGS = X)`
                                                                          ELSE `currently NOT reported (ALERT_WARNINGS empty)` ) }.| )
      ( `Example: Event 8000000016 is being edited – processing in the next run` )
      ( `Example: MASTERDATA: Event 8000000017: SRV_05: unrestricted stock in 2210/221A: 0 PC, required 11 PC` ) ).
    IF lo_alert->send( iv_key      = 'TEST'
                       iv_subject  = 'Test alert'
                       it_errors   = lt_lines
                       it_warnings = lt_warnings
                       iv_force    = abap_true ) = abap_true.
      mo_log->success( 'Test alert sent to ALERT_RECIPIENTS – check delivery in "Monitor Email Transmissions"' ).
    ELSE.
      mo_log->warning( |Test alert not sent: { lo_alert->last_error( ) }| ).
    ENDIF.
  ENDMETHOD.

  METHOD import_config.
    IF it_lines IS INITIAL.
      mo_log->warning( 'Import: P_CFG is empty – enter one "PARAM=VALUE" line from the export each' ).
      RETURN.
    ENDIF.
    step_config( ).
    NEW /cia/cprx_cl_preflight( mo_log )->import_config( it_lines ).
  ENDMETHOD.

  METHOD uninstall.
    LOOP AT get_job_catalog( ) INTO DATA(ls_job).
      cancel_job( job_param( ls_job-name ) ).
      mo_log->info( |Job { ls_job-name } cancelled| ).
    ENDLOOP.
    COMMIT WORK.
    mo_log->info( 'Data in /CIA/CPRX* tables is kept. Add-on uninstallation via Landscape Portal.' ).
  ENDMETHOD.

  METHOD get_job_catalog.
    rt_jobs = VALUE #(
      ( name        = 'OUTBOUND'
        template    = '/CIA/CPRX_JT_OUTBOUND'
        text        = 'Praxedo: Service Order Delta + Queue Retry'
        granularity = c_granularity-minutes
        value       = 5
        parameters  = VALUE #( ( name = 'P_DELTA' t_value = VALUE #( ( sign = 'I' option = 'EQ' low = 'X' ) ) ) ) )
      ( name        = 'FETCH'
        template    = '/CIA/CPRX_JT_FETCH'
        text        = 'Praxedo: Fetch Inbound Results'
        granularity = c_granularity-minutes
        value       = 15 )
      ( name        = 'POST'
        template    = '/CIA/CPRX_JT_POST'
        text        = 'Praxedo: Post Events'
        granularity = c_granularity-minutes
        value       = 15 )
      ( name        = 'PRODUCTS'
        template    = '/CIA/CPRX_JT_PRODUCTS'
        text        = 'Praxedo: Transfer Products'
        granularity = c_granularity-days
        value       = 1
        start_time  = '020000' )
      ( name        = 'REPORT'
        template    = '/CIA/CPRX_JT_REPORT'
        text        = 'Praxedo: Attach Reports to Service Orders'
        granularity = c_granularity-days
        value       = 1
        start_time  = '060000'
        parameters  = VALUE #( ( name = 'P_CHECK' t_value = VALUE #( ( sign = 'I' option = 'EQ' low = 'X' ) ) )
                               ( name = 'P_RETRY' t_value = VALUE #( ( sign = 'I' option = 'EQ' low = 'X' ) ) ) ) ) ).
  ENDMETHOD.

  METHOD step_config.
    DATA(lv_count)    = /cia/cprx_cl_config=>init_defaults( ).
    DATA(lv_obsolete) = /cia/cprx_cl_config=>delete_obsolete( ).
    " Correction: units were temporarily stored in external format (PC, HR) -> internal code
    DATA lt_tim_units TYPE STANDARD TABLE OF /cia/cprxtim-duration_unit WITH EMPTY KEY.
    DATA lt_mat_units TYPE STANDARD TABLE OF /cia/cprxmat-quantity_unit WITH EMPTY KEY.
    DATA(lv_units) = 0.
    SELECT DISTINCT duration_unit FROM /cia/cprxtim INTO TABLE @lt_tim_units.
    LOOP AT lt_tim_units INTO DATA(lv_tim_unit).
      DATA(lv_tim_internal) = CONV /cia/cprxtim-duration_unit( /cia/cprx_cl_mapper=>internal_unit( lv_tim_unit ) ).
      IF lv_tim_internal <> lv_tim_unit.
        UPDATE /cia/cprxtim SET duration_unit = @lv_tim_internal WHERE duration_unit = @lv_tim_unit.
        lv_units += sy-dbcnt.
      ENDIF.
    ENDLOOP.
    SELECT DISTINCT quantity_unit FROM /cia/cprxmat INTO TABLE @lt_mat_units.
    LOOP AT lt_mat_units INTO DATA(lv_mat_unit).
      DATA(lv_mat_internal) = CONV /cia/cprxmat-quantity_unit( /cia/cprx_cl_mapper=>internal_unit( lv_mat_unit ) ).
      IF lv_mat_internal <> lv_mat_unit.
        UPDATE /cia/cprxmat SET quantity_unit = @lv_mat_internal WHERE quantity_unit = @lv_mat_unit.
        lv_units += sy-dbcnt.
      ENDIF.
    ENDLOOP.
    COMMIT WORK.
    IF lv_units > 0.
      mo_log->info( |Units: { lv_units } time/material line(s) corrected to internal code| ).
    ENDIF.
    mo_log->success( |Configuration: { lv_count } default value(s) created, existing values unchanged| ).
    IF lv_obsolete > 0.
      mo_log->info( |Configuration: { lv_obsolete } obsolete parameters (PATH_*, REPORT_ID) deleted| ).
    ENDIF.
  ENDMETHOD.

  METHOD step_connectivity.
    rv_ok = abap_true.

    TRY.
        NEW /cia/cprx_cl_praxedo_api( )->/cia/cprx_if_praxedo_api~ping( ).
        mo_log->success( 'Connection Praxedo: OK' ).
      CATCH /cia/cprx_cx_error INTO DATA(lx_praxedo).
        rv_ok = abap_false.
        mo_log->error( |Connection Praxedo: { lx_praxedo->get_text( ) }| ).
        mo_log->error( 'MANUAL: comm. system PRAXEDO + arrangement /CIA/CPRX_CS_PRAXEDO (SOAP: Basic, REST v1: no auth.)' ).
    ENDTRY.

    TRY.
        NEW /cia/cprx_cl_srvord_api( )->/cia/cprx_if_srvord_api~ping( ).
        mo_log->success( 'Connection SAP loopback (service order/confirmation): OK' ).
      CATCH /cia/cprx_cx_error INTO DATA(lx_loopback).
        rv_ok = abap_false.
        mo_log->error( |SAP-Loopback: { lx_loopback->get_text( ) }| ).
        mo_log->error( 'MANUAL: create inbound arrangements of the SAP service APIs + arrangement /CIA/CPRX_CS_S4_LOOPBACK' ).
    ENDTRY.
  ENDMETHOD.

  METHOD step_customer_settings.
    " Parameters whose empty default should be a conscious business decision
    DATA(lt_check) = VALUE /cia/cprx_cl_config=>tt_default(
      ( param = /cia/cprx_cl_config=>c_param-prx_event_type      value = `Praxedo event type (mandatory for events)` )
      ( param = /cia/cprx_cl_config=>c_param-default_item_cat    value = `Praxedo item category for products without group` )
      ( param = /cia/cprx_cl_config=>c_param-activity_products   value = `Activity type -> service product (empty = DEFAULT_SRV_PRODUCT)` )
      ( param = /cia/cprx_cl_config=>c_param-conf_itemcat_time   value = `Item category times (empty = SAP determination)` )
      ( param = /cia/cprx_cl_config=>c_param-conf_itemcat_mat    value = `Item category material (empty = SAP determination)` )
      ( param = /cia/cprx_cl_config=>c_param-default_srv_product value = `Service product without Praxedo assignment` )
      ( param = /cia/cprx_cl_config=>c_param-default_srv_employee value = `Executing employee (business partner) for service confirmations` )
      ( param = /cia/cprx_cl_config=>c_param-product_types       value = `Product types for daily job (empty = all)` )
      ( param = /cia/cprx_cl_config=>c_param-relevant_so_types   value = `Service order types (empty = all)` )
      ( param = /cia/cprx_cl_config=>c_param-alert_recipients    value = `Recipients of error mails (empty = no alerting)` )
      ( param = /cia/cprx_cl_config=>c_param-alert_sender        value = `Sender from released mail domain` ) ).

    LOOP AT lt_check INTO DATA(ls_check).
      IF /cia/cprx_cl_config=>get( ls_check-param ) IS INITIAL.
        mo_log->warning( |CHECK: { ls_check-param } – { ls_check-value } (app Custom Business Configurations)| ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD step_masterdata.
    MODIFY ENTITIES OF /cia/cprx_r_productgroup
      ENTITY ProductGroup EXECUTE loadFromSap FROM VALUE #( ( %cid = 'LOAD_PG' ) )
      FAILED DATA(ls_pg_failed) ##NEEDED.
    MODIFY ENTITIES OF /cia/cprx_r_equipmenttype
      ENTITY EquipmentType EXECUTE loadFromSap FROM VALUE #( ( %cid = 'LOAD_EQT' ) )
      FAILED DATA(ls_eqt_failed) ##NEEDED.
    COMMIT ENTITIES.

    DATA(lo_masterdata) = NEW /cia/cprx_cl_masterdata( ).
    TRY.
        mo_log->success( |{ lo_masterdata->send_product_groups( ) } product group(s) transferred to Praxedo| ).
      CATCH /cia/cprx_cx_error INTO DATA(lx_pg).
        mo_log->error( |Product groups: { lx_pg->get_text( ) }| ).
    ENDTRY.
    TRY.
        mo_log->success( |{ lo_masterdata->send_equipment_types( ) } equipment type(s) transferred to Praxedo| ).
      CATCH /cia/cprx_cx_error INTO DATA(lx_eqt).
        mo_log->error( |Equipment types: { lx_eqt->get_text( ) }| ).
    ENDTRY.
    mo_log->info( 'Products: first full transfer in the first run of job PRODUCTS' ).
  ENDMETHOD.

  METHOD step_schedule.
    DATA(lv_timezone) = timezone( ).

    LOOP AT get_job_catalog( ) INTO DATA(ls_job).
      DATA(lv_param) = job_param( ls_job-name ).

      IF /cia/cprx_cl_config=>get( iv_param = lv_param iv_default = `` ) IS NOT INITIAL.
        IF iv_force = abap_false.
          mo_log->info( |Job { ls_job-name } already scheduled (P_FORCE = X reschedules)| ).
          CONTINUE.
        ENDIF.
        cancel_job( lv_param ).
      ENDIF.

      TRY.
          cl_apj_rt_api=>schedule_job(
            EXPORTING
              iv_job_template_name   = CONV #( ls_job-template )
              iv_job_text            = CONV #( ls_job-text )
              is_start_info          = VALUE #( start_immediately = xsdbool( ls_job-start_time IS INITIAL )
                                                timestamp         = COND #( WHEN ls_job-start_time IS NOT INITIAL
                                                                            THEN next_start( ls_job-start_time ) ) )
              is_scheduling_info     = VALUE #( periodic_granularity = ls_job-granularity
                                                periodic_value       = ls_job-value
                                                timezone             = lv_timezone )
              it_job_parameter_value = ls_job-parameters
            IMPORTING
              ev_jobname             = DATA(lv_jobname)
              ev_jobcount            = DATA(lv_jobcount) ).

          /cia/cprx_cl_config=>set( iv_param = lv_param iv_value = |{ lv_jobname };{ lv_jobcount }| ).
          COMMIT WORK.
          mo_log->success( |Job { ls_job-name } scheduled (every { ls_job-value } { ls_job-granularity })| ).

        CATCH cx_apj_rt INTO DATA(lx_apj).
          mo_log->error( |Job { ls_job-name } could not be scheduled: { lx_apj->get_text( ) }| ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD step_authorization.
    " The scheduled jobs run under this user -> it needs
    " /CIA/CPRXA with 01, 02, 16 (IAM app /CIA/CPRX_JOBS)
    DATA(act) = /cia/cprx_if_constants=>activity.
    DATA(lt_missing) = VALUE /cia/cprx_cl_log=>tt_text(
      ( COND #( WHEN /cia/cprx_cl_auth=>is_allowed( act-create )  = abap_false THEN `01` ) )
      ( COND #( WHEN /cia/cprx_cl_auth=>is_allowed( act-change )  = abap_false THEN `02` ) )
      ( COND #( WHEN /cia/cprx_cl_auth=>is_allowed( act-execute ) = abap_false THEN `16` ) ) ).
    DELETE lt_missing WHERE table_line IS INITIAL.
    IF lt_missing IS INITIAL.
      mo_log->success( 'Authorization /CIA/CPRXA for the job user: OK' ).
    ELSE.
      mo_log->error( |MANUAL: job user lacks /CIA/CPRXA ACTVT { concat_lines_of( table = lt_missing sep = `, ` ) } | &&
                     |(assign a business role with catalog /CIA/CPRX_BC_JOBS)| ).
    ENDIF.
  ENDMETHOD.

  METHOD step_alerting.
    " Test mail = proof that mail sending and recipients work
    DATA(lo_alert) = NEW /cia/cprx_cl_alert( ).
    IF lo_alert->is_configured( ) = abap_false.
      mo_log->warning( 'CHECK: mail alerting not configured (ALERT_RECIPIENTS, ALERT_SENDER)' ).
      RETURN.
    ENDIF.

    DATA(lv_errors)   = lines( mo_log->get_errors( ) ).
    DATA(lt_warnings) = mo_log->get_warnings( ).
    DATA(lt_lines) = VALUE /cia/cprx_cl_log=>tt_text(
      ( `Setup job /CIA/CPRX_JT_SETUP was executed.` )
      ( COND #( WHEN lv_errors = 0 THEN `Result: no errors. Mail alerting is active.`
                ELSE |Result: { lv_errors } error(s) – details follow in a separate error mail and in the job log.| ) )
      ( COND #( WHEN lt_warnings IS INITIAL THEN `No warnings.`
                ELSE |{ lines( lt_warnings ) } warning(s):| ) ) ).
    APPEND LINES OF lt_warnings TO lt_lines.

    IF lo_alert->send_info( iv_subject = 'Installation / test mail alerting' it_lines = lt_lines ) = abap_true.
      mo_log->success( 'Test mail sent to ALERT_RECIPIENTS' ).
    ELSE.
      " Warning instead of error: mail sending is optional and must not abort the setup job
      mo_log->warning( |Test mail not sent: { lo_alert->last_error( ) }| ).
      mo_log->warning( |CHECK: sender { /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-alert_sender ) } | &&
                       |from a released sender domain, recipients in allowed domains (SSCUI 101312), | &&
                       |details in Monitor Email Transmissions| ).
    ENDIF.
  ENDMETHOD.

  METHOD cancel_job.
    DATA(lv_value) = /cia/cprx_cl_config=>get( iv_param = iv_param iv_default = `` ).
    CHECK lv_value IS NOT INITIAL.
    SPLIT lv_value AT ';' INTO DATA(lv_jobname) DATA(lv_jobcount).
    TRY.
        cl_apj_rt_api=>cancel_job( iv_jobname  = CONV #( lv_jobname )
                                   iv_jobcount = CONV #( lv_jobcount ) ).
      CATCH cx_apj_rt ##NO_HANDLER.
        " Job no longer exists / already finished
    ENDTRY.
    /cia/cprx_cl_config=>set( iv_param = iv_param iv_value = `` ).
  ENDMETHOD.

  METHOD next_start.
    " tomorrow at the given time (user's time zone)
    DATA(lv_date)     = CONV d( cl_abap_context_info=>get_system_date( ) + 1 ).
    DATA(lv_timezone) = timezone( ).
    CONVERT DATE lv_date TIME iv_time INTO TIME STAMP rv_ts TIME ZONE lv_timezone.
  ENDMETHOD.

  METHOD timezone.
    TRY.
        rv_timezone = cl_abap_context_info=>get_user_time_zone( ).
      CATCH cx_abap_context_info_error.
        rv_timezone = 'UTC'.
    ENDTRY.
  ENDMETHOD.

  METHOD job_param.
    rv_param = |{ /cia/cprx_cl_config=>c_param-job_prefix }{ iv_name }|.
  ENDMETHOD.

ENDCLASS.
