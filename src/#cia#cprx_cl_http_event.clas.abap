CLASS /cia/cprx_cl_http_event DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_http_service_extension.
  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_data,
        serviceorder TYPE string,
      END OF ty_data,
      BEGIN OF ty_event,
        id   TYPE string,
        type TYPE string,
        data TYPE ty_data,
      END OF ty_event.
ENDCLASS.

CLASS /cia/cprx_cl_http_event IMPLEMENTATION.

  METHOD if_http_service_extension~handle_request.
    DATA ls_event TYPE ty_event.

    " Webhook validation / health check (Event Mesh may send OPTIONS)
    DATA(lv_method) = request->get_method( ).
    IF lv_method = 'OPTIONS' OR lv_method = 'GET'.
      response->set_header_field( i_name = 'WebHook-Allowed-Origin' i_value = '*' ).
      response->set_status( i_code = 200 i_reason = 'OK' ).
      RETURN.
    ENDIF.

    /ui2/cl_json=>deserialize( EXPORTING json = request->get_text( ) CHANGING data = ls_event ).

    " accept only creation and change of service orders; the subscription may be broader
    " (e.g. sap/s4/beh/serviceorder/v1/ServiceOrder/*), other events are acknowledged
    DATA(lv_type) = to_lower( ls_event-type ).
    IF lv_type IS NOT INITIAL
       AND ( lv_type NS 'serviceorder' OR ( lv_type NS '.created.' AND lv_type NS '.changed.' ) ).
      response->set_status( i_code = 202 i_reason = 'Ignored' ).
      RETURN.
    ENDIF.

    IF ls_event-data-serviceorder IS INITIAL.
      response->set_status( i_code = 400 i_reason = 'ServiceOrder missing' ).
      RETURN.
    ENDIF.

    " Decouple: queue entry + bgPF, return 202 immediately
    /cia/cprx_cl_queue=>enqueue( VALUE #( ( object_type = /cia/cprx_if_constants=>object_type-service_order
                                            operation   = /cia/cprx_if_constants=>operation-upsert
                                            object_key  = ls_event-data-serviceorder ) ) ).
    COMMIT WORK.

    response->set_status( i_code = 202 i_reason = 'Accepted' ).
  ENDMETHOD.

ENDCLASS.
