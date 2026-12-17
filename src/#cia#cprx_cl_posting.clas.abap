CLASS /cia/cprx_cl_posting DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES:
      tt_time     TYPE TABLE FOR READ RESULT /cia/cprx_r_order\\OrderTime,
      tt_material TYPE TABLE FOR READ RESULT /cia/cprx_r_order\\OrderMaterial.
    TYPES ty_order TYPE STRUCTURE FOR READ RESULT /cia/cprx_r_order\\Order.

    METHODS constructor
      IMPORTING io_srvord TYPE REF TO /cia/cprx_if_srvord_api OPTIONAL.

    METHODS post_order
      IMPORTING iv_order_uuid TYPE sysuuid_x16
      RAISING   /cia/cprx_cx_error.

    "! AUTO_ADD_PARTS = X: create missing material as a spare part item in the service order
    CLASS-METHODS auto_add_parts
      RETURNING VALUE(rv_result) TYPE abap_bool.

    "! Job: post all received events (status RECEIVED)
    METHODS post_all_received
      IMPORTING io_log          TYPE REF TO /cia/cprx_cl_log
                iv_max          TYPE i DEFAULT 500
      RETURNING VALUE(rv_count) TYPE i.

    "! Pure mapping event -> service confirmation (without DB/HTTP, testable)
    "! Only unposted lines; times -> service, material -> material.
    METHODS build_confirmation
      IMPORTING is_order               TYPE ty_order
                it_time                TYPE tt_time
                it_material            TYPE tt_material
                iv_itemcat_time        TYPE csequence OPTIONAL
                iv_itemcat_material    TYPE csequence OPTIONAL
                iv_default_product     TYPE csequence OPTIONAL
                iv_time_unit           TYPE csequence OPTIONAL
                iv_default_employee    TYPE csequence OPTIONAL
                it_employee_map        TYPE /cia/cprx_cl_config=>tt_default OPTIONAL
                it_so_items            TYPE /cia/cprx_if_srvord_api=>tt_item OPTIONAL
      RETURNING VALUE(rs_confirmation) TYPE /cia/cprx_if_srvord_api=>ty_confirmation.

  PRIVATE SECTION.
    DATA mo_srvord TYPE REF TO /cia/cprx_if_srvord_api.

    METHODS set_result
      IMPORTING iv_order_uuid   TYPE sysuuid_x16
                iv_status       TYPE c
                iv_confirmation TYPE char10 OPTIONAL
                iv_message      TYPE string OPTIONAL
      RETURNING VALUE(rv_ok)    TYPE abap_bool.

    METHODS persist_fallback
      IMPORTING iv_order_uuid   TYPE sysuuid_x16
                iv_confirmation TYPE char10.
ENDCLASS.

