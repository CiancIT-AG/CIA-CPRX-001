CLASS /cia/cprx_cl_alert DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    CONSTANTS c_max_lines TYPE i VALUE 50.

    "! Error alert (bundled, throttled)
    "! @parameter rv_sent | X = mail sent
    METHODS send
      IMPORTING iv_key         TYPE csequence
                iv_subject     TYPE csequence
                it_errors      TYPE /cia/cprx_cl_log=>tt_text OPTIONAL
                it_warnings    TYPE /cia/cprx_cl_log=>tt_text OPTIONAL
                iv_force       TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(rv_sent) TYPE abap_bool.

    "! ALERT_WARNINGS = X: also report pure warnings
    CLASS-METHODS warnings_active
      RETURNING VALUE(rv_result) TYPE abap_bool.

    "! Source in plain text from the alert key, e.g. JOB_POST -> Job POST
    CLASS-METHODS source_text
      IMPORTING iv_key         TYPE csequence
      RETURNING VALUE(rv_text) TYPE string.

    "! Count text for the subject, e.g. "2 error(s), 1 warning(s)"
    CLASS-METHODS counts_text
      IMPORTING iv_errors      TYPE i
                iv_warnings    TYPE i
      RETURNING VALUE(rv_text) TYPE string.

    "! Information mail without throttling (e.g. installation result)
    METHODS send_info
      IMPORTING iv_subject     TYPE csequence
                it_lines       TYPE /cia/cprx_cl_log=>tt_text
      RETURNING VALUE(rv_sent) TYPE abap_bool.

    "! Recipients maintained and alerting active?
    METHODS is_configured
      RETURNING VALUE(rv_result) TYPE abap_bool.

    "! Error text of the last failed send (empty = no error)
    METHODS last_error
      RETURNING VALUE(rv_text) TYPE string.

  PRIVATE SECTION.
    DATA mv_last_error TYPE string.

    METHODS is_throttled
      IMPORTING iv_key           TYPE csequence
      RETURNING VALUE(rv_result) TYPE abap_bool.

    METHODS remember_sent
      IMPORTING iv_key TYPE csequence.

    METHODS deliver
      IMPORTING iv_subject     TYPE csequence
                iv_html        TYPE string
      RETURNING VALUE(rv_sent) TYPE abap_bool.

    METHODS build_html
      IMPORTING iv_title       TYPE csequence
                it_lines       TYPE /cia/cprx_cl_log=>tt_text
                it_warnings    TYPE /cia/cprx_cl_log=>tt_text OPTIONAL
                iv_is_error    TYPE abap_bool
                iv_key         TYPE csequence OPTIONAL
      RETURNING VALUE(rv_html) TYPE string.

    "! Section with heading and numbered messages
    METHODS html_section
      IMPORTING iv_heading     TYPE csequence
                it_lines       TYPE /cia/cprx_cl_log=>tt_text
                iv_color       TYPE csequence
                iv_background  TYPE csequence
      RETURNING VALUE(rv_html) TYPE string.

    "! Key figure tile (e.g. number of errors)
    METHODS html_tile
      IMPORTING iv_value       TYPE i
                iv_label       TYPE csequence
                iv_color       TYPE csequence
      RETURNING VALUE(rv_html) TYPE string.


    METHODS system_name
      RETURNING VALUE(rv_name) TYPE string.

    METHODS html_escape
      IMPORTING iv_value        TYPE csequence
      RETURNING VALUE(rv_value) TYPE string.
ENDCLASS.

