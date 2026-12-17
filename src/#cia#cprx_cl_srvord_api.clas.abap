CLASS /cia/cprx_cl_srvord_api DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES /cia/cprx_if_srvord_api.

    CONSTANTS c_comm_scenario TYPE c LENGTH 30 VALUE '/CIA/CPRX_CS_S4_LOOPBACK'.
    CONSTANTS c_service_id    TYPE c LENGTH 40 VALUE '/CIA/CPRX_OS_S4_LOOPBACK_REST'.

    CLASS-METHODS parse_v2_date
      IMPORTING iv_value        TYPE string
      RETURNING VALUE(rv_value) TYPE utclong.

    CLASS-METHODS to_v2_date
      IMPORTING iv_value        TYPE utclong
      RETURNING VALUE(rv_value) TYPE string.

    "! JSON for a new service order item (POST A_ServiceOrder(...)/to_Item)
    CLASS-METHODS build_order_item_json
      IMPORTING iv_service_order TYPE char10
                is_item          TYPE /cia/cprx_if_srvord_api=>ty_item
      RETURNING VALUE(rv_json)   TYPE string.

    "! JSON of the service confirmation (deep insert incl. items and custom fields)
    CLASS-METHODS build_confirmation_json
      IMPORTING is_confirmation TYPE /cia/cprx_if_srvord_api=>ty_confirmation
      RETURNING VALUE(rv_json)  TYPE string.

    "! Custom fields as ,"Name":Value
    CLASS-METHODS json_fields
      IMPORTING it_fields      TYPE /cia/cprx_if_srvord_api=>tt_json_field
      RETURNING VALUE(rv_json) TYPE string.

    "! Readable error text from an OData V2 error response: the business messages
    "! from innererror/errordetails, otherwise error/message, otherwise the beginning of the response
    CLASS-METHODS odata_error_text
      IMPORTING iv_response    TYPE string
      RETURNING VALUE(rv_text) TYPE string.

  PRIVATE SECTION.
    " ---- OData V2 structures (field names = JSON names, case-insensitive)
    " NOTE: verify field/navigation names against the EDMX in the Business
    "          verify in the Accelerator Hub (see verification list).
    TYPES:
      BEGIN OF ty_v2_item,
        serviceorderitem              TYPE string,
        product                       TYPE string,
        serviceorderitemdescription   TYPE string,
        serviceorderitemcategory      TYPE string,
        quantity                      TYPE string,
        quantityunit                  TYPE string,
        requestedservicestartdatetime TYPE string,
        requestedserviceenddatetime   TYPE string,
      END OF ty_v2_item,
      BEGIN OF ty_v2_items,
        results TYPE STANDARD TABLE OF ty_v2_item WITH EMPTY KEY,
      END OF ty_v2_items,
      BEGIN OF ty_v2_refobj,
        servicereferenceequipment    TYPE string,
        servicerefobjectismainobject TYPE abap_bool,
      END OF ty_v2_refobj,
      BEGIN OF ty_v2_refobjs,
        results TYPE STANDARD TABLE OF ty_v2_refobj WITH EMPTY KEY,
      END OF ty_v2_refobjs,
      BEGIN OF ty_v2_so,
        serviceorder                  TYPE string,
        serviceordertype              TYPE string,
        serviceorderdescription       TYPE string,
        soldtoparty                   TYPE string,
        shiptoparty                   TYPE string,
        requestedservicestartdatetime TYPE string,
        requestedserviceenddatetime   TYPE string,
        serviceorderisreleased        TYPE string,
        salesorganization             TYPE string,
        distributionchannel           TYPE string,
        to_item                       TYPE ty_v2_items,
        to_referenceobject            TYPE ty_v2_refobjs,
      END OF ty_v2_so,
      BEGIN OF ty_v2_so_resp,
        d TYPE ty_v2_so,
      END OF ty_v2_so_resp,
      BEGIN OF ty_v2_item_resp,
        d TYPE ty_v2_item,
      END OF ty_v2_item_resp,
      BEGIN OF ty_v2_so_id,
        serviceorder TYPE string,
      END OF ty_v2_so_id,
      BEGIN OF ty_v2_so_list,
        results TYPE STANDARD TABLE OF ty_v2_so_id WITH EMPTY KEY,
      END OF ty_v2_so_list,
      BEGIN OF ty_v2_so_list_resp,
        d TYPE ty_v2_so_list,
      END OF ty_v2_so_list_resp,
      BEGIN OF ty_v2_conf,
        serviceconfirmation TYPE string,
      END OF ty_v2_conf,
      BEGIN OF ty_v2_conf_resp,
        d TYPE ty_v2_conf,
      END OF ty_v2_conf_resp,
      BEGIN OF ty_v2_attachment,
        filename TYPE string,
      END OF ty_v2_attachment,
      BEGIN OF ty_v2_attachment_list,
        results TYPE STANDARD TABLE OF ty_v2_attachment WITH EMPTY KEY,
      END OF ty_v2_attachment_list,
      BEGIN OF ty_v2_attachment_resp,
        d TYPE ty_v2_attachment_list,
      END OF ty_v2_attachment_resp.

    METHODS get_client
      RETURNING VALUE(ro_client) TYPE REF TO if_web_http_client
      RAISING   /cia/cprx_cx_error.

    METHODS get
      IMPORTING iv_path        TYPE string
      RETURNING VALUE(rv_json) TYPE string
      RAISING   /cia/cprx_cx_error.

    CLASS-METHODS json_escape
      IMPORTING iv_value        TYPE csequence
      RETURNING VALUE(rv_value) TYPE string.
