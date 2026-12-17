CLASS /cia/cprx_cl_prx_console DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.

CLASS /cia/cprx_cl_prx_console IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    CONSTANTS lc_code TYPE string VALUE ``.   " Praxedo code of the event, e.g. `8000000123-10`

    DATA(lo_api) = NEW /cia/cprx_cl_praxedo_api( ).

    " 1) Which date types does searchEvents accept? (without status filter)
    DATA(lv_now)   = utclong_current( ).
    DATA(lv_to)    = /cia/cprx_cl_mapper=>to_iso( lv_now ).
    DATA(lv_from)  = /cia/cprx_cl_mapper=>to_iso( utclong_add( val = lv_now days = -7 ) ).
    DATA(lt_names) = VALUE string_table( ( `completionDate` ) ( `validationDate` ) ( `creationDate` )
                                         ( `lastModificationDate` ) ( `appointmentDate` ) ( `schedulingDate` )
                                         ( `lifecycleTransitionDate` ) ( `COMPLETED` ) ( `VALIDATED` ) ).
    out->write( |--- searchEvents per date type, { lv_from } to { lv_to } ---| ).
    LOOP AT lt_names INTO DATA(lv_name).
      out->write( |{ lv_name }: { lo_api->probe_search( iv_date_name = lv_name iv_from = lv_from iv_to = lv_to ) }| ).
    ENDLOOP.

    " 2) Is a large period the problem?
    TYPES tt_days TYPE STANDARD TABLE OF i WITH EMPTY KEY.
    DATA(lt_days) = VALUE tt_days( ( 30 ) ( 365 ) ).
    LOOP AT lt_days INTO DATA(lv_days).
      DATA(lv_long) = /cia/cprx_cl_mapper=>to_iso( utclong_add( val = lv_now days = 0 - lv_days ) ).
      out->write( |creationDate over { lv_days } days: { lo_api->probe_search( iv_date_name = `creationDate` iv_from = lv_long iv_to = lv_to ) }| ).
    ENDLOOP.

    IF lc_code IS INITIAL.
      out->write( 'For raw data of an event, enter LC_CODE (Praxedo code) and run again.' ).
      RETURN.
    ENDIF.

    TRY.
        out->write( |--- getEvents { lc_code } (raw) ---| ).
        out->write( lo_api->get_event_raw( lc_code ) ).
        out->write( |--- Activities { lc_code } (raw) ---| ).
        out->write( lo_api->get_activities_raw( lc_code ) ).

        DATA(ls_order) = lo_api->/cia/cprx_if_praxedo_api~get_order( lc_code ).
        out->write( |--- Mapping ---| ).
        out->write( |Code { ls_order-id }, Status { ls_order-status }, UUID { ls_order-uuid }| ).
        out->write( |Service order { ls_order-service_order } / { ls_order-service_order_item }, completed { /cia/cprx_cl_mapper=>iso_to_display( ls_order-completed_at ) }| ).
        out->write( |{ lines( ls_order-times ) } time(s), { lines( ls_order-materials ) } material(s)| ).
        out->write( ls_order-times ).
        out->write( ls_order-materials ).
      CATCH /cia/cprx_cx_error INTO DATA(lx_error).
        out->write( |ERROR: { lx_error->get_text( ) }| ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