CLASS /cia/cprx_cl_alert IMPLEMENTATION.

  METHOD send.
    CHECK is_configured( ) = abap_true.
    CHECK it_errors IS NOT INITIAL OR it_warnings IS NOT INITIAL.

    IF iv_force = abap_false AND is_throttled( iv_key ) = abap_true.
      RETURN.                                   " within the throttling window
    ENDIF.

    rv_sent = deliver(
      iv_subject = |[Praxedo Adapter] { iv_subject } – { counts_text( iv_errors   = lines( it_errors )
                                                                      iv_warnings = lines( it_warnings ) ) } ({ system_name( ) })|
      iv_html    = build_html( iv_title    = iv_subject
                               it_lines    = it_errors
                               it_warnings = it_warnings
                               iv_is_error = abap_true
                               iv_key      = iv_key ) ).

    IF rv_sent = abap_true.
      remember_sent( iv_key ).
    ENDIF.
  ENDMETHOD.

  METHOD send_info.
    CHECK is_configured( ) = abap_true.
    rv_sent = deliver(
      iv_subject = |[Praxedo Adapter] { iv_subject } ({ system_name( ) })|
      iv_html    = build_html( iv_title    = iv_subject
                               it_lines    = it_lines
                               iv_is_error = abap_false
                               iv_key      = 'SETUP' ) ).
  ENDMETHOD.

  METHOD warnings_active.
    rv_result = xsdbool( /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-alert_warnings ) = 'X' ).
  ENDMETHOD.

  METHOD counts_text.
    IF iv_errors > 0.
      rv_text = |{ iv_errors } error(s)|.
    ENDIF.
    IF iv_warnings > 0.
      rv_text = |{ rv_text }{ COND string( WHEN rv_text IS NOT INITIAL THEN `, ` ) }{ iv_warnings } warning(s)|.
    ENDIF.
  ENDMETHOD.

  METHOD last_error.
    rv_text = mv_last_error.
  ENDMETHOD.

  METHOD is_configured.
    rv_result = xsdbool( /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-alert_active ) = 'X'
                     AND /cia/cprx_cl_config=>get_list( /cia/cprx_cl_config=>c_param-alert_recipients ) IS NOT INITIAL
                     AND /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-alert_sender ) IS NOT INITIAL ).
  ENDMETHOD.

  METHOD is_throttled.
    DATA lv_last TYPE timestampl.
    DATA lv_now  TYPE timestampl.

    DATA(lv_minutes) = /cia/cprx_cl_config=>get_int( /cia/cprx_cl_config=>c_param-alert_throttle_min ).
    CHECK lv_minutes > 0.

    DATA(lv_value) = /cia/cprx_cl_config=>get(
                       iv_param   = |{ /cia/cprx_cl_config=>c_param-alert_ts_prefix }{ iv_key }|
                       iv_default = `` ).
    CHECK lv_value IS NOT INITIAL.

    TRY.
        lv_last = CONV timestampl( lv_value ).
      CATCH cx_sy_conversion_error.
        RETURN.
    ENDTRY.

    GET TIME STAMP FIELD lv_now.
    TRY.
        rv_result = xsdbool( cl_abap_tstmp=>subtract( tstmp1 = lv_now tstmp2 = lv_last ) < lv_minutes * 60 ).
      CATCH cx_parameter_invalid_range cx_parameter_invalid_type.
        rv_result = abap_false.
    ENDTRY.
  ENDMETHOD.

  METHOD remember_sent.
    DATA lv_now TYPE timestampl.
    GET TIME STAMP FIELD lv_now.
    /cia/cprx_cl_config=>set( iv_param = |{ /cia/cprx_cl_config=>c_param-alert_ts_prefix }{ iv_key }|
                              iv_value = |{ lv_now }| ).
    COMMIT WORK.
  ENDMETHOD.

  METHOD deliver.
    DATA(lo_log) = /cia/cprx_cl_log=>create( /cia/cprx_if_constants=>log-sub_alert ).
    TRY.
        DATA(lo_mail) = cl_bcs_mail_message=>create_instance( ).
        lo_mail->set_sender( CONV #( /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-alert_sender ) ) ).

        LOOP AT /cia/cprx_cl_config=>get_list( /cia/cprx_cl_config=>c_param-alert_recipients ) INTO DATA(lv_recipient).
          lo_mail->add_recipient( CONV #( lv_recipient ) ).
        ENDLOOP.

        DATA(lv_subject) = CONV string( iv_subject ).
        IF strlen( lv_subject ) > 120.
          lv_subject = lv_subject(120).
        ENDIF.
        lo_mail->set_subject( CONV #( lv_subject ) ).
        lo_mail->set_main( cl_bcs_mail_textpart=>create_instance( iv_content      = iv_html
                                                                  iv_content_type = 'text/html' ) ).
        lo_mail->send( ).
        rv_sent = abap_true.

      CATCH cx_bcs_mail INTO DATA(lx_mail).
        " Never pass mail errors on to the business processing
        mv_last_error = lx_mail->get_text( ).
        IF mv_last_error IS INITIAL.
          mv_last_error = `Mail sending rejected (CX_BCS_MAIL without message text)`.
        ENDIF.
        lo_log->error( |Alert mail not sent: { mv_last_error }| ).
        lo_log->save( ).
    ENDTRY.
  ENDMETHOD.

  METHOD build_html.
    DATA(lv_is_test)    = xsdbool( iv_key = 'TEST' ).
    DATA(lv_errors)     = COND i( WHEN iv_is_error = abap_true THEN lines( it_lines ) ).
    DATA(lv_warnings)   = COND i( WHEN iv_is_error = abap_true THEN lines( it_warnings ) ).
    DATA(lv_url)        = system_name( ).
    DATA(lv_host)       = replace( val = lv_url pcre = `^https?://` with = `` ).
    DATA(lv_throttle)   = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-alert_throttle_min ).

    " Severity: color and label in the header
    DATA(lv_accent) = COND string( WHEN lv_is_test = abap_true  THEN `#6d28d9`
                                   WHEN lv_errors > 0           THEN `#b91c1c`
                                   WHEN lv_warnings > 0         THEN `#b45309`
                                   ELSE `#1d4ed8` ).
    DATA(lv_level)  = COND string( WHEN lv_is_test = abap_true  THEN `Test alert`
                                   WHEN lv_errors > 0           THEN `Error`
                                   WHEN lv_warnings > 0         THEN `Warning`
                                   ELSE `Information` ).
    DATA(lv_summary) = COND string(
      WHEN iv_is_error = abap_false THEN `Information on the Praxedo adapter`
      ELSE |{ counts_text( iv_errors = lv_errors iv_warnings = lv_warnings ) } – { source_text( iv_key ) }| ).

    " Key figures
    DATA(lv_tiles) = ``.
    IF iv_is_error = abap_true.
      lv_tiles =
        |<tr><td style="padding:20px 28px 4px 28px">| &&
        |<table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr>| &&
        html_tile( iv_value = lv_errors   iv_label = `Errors`     iv_color = COND #( WHEN lv_errors > 0   THEN `#b91c1c` ELSE `#9ca3af` ) ) &&
        |<td width="12"></td>| &&
        html_tile( iv_value = lv_warnings iv_label = `Warnings`  iv_color = COND #( WHEN lv_warnings > 0 THEN `#b45309` ELSE `#9ca3af` ) ) &&
        |</tr></table></td></tr>|.
    ENDIF.

    " Key data
    DATA(lv_meta) =
      |<tr><td style="padding:16px 28px 4px 28px">| &&
      |<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="font-size:13px;color:#374151">| &&
      |<tr><td width="110" style="padding:3px 0;color:#6b7280">Source</td><td style="padding:3px 0">{ html_escape( source_text( iv_key ) ) }</td></tr>| &&
      |<tr><td width="110" style="padding:3px 0;color:#6b7280">System</td>| &&
      |<td style="padding:3px 0"><a href="{ html_escape( lv_url ) }/ui" style="color:#1d4ed8;text-decoration:none">{ html_escape( lv_host ) }</a></td></tr>| &&
      |<tr><td width="110" style="padding:3px 0;color:#6b7280">Time</td>| &&
      |<td style="padding:3px 0">{ html_escape( /cia/cprx_cl_mapper=>to_display( utclong_current( ) ) ) }</td></tr>| &&
      |</table></td></tr>|.

    " Messages
    DATA(lv_body) = ``.
    IF iv_is_error = abap_false.
      lv_body = html_section( iv_heading = `Details` it_lines = it_lines iv_color = `#1d4ed8` iv_background = `#eff6ff` ).
    ELSE.
      IF it_lines IS NOT INITIAL.
        lv_body = html_section( iv_heading = |Errors ({ lv_errors })| it_lines = it_lines
                                iv_color = `#b91c1c` iv_background = `#fef2f2` ).
      ENDIF.
      IF it_warnings IS NOT INITIAL.
        lv_body = lv_body && html_section( iv_heading = |Warnings ({ lv_warnings })| it_lines = it_warnings
                                           iv_color = `#b45309` iv_background = `#fffbeb` ).
      ENDIF.
    ENDIF.

    " Recommended next steps
    DATA(lv_steps) = COND string(
      WHEN lv_is_test = abap_true THEN
        `<li>No action required – this mail only checks sending and layout.</li>` &&
        `<li>If the mail arrives, alerting is ready for this system.</li>`
      WHEN iv_is_error = abap_false THEN
        `<li>Details are in the log of the setup job (app "Application Jobs").</li>`
      WHEN lv_errors > 0 THEN
        `<li>Open the log: app "Application Jobs" → job run → log, or admin app "Praxedo Adapter Administration" → tab Queue.</li>` &&
        `<li>Fix the cause (e.g. master data, connection, configuration in "Custom Business Configurations").</li>` &&
        `<li>Reprocess the affected events or restart the job.</li>`
      ELSE
        `<li>Warnings do not interrupt processing; the next run tries again.</li>` &&
        `<li>Please check when convenient, especially recurring warnings and master data findings.</li>` ).
    DATA(lv_next) =
      |<tr><td style="padding:8px 28px 24px 28px">| &&
      |<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="background:#f9fafb;border:1px solid #e5e7eb">| &&
      |<tr><td style="padding:12px 16px;font-size:13px;color:#374151">| &&
      |<div style="font-weight:600;margin-bottom:6px;color:#111827">Recommended next steps</div>| &&
      |<ul style="margin:0;padding-left:18px;line-height:1.6">{ lv_steps }</ul>| &&
      |</td></tr></table></td></tr>|.

    " Footer
    DATA(lv_footer) =
      |<tr><td style="padding:14px 28px;background:#f9fafb;border-top:1px solid #e5e7eb;font-size:11px;line-height:1.5;color:#6b7280">| &&
      |Generated automatically by the Praxedo adapter in SAP S/4HANA Cloud. Please do not reply to this mail.| &&
      COND string( WHEN iv_is_error = abap_true AND lv_is_test = abap_false
                   THEN |<br>Further mails on this issue at the earliest after { lv_throttle } minutes.| ) &&
      |<br>Recipients and settings: app "Custom Business Configurations", parameters ALERT_*.| &&
      |</td></tr>|.

    rv_html =
      |<!DOCTYPE html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"></head>| &&
      |<body style="margin:0;padding:0;background:#f3f4f6">| &&
      |<div style="display:none;max-height:0;overflow:hidden;opacity:0">{ html_escape( lv_summary ) }</div>| &&
      |<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="background:#f3f4f6">| &&
      |<tr><td align="center" style="padding:24px 12px">| &&
      |<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="640" | &&
      |style="width:100%;max-width:640px;background:#ffffff;border:1px solid #e5e7eb;font-family:'Segoe UI',Arial,Helvetica,sans-serif;color:#111827">| &&
      |<tr><td style="background:{ lv_accent };padding:18px 28px">| &&
      |<div style="font-size:11px;letter-spacing:1px;text-transform:uppercase;color:#ffffff;opacity:0.85">Praxedo Adapter &#183; { html_escape( lv_level ) }</div>| &&
      |<div style="font-size:20px;font-weight:600;color:#ffffff;margin-top:4px">{ html_escape( iv_title ) }</div>| &&
      |<div style="font-size:13px;color:#ffffff;opacity:0.9;margin-top:2px">{ html_escape( lv_summary ) }</div>| &&
      |</td></tr>| &&
      lv_tiles && lv_meta && lv_body && lv_next && lv_footer &&
      |</table></td></tr></table></body></html>|.
  ENDMETHOD.

  METHOD html_section.
    DATA(lv_rows) = ``.
    DATA(lv_no)   = 0.
    LOOP AT it_lines INTO DATA(lv_line) TO c_max_lines.
      lv_no += 1.
      lv_rows = lv_rows &&
        |<tr><td width="28" valign="top" style="padding:9px 0;font-size:12px;color:#9ca3af">{ lv_no }</td>| &&
        |<td style="padding:9px 12px;font-size:13px;line-height:1.45;color:#1f2937;background:{ iv_background };| &&
        |border-left:3px solid { iv_color }">{ html_escape( lv_line ) }</td></tr>| &&
        |<tr><td colspan="2" height="6" style="font-size:0;line-height:0">&nbsp;</td></tr>|.
    ENDLOOP.
    IF lines( it_lines ) > c_max_lines.
      lv_rows = lv_rows &&
        |<tr><td></td><td style="padding:4px 12px;font-size:12px;color:#6b7280">| &&
        |… and { lines( it_lines ) - c_max_lines } more messages in the application log</td></tr>|.
    ENDIF.
    rv_html =
      |<tr><td style="padding:16px 28px 4px 28px">| &&
      |<div style="font-size:14px;font-weight:600;color:{ iv_color };margin-bottom:8px">{ html_escape( iv_heading ) }</div>| &&
      |<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%">{ lv_rows }</table>| &&
      |</td></tr>|.
  ENDMETHOD.

  METHOD html_tile.
    rv_html =
      |<td width="120" style="border:1px solid #e5e7eb;border-top:3px solid { iv_color };padding:10px 14px">| &&
      |<div style="font-size:24px;font-weight:700;color:{ iv_color }">{ iv_value }</div>| &&
      |<div style="font-size:12px;color:#6b7280">{ html_escape( iv_label ) }</div></td>|.
  ENDMETHOD.

  METHOD source_text.
    DATA(lv_key) = to_upper( condense( CONV string( iv_key ) ) ).
    rv_text = COND #(
      WHEN lv_key = `TEST`           THEN `Test alert (setup job, P_MODE = A)`
      WHEN lv_key = `SETUP`          THEN `Setup job`
      WHEN lv_key CP `QUEUE*`        THEN `Queue (background processing)`
      WHEN lv_key CP `JOB_*_WARN`    THEN |Job { substring( val = lv_key off = 4 len = strlen( lv_key ) - 9 ) }|
      WHEN lv_key CP `JOB_*`         THEN |Job { substring( val = lv_key off = 4 ) }|
      WHEN lv_key IS INITIAL         THEN `Praxedo Adapter`
      ELSE lv_key ).
  ENDMETHOD.

  METHOD system_name.
    TRY.
        rv_name = cl_abap_context_info=>get_system_url( ).
      CATCH cx_abap_context_info_error.
        rv_name = `S/4HANA Cloud`.
    ENDTRY.
  ENDMETHOD.

  METHOD html_escape.
    rv_value = escape( val = iv_value format = cl_abap_format=>e_xss_ml ).
  ENDMETHOD.

ENDCLASS.