ENDCLASS.

CLASS /cia/cprx_cl_srvord_api IMPLEMENTATION.

  METHOD /cia/cprx_if_srvord_api~get_service_order.
    DATA ls_resp TYPE ty_v2_so_resp.

    DATA(lv_base) = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-so_api_path ).
    DATA(lv_json) = get( |{ lv_base }/A_ServiceOrder('{ iv_service_order }')?$expand=to_Item,to_ReferenceObject&$format=json| ).

    /ui2/cl_json=>deserialize( EXPORTING json = lv_json CHANGING data = ls_resp ).
    IF ls_resp-d-serviceorder IS INITIAL.
      /cia/cprx_cx_error=>raise( iv_text = |Service order { iv_service_order } not found| iv_permanent = abap_true ).
    ENDIF.

    rs_service_order = VALUE #( service_order = ls_resp-d-serviceorder
                                order_type    = ls_resp-d-serviceordertype
                                description   = ls_resp-d-serviceorderdescription
                                sold_to_party = ls_resp-d-soldtoparty
                                ship_to_party = ls_resp-d-shiptoparty
                                planned_start = parse_v2_date( ls_resp-d-requestedservicestartdatetime )
                                planned_end   = parse_v2_date( ls_resp-d-requestedserviceenddatetime )
                                is_released   = xsdbool( ls_resp-d-serviceorderisreleased = 'X'
                                                      OR to_lower( ls_resp-d-serviceorderisreleased ) = `true` )
                                sales_org     = ls_resp-d-salesorganization
                                distr_channel = ls_resp-d-distributionchannel ).

    " Main reference object = equipment
    LOOP AT ls_resp-d-to_referenceobject-results INTO DATA(ls_ref) WHERE servicereferenceequipment IS NOT INITIAL.
      rs_service_order-equipment = ls_ref-servicereferenceequipment.
      IF ls_ref-servicerefobjectismainobject = abap_true.
        EXIT.
      ENDIF.
    ENDLOOP.

    LOOP AT ls_resp-d-to_item-results INTO DATA(ls_item).
      DATA(lv_qty) = CONV decfloat34( 0 ).
      TRY.
          lv_qty = CONV decfloat34( ls_item-quantity ).
        CATCH cx_sy_conversion_error ##NO_HANDLER.
      ENDTRY.
      APPEND VALUE #( service_order_item = ls_item-serviceorderitem
                      product            = ls_item-product
                      description        = ls_item-serviceorderitemdescription
                      item_category      = ls_item-serviceorderitemcategory
                      quantity           = lv_qty
                      unit               = ls_item-quantityunit
                      planned_start      = parse_v2_date( ls_item-requestedservicestartdatetime )
                      planned_end        = parse_v2_date( ls_item-requestedserviceenddatetime ) )
             TO rs_service_order-items.
    ENDLOOP.
  ENDMETHOD.

  METHOD /cia/cprx_if_srvord_api~get_changed_service_orders.
    DATA ls_resp TYPE ty_v2_so_list_resp.

    DATA(lv_base)  = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-so_api_path ).
    " Field name of the change timestamp configurable (check EDMX)
    DATA(lv_field) = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-so_changed_field ).
    DATA(lv_iso)   = substring( val = |{ iv_since TIMESTAMP = ISO }| len = 19 ).

    DATA(lv_json) = get( |{ lv_base }/A_ServiceOrder?$select=ServiceOrder| &&
                         |&$filter={ lv_field }%20gt%20datetimeoffset'{ lv_iso }Z'| &&
                         |&$top=5000&$format=json| ).

    /ui2/cl_json=>deserialize( EXPORTING json = lv_json CHANGING data = ls_resp ).
    rt_ids = VALUE #( FOR r IN ls_resp-d-results ( CONV #( r-serviceorder ) ) ).
  ENDMETHOD.

  METHOD odata_error_text.
    TYPES: BEGIN OF ty_detail,
             code     TYPE string,
             message  TYPE string,
             severity TYPE string,
           END OF ty_detail,
           BEGIN OF ty_message,
             value TYPE string,
           END OF ty_message,
           BEGIN OF ty_inner,
             errordetails TYPE STANDARD TABLE OF ty_detail WITH EMPTY KEY,
           END OF ty_inner,
           BEGIN OF ty_error,
             code       TYPE string,
             message    TYPE ty_message,
             innererror TYPE ty_inner,
           END OF ty_error,
           BEGIN OF ty_body,
             error TYPE ty_error,
           END OF ty_body.
    DATA ls_body TYPE ty_body.
    DATA lt_text TYPE string_table.

    TRY.
        /ui2/cl_json=>deserialize( EXPORTING json = iv_response CHANGING data = ls_body ).
      CATCH cx_root.
        CLEAR ls_body.
    ENDTRY.

    " Business messages (errors first), without the technical summary message of the gateway
    LOOP AT ls_body-error-innererror-errordetails INTO DATA(ls_detail)
         WHERE message IS NOT INITIAL AND code NP '/IWBEP/*'.
      IF to_lower( ls_detail-severity ) = `error` AND NOT line_exists( lt_text[ table_line = ls_detail-message ] ).
        INSERT ls_detail-message INTO lt_text INDEX 1.
      ELSEIF NOT line_exists( lt_text[ table_line = ls_detail-message ] ).
        APPEND ls_detail-message TO lt_text.
      ENDIF.
    ENDLOOP.
    IF lt_text IS INITIAL AND ls_body-error-message-value IS NOT INITIAL AND ls_body-error-message-value <> `MESSAGE`.
      APPEND ls_body-error-message-value TO lt_text.
    ENDIF.

    IF lt_text IS NOT INITIAL.
      rv_text = concat_lines_of( table = lt_text sep = ` | ` ).
    ELSE.
      rv_text = substring( val = iv_response len = nmin( val1 = strlen( iv_response ) val2 = 160 ) ).
    ENDIF.
  ENDMETHOD.

  METHOD /cia/cprx_if_srvord_api~create_confirmation.
    DATA ls_resp TYPE ty_v2_conf_resp.
    DATA(lv_base) = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-conf_api_path ).
    DATA(lo_client) = get_client( ).

    TRY.
        " 1) Get CSRF token
        DATA(lo_request) = lo_client->get_http_request( ).
        lo_request->set_uri_path( i_uri_path = |{ lv_base }/| ).
        lo_request->set_header_field( i_name = 'x-csrf-token' i_value = 'fetch' ).
        DATA(lo_response) = lo_client->execute( if_web_http_client=>get ).
        DATA(lv_token)    = lo_response->get_header_field( 'x-csrf-token' ).
        DATA(lt_cookies)  = lo_response->get_cookies( ).

        " 2) Deep insert service confirmation incl. items
        lo_request->set_uri_path( i_uri_path = |{ lv_base }/A_ServiceConfirmation| ).
        lo_request->set_header_field( i_name = 'x-csrf-token' i_value = lv_token ).
        lo_request->set_header_field( i_name = 'Content-Type' i_value = 'application/json' ).
        lo_request->set_header_field( i_name = 'Accept'       i_value = 'application/json' ).
        LOOP AT lt_cookies INTO DATA(ls_cookie).
          lo_request->set_cookie( i_name = ls_cookie-name i_value = ls_cookie-value ).
        ENDLOOP.
        lo_request->set_text( build_confirmation_json( is_confirmation ) ).

        lo_response = lo_client->execute( if_web_http_client=>post ).
        DATA(ls_status) = lo_response->get_status( ).
        DATA(lv_json)   = lo_response->get_text( ).
        lo_client->close( ).

        IF ls_status-code <> 201 AND ls_status-code <> 200.
          /cia/cprx_cx_error=>raise(
            iv_text      = |Service confirmation (HTTP { ls_status-code }): { odata_error_text( lv_json ) }|
            iv_permanent = /cia/cprx_cx_error=>is_permanent_http( ls_status-code ) ).
        ENDIF.

      CATCH cx_web_http_client_error cx_web_message_error INTO DATA(lx_http).
        /cia/cprx_cx_error=>raise( iv_text = 'Service confirmation: HTTP error' ix_previous = lx_http ).
    ENDTRY.

    /ui2/cl_json=>deserialize( EXPORTING json = lv_json CHANGING data = ls_resp ).
    rv_confirmation = ls_resp-d-serviceconfirmation.
  ENDMETHOD.

  METHOD /cia/cprx_if_srvord_api~add_order_item.
    DATA ls_resp TYPE ty_v2_item_resp.
    DATA(lv_path)   = |{ /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-so_api_path ) }| &&
                      |/A_ServiceOrder('{ iv_service_order }')|.
    DATA(lo_client) = get_client( ).

    TRY.
        " 1) Get CSRF token and ETag of the order. Without $select/$format: the options would stay
        "    would otherwise stick to the request, and the POST would be rejected with 400
        DATA(lo_request) = lo_client->get_http_request( ).
        lo_request->set_uri_path( i_uri_path = lv_path ).
        lo_request->set_header_field( i_name = 'x-csrf-token' i_value = 'fetch' ).
        lo_request->set_header_field( i_name = 'Accept'       i_value = 'application/json' ).
        DATA(lo_response) = lo_client->execute( if_web_http_client=>get ).
        DATA(lv_token)    = lo_response->get_header_field( 'x-csrf-token' ).
        DATA(lv_etag)     = lo_response->get_header_field( 'etag' ).
        DATA(lt_cookies)  = lo_response->get_cookies( ).

        " 2) Create item; if the service requires a precondition (428), retry with ETag
        lo_request->set_uri_path( i_uri_path = |{ lv_path }/to_Item| ).
        lo_request->set_header_field( i_name = 'x-csrf-token' i_value = lv_token ).
        lo_request->set_header_field( i_name = 'Content-Type' i_value = 'application/json' ).
        LOOP AT lt_cookies INTO DATA(ls_cookie).
          lo_request->set_cookie( i_name = ls_cookie-name i_value = ls_cookie-value ).
        ENDLOOP.
        lo_request->set_text( build_order_item_json( iv_service_order = iv_service_order is_item = is_item ) ).

        lo_response = lo_client->execute( if_web_http_client=>post ).
        DATA(ls_status) = lo_response->get_status( ).
        IF ls_status-code = 428 AND lv_etag IS NOT INITIAL.
          lo_request->set_header_field( i_name = 'If-Match' i_value = lv_etag ).
          lo_response = lo_client->execute( if_web_http_client=>post ).
          ls_status   = lo_response->get_status( ).
        ENDIF.
        DATA(lv_json) = lo_response->get_text( ).
        lo_client->close( ).

        IF ls_status-code <> 201 AND ls_status-code <> 200.
          /cia/cprx_cx_error=>raise(
            iv_text      = |Order item { condense( CONV string( is_item-product ) ) } (HTTP { ls_status-code }): | &&
                           |{ odata_error_text( lv_json ) }|
            iv_permanent = /cia/cprx_cx_error=>is_permanent_http( ls_status-code ) ).
        ENDIF.

      CATCH cx_web_http_client_error cx_web_message_error INTO DATA(lx_http).
        /cia/cprx_cx_error=>raise( iv_text = 'Create order item: HTTP error' ix_previous = lx_http ).
    ENDTRY.

    /ui2/cl_json=>deserialize( EXPORTING json = lv_json CHANGING data = ls_resp ).
    rv_item = condense( ls_resp-d-serviceorderitem ).
    IF rv_item IS INITIAL.
      /cia/cprx_cx_error=>raise( iv_text      = |Order item { condense( CONV string( is_item-product ) ) }: no item number received|
                                 iv_permanent = abap_true ).
    ENDIF.
  ENDMETHOD.

  METHOD build_order_item_json.
    rv_json = |\{"ServiceOrder":"{ iv_service_order }"| &&
              |,"Product":"{ escape( val = condense( CONV string( is_item-product ) ) format = cl_abap_format=>e_json_string ) }"| &&
              |,"Quantity":"{ is_item-quantity NUMBER = RAW }"| &&
              |,"QuantityUnit":"{ escape( val = condense( is_item-unit ) format = cl_abap_format=>e_json_string ) }"| &&
              COND string( WHEN is_item-item_category IS NOT INITIAL
                           THEN |,"ServiceOrderItemCategory":"{ is_item-item_category }"| ) &&
              |\}|.
  ENDMETHOD.

  METHOD /cia/cprx_if_srvord_api~has_attachment.
    DATA ls_resp TYPE ty_v2_attachment_resp.
    DATA(lv_base) = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-attach_api_path ).
    DATA(lv_type) = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-attach_object_type ).

    DATA(lv_json) = get( |{ lv_base }/GetAllOriginals?BusinessObjectTypeName='{ lv_type }'| &&
                         |&LinkedSAPObjectKey='{ iv_service_order }'&$format=json| ).
    /ui2/cl_json=>deserialize( EXPORTING json = lv_json CHANGING data = ls_resp ).
    rv_exists = xsdbool( line_exists( ls_resp-d-results[ filename = iv_file_name ] ) ).
  ENDMETHOD.

  METHOD /cia/cprx_if_srvord_api~add_attachment.
    DATA(lv_base)   = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-attach_api_path ).
    DATA(lv_type)   = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-attach_object_type ).
    DATA(lo_client) = get_client( ).

    TRY.
        " 1) Get CSRF token
        DATA(lo_request) = lo_client->get_http_request( ).
        lo_request->set_uri_path( i_uri_path = |{ lv_base }/| ).
        lo_request->set_header_field( i_name = 'x-csrf-token' i_value = 'fetch' ).
        DATA(lo_response) = lo_client->execute( if_web_http_client=>get ).
        DATA(lv_token)    = lo_response->get_header_field( 'x-csrf-token' ).
        DATA(lt_cookies)  = lo_response->get_cookies( ).

        " 2) Upload: Slug = file name, object via header
        lo_request->set_uri_path( i_uri_path = |{ lv_base }/AttachmentContentSet| ).
        lo_request->set_header_field( i_name = 'x-csrf-token'           i_value = lv_token ).
        lo_request->set_header_field( i_name = 'Slug'                   i_value = escape( val = iv_file_name format = cl_abap_format=>e_url_full ) ).
        lo_request->set_header_field( i_name = 'BusinessObjectTypeName' i_value = lv_type ).
        lo_request->set_header_field( i_name = 'LinkedSAPObjectKey'     i_value = CONV #( iv_service_order ) ).
        lo_request->set_header_field( i_name = 'Content-Type'           i_value = iv_mime_type ).
        lo_request->set_header_field( i_name = 'Accept'                 i_value = 'application/json' ).
        LOOP AT lt_cookies INTO DATA(ls_cookie).
          lo_request->set_cookie( i_name = ls_cookie-name i_value = ls_cookie-value ).
        ENDLOOP.
        lo_request->set_binary( iv_content ).

        lo_response = lo_client->execute( if_web_http_client=>post ).
        DATA(ls_status) = lo_response->get_status( ).
        DATA(lv_text)   = lo_response->get_text( ).
        lo_client->close( ).

        IF ls_status-code <> 201 AND ls_status-code <> 200.
          /cia/cprx_cx_error=>raise(
            iv_text      = |Attachment { iv_file_name } (HTTP { ls_status-code }): { odata_error_text( lv_text ) }|
            iv_permanent = /cia/cprx_cx_error=>is_permanent_http( ls_status-code ) ).
        ENDIF.

      CATCH cx_web_http_client_error cx_web_message_error INTO DATA(lx_http).
        /cia/cprx_cx_error=>raise( iv_text = |Attachment { iv_file_name }: HTTP error| ix_previous = lx_http ).
    ENDTRY.
  ENDMETHOD.

  METHOD /cia/cprx_if_srvord_api~ping.
    get( |{ /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-so_api_path ) }/A_ServiceOrder?$top=1&$select=ServiceOrder&$format=json| ).
    get( |{ /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-conf_api_path ) }/A_ServiceConfirmation?$top=1&$select=ServiceConfirmation&$format=json| ).
  ENDMETHOD.

  METHOD build_confirmation_json.
    DATA(lv_type)      = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-conf_type ).
    " Optional: complete the confirmation directly (check the field name in the EDMX,
    " e.g. 'ServiceConfirmationIsCompleted'); empty = do not send
    DATA(lv_completed) = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-conf_completed_field ).

    DATA(lv_items) = REDUCE string(
      INIT s = `` sep = ``
      FOR i IN is_confirmation-items
      NEXT s = s && sep &&
               |\{"ReferenceServiceOrder":"{ is_confirmation-service_order }"| &&
               COND string( WHEN i-service_order_item IS NOT INITIAL
                            THEN |,"ReferenceServiceOrderItem":"{ i-service_order_item }"| ) &&
               |,"Product":"{ json_escape( i-product ) }"| &&
               |,"Quantity":"{ i-quantity NUMBER = RAW }"| &&
               |,"QuantityUnit":"{ json_escape( i-unit ) }"| &&
               COND string( WHEN i-item_category IS NOT INITIAL
                            THEN |,"ServiceConfirmationItemCategory":"{ i-item_category }"| ) &&
               COND string( WHEN i-employee IS NOT INITIAL
                            THEN |,"ExecutingServiceEmployee":"{ i-employee }"| ) &&
               COND string( WHEN i-start_at IS NOT INITIAL
                            THEN |,"ActualServiceStartDateTime":"{ to_v2_date( i-start_at ) }"| ) &&
               COND string( WHEN i-end_at IS NOT INITIAL
                            THEN |,"ActualServiceEndDateTime":"{ to_v2_date( i-end_at ) }"| ) &&
               json_fields( i-custom_fields ) &&
               |\}|
           sep = `,` ).

    rv_json = |\{"ServiceConfirmationType":"{ lv_type }"| &&
              |,"ServiceConfirmationDescription":"{ json_escape( is_confirmation-description ) }"| &&
              |,"ReferenceServiceOrder":"{ is_confirmation-service_order }"| &&
              |,"SoldToParty":"{ is_confirmation-sold_to_party }"| &&
              COND string( WHEN lv_completed IS NOT INITIAL THEN |,"{ lv_completed }":true| ) &&
              json_fields( is_confirmation-custom_fields ) &&
              |,"to_Item":[{ lv_items }]\}|.
  ENDMETHOD.

  METHOD json_fields.
    LOOP AT it_fields INTO DATA(ls_field) WHERE name IS NOT INITIAL.
      rv_json = rv_json && |,"{ json_escape( ls_field-name ) }":| &&
                COND string( WHEN ls_field-raw = abap_true AND ls_field-value IS NOT INITIAL THEN ls_field-value
                             WHEN ls_field-raw = abap_true THEN `null`
                             ELSE |"{ json_escape( ls_field-value ) }"| ).
    ENDLOOP.
  ENDMETHOD.

  METHOD get.
    DATA(lo_client) = get_client( ).
    TRY.
        DATA(lo_request) = lo_client->get_http_request( ).
        lo_request->set_uri_path( i_uri_path = iv_path ).
        lo_request->set_header_field( i_name = 'Accept' i_value = 'application/json' ).
        DATA(lo_response) = lo_client->execute( if_web_http_client=>get ).
        DATA(ls_status)   = lo_response->get_status( ).
        rv_json           = lo_response->get_text( ).
        lo_client->close( ).
      CATCH cx_web_http_client_error cx_web_message_error INTO DATA(lx_http).
        /cia/cprx_cx_error=>raise( iv_text = |GET { iv_path } failed| ix_previous = lx_http ).
    ENDTRY.
    IF ls_status-code >= 300.
      /cia/cprx_cx_error=>raise(
        iv_text      = |SAP-API (HTTP { ls_status-code }): { odata_error_text( rv_json ) }|
        iv_permanent = /cia/cprx_cx_error=>is_permanent_http( ls_status-code ) ).
    ENDIF.
  ENDMETHOD.

  METHOD get_client.
    TRY.
        DATA(lo_destination) = cl_http_destination_provider=>create_by_comm_arrangement(
                                 comm_scenario = CONV #( c_comm_scenario )
                                 service_id    = CONV #( c_service_id ) ).
        ro_client = cl_web_http_client_manager=>create_by_http_destination( lo_destination ).
      CATCH cx_http_dest_provider_error cx_web_http_client_error INTO DATA(lx_dest).
        /cia/cprx_cx_error=>raise( iv_text = 'Loopback destination not available' ix_previous = lx_dest ).
    ENDTRY.
  ENDMETHOD.

  METHOD parse_v2_date.
    " V2: /Date(1700000000000)/ or /Date(1700000000000+0000)/ ; V4/ISO: 2026-11-23T10:15:00Z
    CHECK iv_value IS NOT INITIAL.
    TRY.
        FIND PCRE '/Date\((-?\d+)' IN iv_value SUBMATCHES DATA(lv_ms).
        IF sy-subrc = 0.
          rv_value = utclong_add( val     = CONV utclong( '1970-01-01T00:00:00' )
                                  seconds = CONV decfloat34( lv_ms ) / 1000 ).
        ELSEIF strlen( iv_value ) >= 19.
          rv_value = CONV utclong( substring( val = iv_value len = 19 ) ).
        ENDIF.
      CATCH cx_root.
        CLEAR rv_value.
    ENDTRY.
  ENDMETHOD.

  METHOD to_v2_date.
    CHECK iv_value IS NOT INITIAL.
    DATA(lv_ms) = CONV int8( utclong_diff( high = iv_value
                                           low  = CONV utclong( '1970-01-01T00:00:00' ) ) * 1000 ).
    rv_value = |/Date({ lv_ms })/|.
  ENDMETHOD.

  METHOD json_escape.
    rv_value = escape( val = iv_value format = cl_abap_format=>e_json_string ).
  ENDMETHOD.

ENDCLASS.
