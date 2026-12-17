" ---- Local Types ----------------------------------------------------
CLASS lhc_extension DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    CONSTANTS c_state TYPE string VALUE `VAL_EXT`.
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR Extension RESULT result.
    METHODS prepareentry FOR DETERMINE ON MODIFY
      IMPORTING keys FOR Extension~prepareEntry.
    METHODS validateentry FOR VALIDATE ON SAVE
      IMPORTING keys FOR Extension~validateEntry.
    METHODS checkclass FOR MODIFY
      IMPORTING keys FOR ACTION Extension~checkClass RESULT result.
    "! Check result as field values (S/E and shortened message)
    METHODS check_values
      IMPORTING iv_class         TYPE csequence
      EXPORTING ev_status        TYPE /cia/cprxenh-check_status
                ev_message       TYPE /cia/cprxenh-check_message.
ENDCLASS.

CLASS lhc_extension IMPLEMENTATION.

  METHOD get_global_authorizations.
    DATA(act) = /cia/cprx_if_constants=>activity.
    DATA(lv_create)  = COND #( WHEN /cia/cprx_cl_auth=>is_allowed( act-create )  = abap_true THEN if_abap_behv=>auth-allowed ELSE if_abap_behv=>auth-unauthorized ).
    DATA(lv_change)  = COND #( WHEN /cia/cprx_cl_auth=>is_allowed( act-change )  = abap_true THEN if_abap_behv=>auth-allowed ELSE if_abap_behv=>auth-unauthorized ).
    DATA(lv_delete)  = COND #( WHEN /cia/cprx_cl_auth=>is_allowed( act-delete )  = abap_true THEN if_abap_behv=>auth-allowed ELSE if_abap_behv=>auth-unauthorized ).
    DATA(lv_execute) = COND #( WHEN /cia/cprx_cl_auth=>is_allowed( act-execute ) = abap_true THEN if_abap_behv=>auth-allowed ELSE if_abap_behv=>auth-unauthorized ).
    result = VALUE #( %create            = lv_create
                      %update            = lv_change
                      %delete            = lv_delete
                      %action-checkClass = lv_execute ).
  ENDMETHOD.

  METHOD check_values.
    CLEAR: ev_status, ev_message.
    CHECK condense( CONV string( iv_class ) ) <> ``.
    DATA(ls_check) = /cia/cprx_cl_extension=>check_class( iv_class ).
    ev_status  = COND #( WHEN ls_check-ok = abap_true THEN 'S' ELSE 'E' ).
    ev_message = ls_check-message.
  ENDMETHOD.

  METHOD prepareentry.
    DATA lt_update TYPE TABLE FOR UPDATE /cia/cprx_r_extension\\Extension.
    READ ENTITIES OF /cia/cprx_r_extension IN LOCAL MODE
      ENTITY Extension FIELDS ( ClassName CheckStatus CheckMessage ) WITH CORRESPONDING #( keys )
      RESULT DATA(lt_data).

    LOOP AT lt_data INTO DATA(ls_data).
      DATA(lv_class) = to_upper( condense( CONV string( ls_data-ClassName ) ) ).
      check_values( EXPORTING iv_class   = lv_class
                    IMPORTING ev_status  = DATA(lv_status)
                              ev_message = DATA(lv_message) ).
      " Write only on change (otherwise our own change triggers again)
      CHECK lv_class <> ls_data-ClassName OR lv_status <> ls_data-CheckStatus OR lv_message <> ls_data-CheckMessage.
      APPEND VALUE #( %tky                  = ls_data-%tky
                      ClassName             = lv_class
                      CheckStatus           = lv_status
                      CheckMessage          = lv_message
                      %control-ClassName    = COND #( WHEN lv_class <> ls_data-ClassName
                                                      THEN if_abap_behv=>mk-on ELSE if_abap_behv=>mk-off )
                      %control-CheckStatus  = if_abap_behv=>mk-on
                      %control-CheckMessage = if_abap_behv=>mk-on ) TO lt_update.
    ENDLOOP.
    CHECK lt_update IS NOT INITIAL.
    MODIFY ENTITIES OF /cia/cprx_r_extension IN LOCAL MODE
      ENTITY Extension UPDATE FROM lt_update.
  ENDMETHOD.

  METHOD validateentry.
    DATA lt_areas TYPE STANDARD TABLE OF string WITH EMPTY KEY.
    DATA(a) = /cia/cprx_if_extension=>area.
    lt_areas = VALUE #( ( CONV #( a-all ) ) ( CONV #( a-customer ) ) ( CONV #( a-location ) )
                                         ( CONV #( a-equipment ) ) ( CONV #( a-equipment_type ) ) ( CONV #( a-product ) )
                                         ( CONV #( a-product_group ) ) ( CONV #( a-order ) ) ( CONV #( a-inbound ) )
                                         ( CONV #( a-posting ) ) ).

    READ ENTITIES OF /cia/cprx_r_extension IN LOCAL MODE
      ENTITY Extension FIELDS ( Area ClassName IsActive ) WITH CORRESPONDING #( keys )
      RESULT DATA(lt_data).

    LOOP AT lt_data INTO DATA(ls_data).
      APPEND VALUE #( %tky = ls_data-%tky %state_area = c_state ) TO reported-extension.
      DATA(lv_text) = ``.
      DATA(lv_on_area) = abap_false.
      DATA(lv_class) = to_upper( condense( CONV string( ls_data-ClassName ) ) ).

      IF NOT line_exists( lt_areas[ table_line = condense( CONV string( ls_data-Area ) ) ] ).
        lv_text    = |Area "{ ls_data-Area }" is unknown (use the value help)|.
        lv_on_area = abap_true.
      ELSEIF lv_class IS INITIAL.
        lv_text = `Class is missing`.
      ELSE.
        " Each class only once per area (active entries of other records)
        SELECT SINGLE @abap_true FROM /cia/cprxenh
          WHERE area           = @ls_data-Area
            AND class_name     = @lv_class
            AND extension_uuid <> @ls_data-ExtensionUUID
          INTO @DATA(lv_duplicate).
        IF lv_duplicate = abap_true.
          lv_text = |Class { lv_class } is already registered for area { ls_data-Area }|.
        ELSEIF ls_data-IsActive = abap_true.
          DATA(ls_check) = /cia/cprx_cl_extension=>check_class( lv_class ).
          IF ls_check-ok = abap_false.
            lv_text = |{ ls_check-message }. Save the entry as inactive or correct the class|.
          ENDIF.
        ENDIF.
        CLEAR lv_duplicate.
      ENDIF.

      CHECK lv_text IS NOT INITIAL.
      APPEND VALUE #( %tky = ls_data-%tky ) TO failed-extension.
      APPEND VALUE #( %tky              = ls_data-%tky
                      %state_area       = c_state
                      %msg              = /cia/cprx_cx_text_msg=>create( severity = if_abap_behv_message=>severity-error
                                                                 text     = lv_text )
                      %element-Area      = COND #( WHEN lv_on_area = abap_true THEN if_abap_behv=>mk-on ELSE if_abap_behv=>mk-off )
                      %element-ClassName = COND #( WHEN lv_on_area = abap_false THEN if_abap_behv=>mk-on ELSE if_abap_behv=>mk-off ) )
             TO reported-extension.
    ENDLOOP.
  ENDMETHOD.

  METHOD checkclass.
    DATA lt_update TYPE TABLE FOR UPDATE /cia/cprx_r_extension\\Extension.
    READ ENTITIES OF /cia/cprx_r_extension IN LOCAL MODE
      ENTITY Extension FIELDS ( ClassName ) WITH CORRESPONDING #( keys )
      RESULT DATA(lt_data).

    LOOP AT lt_data INTO DATA(ls_data).
      check_values( EXPORTING iv_class   = ls_data-ClassName
                    IMPORTING ev_status  = DATA(lv_status)
                              ev_message = DATA(lv_message) ).
      APPEND VALUE #( %tky                  = ls_data-%tky
                      CheckStatus           = lv_status
                      CheckMessage          = lv_message
                      %control-CheckStatus  = if_abap_behv=>mk-on
                      %control-CheckMessage = if_abap_behv=>mk-on ) TO lt_update.
      APPEND VALUE #( %tky = ls_data-%tky
                      %msg = /cia/cprx_cx_text_msg=>create(
                               severity = COND #( WHEN lv_status = 'S' THEN if_abap_behv_message=>severity-success
                                                  ELSE if_abap_behv_message=>severity-error )
                               text     = COND #( WHEN lv_message IS NOT INITIAL THEN lv_message ELSE `Class is missing` ) ) )
             TO reported-extension.
    ENDLOOP.

    MODIFY ENTITIES OF /cia/cprx_r_extension IN LOCAL MODE
      ENTITY Extension UPDATE FROM lt_update.

    READ ENTITIES OF /cia/cprx_r_extension IN LOCAL MODE
      ENTITY Extension ALL FIELDS WITH CORRESPONDING #( keys ) RESULT DATA(lt_result).
    result = VALUE #( FOR r IN lt_result ( %tky = r-%tky %param = r ) ).
  ENDMETHOD.

ENDCLASS.