CLASS /cia/cprx_cl_posting IMPLEMENTATION.

  METHOD constructor.
    mo_srvord = COND #( WHEN io_srvord IS BOUND THEN io_srvord ELSE NEW /cia/cprx_cl_srvord_api( ) ).
  ENDMETHOD.

  METHOD auto_add_parts.
    rv_result = xsdbool( to_upper( condense( /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-auto_add_parts ) ) ) = `X` ).
  ENDMETHOD.

  METHOD post_order.
    DATA(st) = /cia/cprx_if_constants=>order_status.

    " 1) Lock before every posting (prevents posting while a draft is open)
    SET LOCKS OF /cia/cprx_r_order
      ENTITY Order FROM VALUE #( ( OrderUUID = iv_order_uuid ) )
      FAILED DATA(ls_lock_failed).
    IF ls_lock_failed IS NOT INITIAL.
      ROLLBACK ENTITIES.
      /cia/cprx_cx_error=>raise( |Event { iv_order_uuid } locked (draft/other user) – will be retried| ).
    ENDIF.

    READ ENTITIES OF /cia/cprx_r_order
      ENTITY Order ALL FIELDS WITH VALUE #( ( OrderUUID = iv_order_uuid ) ) RESULT DATA(lt_order)
      ENTITY Order BY \_Time     ALL FIELDS WITH VALUE #( ( OrderUUID = iv_order_uuid ) ) RESULT DATA(lt_time)
      ENTITY Order BY \_Material ALL FIELDS WITH VALUE #( ( OrderUUID = iv_order_uuid ) ) RESULT DATA(lt_material).

    IF lt_order IS INITIAL.
      ROLLBACK ENTITIES.
      /cia/cprx_cx_error=>raise( iv_text = |Event { iv_order_uuid } not found| iv_permanent = abap_true ).
    ENDIF.
    DATA(ls_order) = lt_order[ 1 ].

    IF ls_order-Status <> st-received AND ls_order-Status <> st-error AND ls_order-Status <> st-in_process.
      ROLLBACK ENTITIES.
      /cia/cprx_cx_error=>raise( iv_text      = |Event { ls_order-ServiceOrder }/{ ls_order-ServiceOrderItem } cannot be posted (status { ls_order-Status })|
                                 iv_permanent = abap_true ).
    ENDIF.

    " 2) Confirmation already exists -> only update the status
    IF ls_order-ServiceConfirmation IS NOT INITIAL.
      set_result( iv_order_uuid = iv_order_uuid iv_status = st-processed iv_confirmation = ls_order-ServiceConfirmation ).
      RETURN.
    ENDIF.

    " Service product for times without product: DEFAULT_SRV_PRODUCT, otherwise the
    " Product of the service order item the event refers to
    " Unit for times: CONF_TIME_UNIT, otherwise that of the order item (format as in the API)
    DATA(lv_default_product) = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-default_srv_product ).
    DATA(lv_time_unit)       = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-conf_time_unit ).
    " Confirm times only on a service item (MAIN_ITEM_CATS): SAP takes over the category
    " of the confirmation item from the reference item (expense/spare part item -> error)
    DATA(lt_main_cats) = /cia/cprx_cl_config=>get_list( /cia/cprx_cl_config=>c_param-main_item_cats ).
    " Order items also for material: reference to the item with the same product
    IF line_exists( lt_time[ IsPosted = abap_false ] ) OR line_exists( lt_material[ IsPosted = abap_false ] ).
      TRY.
          DATA(ls_so)      = mo_srvord->get_service_order( ls_order-ServiceOrder ).
          DATA(ls_so_item) = VALUE #( ls_so-items[ service_order_item = ls_order-ServiceOrderItem ] OPTIONAL ).
        CATCH /cia/cprx_cx_error ##NO_HANDLER.
      ENDTRY.
    ENDIF.
    IF line_exists( lt_time[ IsPosted = abap_false ] ).
      IF ls_so_item IS NOT INITIAL AND lt_main_cats IS NOT INITIAL
         AND NOT line_exists( lt_main_cats[ table_line = CONV string( ls_so_item-item_category ) ] ).
        DATA(lv_cat_text) = |Times refer to item { ls_order-ServiceOrderItem } ({ ls_so_item-product }, | &&
                            |category { ls_so_item-item_category }), not a service item according to MAIN_ITEM_CATS|.
        set_result( iv_order_uuid = iv_order_uuid iv_status = st-error iv_message = lv_cat_text ).
        /cia/cprx_cx_error=>raise( iv_text = lv_cat_text iv_permanent = abap_true ).
      ENDIF.
      IF lv_default_product IS INITIAL.
        lv_default_product = condense( ls_so_item-product ).
      ENDIF.
      IF lv_time_unit IS INITIAL.
        lv_time_unit = ls_so_item-unit.
      ENDIF.
    ENDIF.

    " Executing employee: TECHNICIAN_MAP (Praxedo technician -> business partner), otherwise DEFAULT_SRV_EMPLOYEE
    DATA lt_employee_map TYPE /cia/cprx_cl_config=>tt_default.
    LOOP AT /cia/cprx_cl_config=>get_list( /cia/cprx_cl_config=>c_param-technician_map ) INTO DATA(lv_pair).
      SPLIT lv_pair AT '=' INTO DATA(lv_agent) DATA(lv_partner).
      APPEND VALUE #( param = condense( lv_agent ) value = condense( lv_partner ) ) TO lt_employee_map.
    ENDLOOP.

    DATA(ls_conf) = build_confirmation(
      is_order            = ls_order
      it_time             = lt_time
      it_material         = lt_material
      iv_itemcat_time     = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-conf_itemcat_time )
      iv_itemcat_material = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-conf_itemcat_mat )
      iv_default_product  = lv_default_product
      iv_time_unit        = lv_time_unit
      iv_default_employee = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-default_srv_employee )
      it_employee_map     = lt_employee_map
      it_so_items         = ls_so-items ).

    LOOP AT lt_material INTO DATA(ls_no_product) WHERE IsPosted = abap_false AND Product IS INITIAL.
      set_result( iv_order_uuid = iv_order_uuid iv_status = st-error
                  iv_message    = |Material without product (Praxedo line { ls_no_product-PraxedoLineId }, | &&
                                  |quantity { ls_no_product-Quantity } { ls_no_product-QuantityUnit })| ).
      /cia/cprx_cx_error=>raise( iv_text = 'Material without product' iv_permanent = abap_true ).
    ENDLOOP.

    " SAP confirms only items with a predecessor item in the service order. Material that is
    " missing there is created as a spare part item (AUTO_ADD_PARTS = X): so the unplanned
    " consumption visible in the order. One item per product with the sum of the quantities
    TYPES: BEGIN OF ty_part,
             product TYPE /cia/cprx_if_srvord_api=>ty_item-product,
             item    TYPE /cia/cprx_if_srvord_api=>ty_item-service_order_item,
             qty     TYPE decfloat34,
             unit    TYPE string,
           END OF ty_part.
    DATA lt_parts   TYPE SORTED TABLE OF ty_part WITH UNIQUE KEY product.
    DATA lv_missing TYPE string.
    DATA lv_added   TYPE string.
    LOOP AT ls_conf-items INTO DATA(ls_unplanned) WHERE service_order_item IS INITIAL.
      READ TABLE lt_parts ASSIGNING FIELD-SYMBOL(<ls_part>) WITH TABLE KEY product = ls_unplanned-product.
      IF sy-subrc = 0.
        <ls_part>-qty += ls_unplanned-quantity.
      ELSE.
        INSERT VALUE #( product = ls_unplanned-product qty = ls_unplanned-quantity unit = ls_unplanned-unit )
               INTO TABLE lt_parts.
      ENDIF.
    ENDLOOP.

    IF /cia/cprx_cl_posting=>auto_add_parts( ) = abap_true.
      DATA(lv_part_cat) = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-part_item_cat ).
      LOOP AT lt_parts ASSIGNING <ls_part>.
        DATA(lv_part_text) = |{ condense( CONV string( <ls_part>-product ) ) } ({ <ls_part>-qty NUMBER = USER } { <ls_part>-unit })|.
        TRY.
            <ls_part>-item = mo_srvord->add_order_item(
              iv_service_order = ls_order-ServiceOrder
              is_item          = VALUE #( product       = <ls_part>-product
                                          quantity      = <ls_part>-qty
                                          unit          = <ls_part>-unit
                                          item_category = CONV #( lv_part_cat ) ) ).
          CATCH /cia/cprx_cx_error INTO DATA(lx_add).
            DATA(lv_add_text) = |Spare part { lv_part_text } not created in the order: { lx_add->get_text( ) }|.
            set_result( iv_order_uuid = iv_order_uuid iv_status = st-error iv_message = lv_add_text ).
            RAISE EXCEPTION lx_add.
        ENDTRY.
        lv_added = |{ lv_added }{ COND string( WHEN lv_added IS NOT INITIAL THEN `, ` ) }| &&
                   |Pos. { condense( CONV string( <ls_part>-item ) ) } { lv_part_text }|.
      ENDLOOP.
      " Confirmation items refer to the new order items; the category comes from there
      LOOP AT ls_conf-items ASSIGNING FIELD-SYMBOL(<ls_conf_item>) WHERE service_order_item IS INITIAL.
        <ls_conf_item>-service_order_item = lt_parts[ product = <ls_conf_item>-product ]-item.
        CLEAR <ls_conf_item>-item_category.
      ENDLOOP.
    ELSE.
      LOOP AT lt_parts INTO DATA(ls_part).
        lv_missing = |{ lv_missing }{ COND string( WHEN lv_missing IS NOT INITIAL THEN `, ` ) }| &&
                     |{ condense( CONV string( ls_part-product ) ) } ({ ls_part-qty NUMBER = USER } { ls_part-unit })|.
      ENDLOOP.
    ENDIF.
    IF lv_missing IS NOT INITIAL.
      DATA(lv_missing_text) = |Material not in service order { ls_order-ServiceOrder }: { lv_missing }. | &&
                              |Add it as a spare part item (or set AUTO_ADD_PARTS = X), then post again|.
      set_result( iv_order_uuid = iv_order_uuid iv_status = st-error iv_message = lv_missing_text ).
      /cia/cprx_cx_error=>raise( iv_text = lv_missing_text iv_permanent = abap_true ).
    ENDIF.

    IF ls_conf-items IS INITIAL.
      set_result( iv_order_uuid = iv_order_uuid iv_status = st-error iv_message = `No times/materials to post` ).
      /cia/cprx_cx_error=>raise( iv_text = 'No times/materials to post' iv_permanent = abap_true ).
    ENDIF.
    IF line_exists( ls_conf-items[ product = '' ] ).
      set_result( iv_order_uuid = iv_order_uuid iv_status = st-error
                  iv_message    = |Time without service product: neither ACTIVITY_PRODUCTS nor DEFAULT_SRV_PRODUCT | &&
                                  |maintained, item { ls_order-ServiceOrderItem } without product| ).
      /cia/cprx_cx_error=>raise( iv_text = 'Time without service product' iv_permanent = abap_true ).
    ENDIF.

    " Extensions (area POSTING): enrich the confirmation, e.g. custom fields YY1_…
    DATA(ls_context) = VALUE /cia/cprx_if_extension=>ty_context( order_uuid         = iv_order_uuid
                                                                  praxedo_id         = ls_order-PraxedoId
                                                                  service_order      = ls_order-ServiceOrder
                                                                  service_order_item = ls_order-ServiceOrderItem
                                                                  sold_to_party      = ls_order-SoldToParty
                                                                  ship_to_party      = ls_order-ShipToParty
                                                                  equipment          = ls_order-Equipment ).
    DATA(lt_fields) = /cia/cprx_cl_extension=>read_fields( iv_order_uuid ).
    TRY.
        /cia/cprx_cl_extension=>before_posting( EXPORTING is_context      = ls_context
                                                          it_fields       = lt_fields
                                                CHANGING  cs_confirmation = ls_conf ).
      CATCH /cia/cprx_cx_error INTO DATA(lx_before).
        set_result( iv_order_uuid = iv_order_uuid iv_status = st-error iv_message = lx_before->get_text( ) ).
        RAISE EXCEPTION lx_before.
    ENDTRY.

    " 3) Post (the lock is held until the result is saved)
    TRY.
        DATA(lv_confirmation) = mo_srvord->create_confirmation( ls_conf ).
      CATCH /cia/cprx_cx_error INTO DATA(lx_error).
        set_result( iv_order_uuid = iv_order_uuid iv_status = st-error iv_message = lx_error->get_text( ) ).
        RAISE EXCEPTION lx_error.
    ENDTRY.

    DATA(lv_message) = COND string( WHEN lv_added IS NOT INITIAL
                                    THEN |Unplanned spare parts created in the order: { lv_added }| ).
    IF set_result( iv_order_uuid   = iv_order_uuid
                   iv_status       = st-processed
                   iv_confirmation = lv_confirmation
                   iv_message      = lv_message ) = abap_false.
      persist_fallback( iv_order_uuid = iv_order_uuid iv_confirmation = lv_confirmation ).
    ENDIF.

    " Follow-up processing of the extensions; the posting stays even if they fail
    ls_context-confirmation = lv_confirmation.
    TRY.
        /cia/cprx_cl_extension=>after_posting( is_context      = ls_context
                                               it_fields       = lt_fields
                                               is_confirmation = ls_conf ).
      CATCH /cia/cprx_cx_error INTO DATA(lx_after).
        set_result( iv_order_uuid   = iv_order_uuid
                    iv_status       = st-processed
                    iv_confirmation = lv_confirmation
                    iv_message      = condense( |{ lv_message } Posted, but { lx_after->get_text( ) }| ) ).
    ENDTRY.
  ENDMETHOD.

  METHOD build_confirmation.
    " Description of the service confirmation: at most 40 characters (API_SERVICE_CONFIRMATION_SRV)
    DATA(lv_description) = condense( |Praxedo { is_order-PraxedoId } { is_order-Description }| ).
    rs_confirmation = VALUE #( service_order = is_order-ServiceOrder
                               description   = substring( val = lv_description
                                                          len = nmin( val1 = strlen( lv_description ) val2 = 40 ) )
                               sold_to_party = is_order-SoldToParty ).

    " Times -> service items. Praxedo delivers hours; unit as in the
    " order item or CONF_TIME_UNIT (minutes are converted)
    LOOP AT it_time INTO DATA(ls_time) WHERE IsPosted = abap_false.
      DATA(lv_unit) = COND string( WHEN iv_time_unit IS NOT INITIAL THEN iv_time_unit
                                   ELSE /cia/cprx_cl_mapper=>external_unit( ls_time-DurationUnit ) ).
      DATA(lv_qty)  = /cia/cprx_cl_mapper=>convert_duration( iv_value = CONV #( ls_time-Duration )
                                                             iv_from  = ls_time-DurationUnit
                                                             iv_to    = lv_unit ).
      " SAP requires: end - start = quantity. The Praxedo duration is decisive (billing),
      " therefore end = start + duration
      DATA(lv_end) = ls_time-EndAt.
      DATA(lv_seconds) = /cia/cprx_cl_mapper=>duration_seconds( iv_value = lv_qty iv_unit = lv_unit ).
      IF ls_time-StartAt IS NOT INITIAL AND lv_seconds > 0.
        lv_end = utclong_add( val = ls_time-StartAt seconds = lv_seconds ).
      ENDIF.
      APPEND VALUE #( service_order_item = is_order-ServiceOrderItem
                      product            = COND #( WHEN ls_time-ServiceProduct IS NOT INITIAL
                                                   THEN ls_time-ServiceProduct ELSE iv_default_product )
                      item_category      = iv_itemcat_time
                      quantity           = lv_qty
                      unit               = lv_unit
                      employee           = VALUE #( it_employee_map[ param = ls_time-Technician ]-value
                                                    DEFAULT iv_default_employee )
                      start_at           = ls_time-StartAt
                      end_at             = lv_end ) TO rs_confirmation-items.
    ENDLOOP.

    " Materials -> material/spare part items. Reference is the order item with
    " the same product (e.g. spare part item). Without a matching item the reference stays empty;
    " post_order rejects that (SAP requires a predecessor item). Never the service item
    " of the event: SAP takes over product and category of the reference item
    DATA lv_ref_item TYPE /cia/cprx_if_srvord_api=>ty_conf_item-service_order_item.
    " The executing employee is also mandatory for material items: the technician of the
    " first time, otherwise DEFAULT_SRV_EMPLOYEE
    DATA lv_mat_employee TYPE /cia/cprx_if_srvord_api=>ty_conf_item-employee.
    LOOP AT rs_confirmation-items INTO DATA(ls_time_item) WHERE employee IS NOT INITIAL.
      lv_mat_employee = ls_time_item-employee.
      EXIT.
    ENDLOOP.
    IF lv_mat_employee IS INITIAL.
      lv_mat_employee = iv_default_employee.
    ENDIF.
    LOOP AT it_material INTO DATA(ls_material) WHERE IsPosted = abap_false.
      CLEAR lv_ref_item.
      LOOP AT it_so_items INTO DATA(ls_so_item)
           WHERE product IS NOT INITIAL.
        IF to_upper( condense( ls_so_item-product ) ) = to_upper( condense( ls_material-Product ) ).
          lv_ref_item = ls_so_item-service_order_item.
          EXIT.
        ENDIF.
      ENDLOOP.
      APPEND VALUE #( service_order_item = lv_ref_item
                      product            = ls_material-Product
                      item_category      = COND #( WHEN lv_ref_item IS INITIAL THEN iv_itemcat_material )
                      quantity           = ls_material-Quantity
                      unit               = /cia/cprx_cl_mapper=>external_unit( ls_material-QuantityUnit )
                      employee           = lv_mat_employee
                      plant              = ls_material-Plant
                      storage_location   = ls_material-StorageLocation ) TO rs_confirmation-items.
    ENDLOOP.
  ENDMETHOD.

  METHOD post_all_received.
    SELECT OrderUUID, ServiceOrder, ServiceOrderItem
      FROM /cia/cprx_r_order
      WHERE Status = @/cia/cprx_if_constants=>order_status-received
      ORDER BY LastFetchAt
      INTO TABLE @DATA(lt_orders)
      UP TO @iv_max ROWS.

    io_log->info( |{ lines( lt_orders ) } received events to post| ).

    LOOP AT lt_orders INTO DATA(ls_order).
      TRY.
          post_order( ls_order-OrderUUID ).
          rv_count += 1.
          io_log->success( |{ ls_order-ServiceOrder }/{ ls_order-ServiceOrderItem } posted| ).
        CATCH /cia/cprx_cx_error INTO DATA(lx_error).
          " locked events are not an error, only a warning (next run)
          IF lx_error->mv_permanent = abap_true.
            io_log->error( |{ ls_order-ServiceOrder }/{ ls_order-ServiceOrderItem }: { lx_error->get_text( ) }| ).
          ELSE.
            io_log->warning( |{ ls_order-ServiceOrder }/{ ls_order-ServiceOrderItem }: { lx_error->get_text( ) }| ).
          ENDIF.
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD set_result.
    MODIFY ENTITIES OF /cia/cprx_r_order
      ENTITY Order EXECUTE setPostingResult
      FROM VALUE #( ( OrderUUID = iv_order_uuid
                      %param    = VALUE #( ServiceConfirmation = iv_confirmation
                                           Status              = iv_status
                                           MessageText         = iv_message ) ) )
      FAILED DATA(ls_failed).
    IF ls_failed IS NOT INITIAL.
      ROLLBACK ENTITIES.
      RETURN.
    ENDIF.
    COMMIT ENTITIES RESPONSE OF /cia/cprx_r_order FAILED DATA(ls_commit_failed) ##NEEDED.
    rv_ok = xsdbool( ls_commit_failed IS INITIAL ).
  ENDMETHOD.

  METHOD persist_fallback.
    " Last fallback: the confirmation is posted, saving the BO failed.
    " Writing directly into our own table prevents a double posting.
    DATA lv_now TYPE timestampl.
    GET TIME STAMP FIELD lv_now.
    UPDATE /cia/cprxord
      SET service_confirmation = @iv_confirmation,
          status               = @/cia/cprx_if_constants=>order_status-processed,
          posted_at            = @lv_now,
          message_text         = 'Result saved via fallback',
          last_changed_at      = @lv_now,
          local_last_changed_at = @lv_now
      WHERE order_uuid = @iv_order_uuid.
    UPDATE /cia/cprxtim SET is_posted = @abap_true WHERE order_uuid = @iv_order_uuid.
    UPDATE /cia/cprxmat SET is_posted = @abap_true WHERE order_uuid = @iv_order_uuid.
    COMMIT WORK.

    DATA(lo_log) = /cia/cprx_cl_log=>create( /cia/cprx_if_constants=>log-sub_post ).
    lo_log->warning( |Confirmation { iv_confirmation } saved at the event via fallback| ).
    lo_log->save( ).
  ENDMETHOD.

ENDCLASS.
