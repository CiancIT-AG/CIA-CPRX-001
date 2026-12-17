CLASS /cia/cprx_cl_outbound DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    METHODS constructor
      IMPORTING io_praxedo TYPE REF TO /cia/cprx_if_praxedo_api OPTIONAL
                io_srvord  TYPE REF TO /cia/cprx_if_srvord_api  OPTIONAL.

    "! Transfer event incl. customer, location, equipment to Praxedo
    METHODS sync_order
      IMPORTING iv_order_uuid TYPE sysuuid_x16
      RAISING   /cia/cprx_cx_error.

    METHODS delete_order
      IMPORTING iv_praxedo_id TYPE string
      RAISING   /cia/cprx_cx_error.

    "! Service order changed (event/delta): create/update events.
    "! The transfer to Praxedo then happens automatically via
    "! markForSync -> Queue -> bgPF -> sync_order.
    "! Returns a summary for the log (items, new, changed, filtered).
    METHODS sync_service_order
      IMPORTING iv_service_order TYPE char10
      RETURNING VALUE(rv_info)   TYPE string
      RAISING   /cia/cprx_cx_error.

  PRIVATE SECTION.
    "! PRX_EVENT_SCOPE = ITEM: one Praxedo event per item, otherwise per service order
    CLASS-METHODS event_per_item
      RETURNING VALUE(rv_result) TYPE abap_bool.

    "! SO_ONLY_RELEASED = X: transfer only released service orders
    CLASS-METHODS only_released
      RETURNING VALUE(rv_result) TYPE abap_bool.

    DATA mo_praxedo TYPE REF TO /cia/cprx_if_praxedo_api.
    DATA mo_srvord  TYPE REF TO /cia/cprx_if_srvord_api.
    DATA mo_mapper  TYPE REF TO /cia/cprx_cl_mapper.

    METHODS set_result
      IMPORTING iv_order_uuid TYPE sysuuid_x16
                iv_praxedo_id TYPE string
                iv_status     TYPE c
                iv_message    TYPE string.
ENDCLASS.

CLASS /cia/cprx_cl_outbound IMPLEMENTATION.

  METHOD constructor.
    mo_praxedo = COND #( WHEN io_praxedo IS BOUND THEN io_praxedo ELSE NEW /cia/cprx_cl_praxedo_api( ) ).
    mo_srvord  = COND #( WHEN io_srvord  IS BOUND THEN io_srvord  ELSE NEW /cia/cprx_cl_srvord_api( ) ).
    mo_mapper  = NEW #( ).
  ENDMETHOD.

  METHOD sync_order.
    DATA lv_equipment_id TYPE string.

    READ ENTITIES OF /cia/cprx_r_order
      ENTITY Order ALL FIELDS WITH VALUE #( ( OrderUUID = iv_order_uuid ) )
      RESULT DATA(lt_order).
    IF lt_order IS INITIAL.
      /cia/cprx_cx_error=>raise( iv_text = |Event { iv_order_uuid } not found| iv_permanent = abap_true ).
    ENDIF.
    DATA(ls_order) = lt_order[ 1 ].

    " Cancelled/posted in the meantime -> send nothing more
    IF ls_order-Status = /cia/cprx_if_constants=>order_status-cancelled
    OR ls_order-Status = /cia/cprx_if_constants=>order_status-processed.
      RETURN.
    ENDIF.
    IF ls_order-SoldToParty IS INITIAL.
      set_result( iv_order_uuid = iv_order_uuid iv_praxedo_id = `` iv_status = /cia/cprx_if_constants=>order_status-error
                  iv_message    = `Sold-to party is missing` ).
      /cia/cprx_cx_error=>raise( iv_text = 'Sold-to party is missing' iv_permanent = abap_true ).
    ENDIF.

    " Context for extension classes (admin app, tab "Extensions")
    DATA(ls_context) = VALUE /cia/cprx_if_extension=>ty_context(
                         order_uuid         = ls_order-OrderUUID
                         praxedo_id         = ls_order-PraxedoId
                         service_order      = ls_order-ServiceOrder
                         service_order_item = ls_order-ServiceOrderItem
                         sold_to_party      = ls_order-SoldToParty
                         ship_to_party      = ls_order-ShipToParty
                         equipment          = ls_order-Equipment ).

    TRY.
        " 1) Customer
        DATA(ls_customer) = mo_mapper->customer( ls_order-SoldToParty ).
        /cia/cprx_cl_extension=>customer( EXPORTING is_context = ls_context CHANGING cs_customer = ls_customer ).
        DATA(lv_customer_id) = mo_praxedo->upsert_customer( ls_customer ).
        lv_customer_id = COND #( WHEN lv_customer_id IS NOT INITIAL THEN lv_customer_id ELSE ls_order-SoldToParty ).

        " 2) Location
        DATA(ls_location)    = mo_mapper->location( iv_ship_to     = ls_order-ShipToParty
                                                    iv_sold_to     = ls_order-SoldToParty
                                                    iv_customer_id = lv_customer_id ).
        /cia/cprx_cl_extension=>location( EXPORTING is_context = ls_context CHANGING cs_location = ls_location ).
        DATA(lv_location_id) = mo_praxedo->upsert_location( ls_location ).
        lv_location_id = COND #( WHEN lv_location_id IS NOT INITIAL THEN lv_location_id ELSE ls_location-external_id ).

        " 3) Equipment (optional)
        IF ls_order-Equipment IS NOT INITIAL.
          DATA(ls_equipment) = mo_mapper->equipment( iv_equipment   = ls_order-Equipment
                                                     iv_customer_id = lv_customer_id
                                                     iv_location_id = lv_location_id ).
          ls_context-equipment_type = ls_equipment-type_id.
          /cia/cprx_cl_extension=>equipment( EXPORTING is_context = ls_context CHANGING cs_equipment = ls_equipment ).
          lv_equipment_id = mo_praxedo->upsert_equipment( ls_equipment ).
          lv_equipment_id = COND #( WHEN lv_equipment_id IS NOT INITIAL THEN lv_equipment_id ELSE ls_order-Equipment ).
        ENDIF.

        " 4) Order / event
        DATA(ls_event) = VALUE /cia/cprx_if_praxedo_api=>ty_order(
                                id                 = ls_order-PraxedoId
                                external_id        = COND #( WHEN event_per_item( ) = abap_true
                                                             THEN |{ ls_order-ServiceOrder }-{ ls_order-ServiceOrderItem }|
                                                             ELSE |{ ls_order-ServiceOrder }| )
                                service_order      = ls_order-ServiceOrder
                                service_order_item = ls_order-ServiceOrderItem
                                description        = ls_order-Description
                                customer_id        = lv_customer_id
                                location_id        = lv_location_id
                                equipment_id       = lv_equipment_id
                                technician         = ls_order-Technician
                                planned_start      = /cia/cprx_cl_mapper=>to_iso( ls_order-PlannedStart )
                                planned_end        = /cia/cprx_cl_mapper=>to_iso( ls_order-PlannedEnd ) ).
        /cia/cprx_cl_extension=>order( EXPORTING is_context = ls_context CHANGING cs_order = ls_event ).
        DATA(lv_praxedo_id) = mo_praxedo->upsert_order( ls_event ).

        " Remember the sent custom fields at the event (admin app, section "Custom Fields");
        " set_result writes them along
        /cia/cprx_cl_extension=>save_fields( iv_order_uuid = iv_order_uuid
                                             iv_direction  = /cia/cprx_cl_extension=>direction-outbound
                                             it_fields     = ls_event-custom_fields ).
        set_result( iv_order_uuid = iv_order_uuid
                    iv_praxedo_id = lv_praxedo_id
                    iv_status     = /cia/cprx_if_constants=>order_status-sent
                    iv_message    = `` ).

      CATCH /cia/cprx_cx_error INTO DATA(lx_error).
        set_result( iv_order_uuid = iv_order_uuid
                    iv_praxedo_id = ``
                    iv_status     = /cia/cprx_if_constants=>order_status-error
                    iv_message    = lx_error->get_text( ) ).
        RAISE EXCEPTION lx_error.
    ENDTRY.
  ENDMETHOD.

  METHOD delete_order.
    CHECK iv_praxedo_id IS NOT INITIAL.
    mo_praxedo->delete_order( iv_praxedo_id ).
  ENDMETHOD.

  METHOD event_per_item.
    rv_result = xsdbool( to_upper( /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-prx_event_scope ) ) = `ITEM` ).
  ENDMETHOD.

  METHOD only_released.
    rv_result = xsdbool( to_upper( condense( /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-so_only_released ) ) ) = `X` ).
  ENDMETHOD.

  METHOD sync_service_order.
    TYPES: BEGIN OF ty_target,
             item     TYPE c LENGTH 6,
             descr    TYPE char80,
             start_at TYPE utclong,
             end_at   TYPE utclong,
           END OF ty_target.
    DATA lt_target TYPE STANDARD TABLE OF ty_target WITH EMPTY KEY.
    DATA(st) = /cia/cprx_if_constants=>order_status.
    DATA lt_create TYPE TABLE FOR CREATE /cia/cprx_r_order\\Order.
    DATA lt_update TYPE TABLE FOR UPDATE /cia/cprx_r_order\\Order.
    DATA lv_index  TYPE i.

    DATA(ls_so) = mo_srvord->get_service_order( iv_service_order ).

    " Remember the release status (warning in the app if already transferred to Praxedo)
    DATA lv_now TYPE timestampl.
    GET TIME STAMP FIELD lv_now.
    MODIFY /cia/cprxsor FROM @( VALUE #( service_order = ls_so-service_order
                                         is_released   = ls_so-is_released
                                         changed_at    = lv_now ) ).

    " Relevance: order types / item categories (empty = all)
    DATA(lt_types) = /cia/cprx_cl_config=>get_list( /cia/cprx_cl_config=>c_param-relevant_so_types ).
    IF lt_types IS NOT INITIAL AND NOT line_exists( lt_types[ table_line = CONV string( ls_so-order_type ) ] ).
      rv_info = |Order type { ls_so-order_type } not in RELEVANT_SO_TYPES – skipped|.
      RETURN.
    ENDIF.
    " Only released orders (SO_ONLY_RELEASED = X): create or change nothing. The release
    " changes the order, the next OUTBOUND run then transfers it automatically
    IF ls_so-is_released = abap_false AND only_released( ) = abap_true.
      rv_info = |Service order not released – skipped (SO_ONLY_RELEASED = X)|.
      RETURN.
    ENDIF.
    DATA(lv_skipped) = 0.
    DATA(lt_cats)    = /cia/cprx_cl_config=>get_list( /cia/cprx_cl_config=>c_param-relevant_item_cats ).
    DATA(lt_items)   = ls_so-items.
    SORT lt_items BY service_order_item.
    " Items with product and item category for the log, one line each
    DATA(lv_item_list) = REDUCE string( INIT t = `` FOR i IN lt_items
                                        NEXT t = |{ t }\n• Item { condense( CONV string( i-service_order_item ) ) }: | &&
                                                 |{ condense( CONV string( i-product ) ) } (item category { i-item_category })| ).
    LOOP AT lt_items INTO DATA(ls_item).
      IF lt_cats IS NOT INITIAL AND NOT line_exists( lt_cats[ table_line = CONV string( ls_item-item_category ) ] ).
        lv_skipped += 1.
        DELETE lt_items.
      ENDIF.
    ENDLOOP.

    SELECT OrderUUID, ServiceOrderItem, Status, Description, SoldToParty, ShipToParty,
           Equipment, PlannedStart, PlannedEnd
      FROM /cia/cprx_r_order
      WHERE ServiceOrder = @iv_service_order
        AND Status      <> @st-cancelled
      ORDER BY ServiceOrderItem
      INTO TABLE @DATA(lt_existing).

    DATA(lv_per_item) = event_per_item( ).
    IF lv_per_item = abap_true.
      " One event per relevant item
      lt_target = VALUE #( FOR i IN lt_items
                           ( item     = i-service_order_item
                             descr    = COND string( WHEN i-description IS NOT INITIAL THEN i-description ELSE ls_so-description )
                             start_at = COND #( WHEN i-planned_start IS NOT INITIAL THEN i-planned_start ELSE ls_so-planned_start )
                             end_at   = COND #( WHEN i-planned_end   IS NOT INITIAL THEN i-planned_end   ELSE ls_so-planned_end ) ) ).
    ELSEIF lt_items IS NOT INITIAL.
      " One event per service order (PRX_EVENT_SCOPE = ORDER). The item serves as reference
      " for the service confirmation: existing event, otherwise the first service item
      " (item category in MAIN_ITEM_CATS, e.g. SRVP), otherwise the first relevant item.
      DATA(lt_main_cats) = /cia/cprx_cl_config=>get_list( /cia/cprx_cl_config=>c_param-main_item_cats ).
      DATA(lv_main_item) = lt_items[ 1 ]-service_order_item.
      LOOP AT lt_items INTO ls_item.
        IF line_exists( lt_main_cats[ table_line = CONV string( ls_item-item_category ) ] ).
          lv_main_item = ls_item-service_order_item.
          EXIT.
        ENDIF.
      ENDLOOP.
      APPEND VALUE #( item  = COND #( WHEN lt_existing IS NOT INITIAL THEN lt_existing[ 1 ]-ServiceOrderItem
                                      ELSE lv_main_item )
                      descr = COND string( WHEN ls_so-description IS NOT INITIAL THEN ls_so-description
                                           ELSE VALUE #( lt_items[ service_order_item = lv_main_item ]-description OPTIONAL ) ) )
             TO lt_target ASSIGNING FIELD-SYMBOL(<ls_target>).
      " Period: earliest start / latest end of all items, otherwise header
      LOOP AT lt_items INTO ls_item.
        IF ls_item-planned_start IS NOT INITIAL AND ( <ls_target>-start_at IS INITIAL OR ls_item-planned_start < <ls_target>-start_at ).
          <ls_target>-start_at = ls_item-planned_start.
        ENDIF.
        IF ls_item-planned_end IS NOT INITIAL AND ( <ls_target>-end_at IS INITIAL OR ls_item-planned_end > <ls_target>-end_at ).
          <ls_target>-end_at = ls_item-planned_end.
        ENDIF.
      ENDLOOP.
      IF <ls_target>-start_at IS INITIAL.
        <ls_target>-start_at = ls_so-planned_start.
      ENDIF.
      IF <ls_target>-end_at IS INITIAL.
        <ls_target>-end_at = ls_so-planned_end.
      ENDIF.
    ENDIF.

    LOOP AT lt_target INTO DATA(ls_target).
      READ TABLE lt_existing INTO DATA(ls_existing) WITH KEY ServiceOrderItem = ls_target-item.
      IF sy-subrc <> 0.
        lv_index += 1.
        APPEND VALUE #( %cid             = |SO{ lv_index }|
                        ServiceOrder     = ls_so-service_order
                        ServiceOrderItem = ls_target-item
                        Description      = ls_target-descr
                        SoldToParty      = ls_so-sold_to_party
                        ShipToParty      = ls_so-ship_to_party
                        Equipment        = ls_so-equipment
                        PlannedStart     = ls_target-start_at
                        PlannedEnd       = ls_target-end_at ) TO lt_create.
        CONTINUE.
      ENDIF.

      " Received/posted: take over no more changes from SAP
      IF ls_existing-Status = st-received OR ls_existing-Status = st-processed.
        CONTINUE.
      ENDIF.
      IF ls_existing-Status = st-in_process.
        /cia/cprx_cx_error=>raise( |Event for { iv_service_order }/{ ls_target-item } in process – will be retried| ).
      ENDIF.

      " take over only changed fields (trigger for markForSync)
      APPEND VALUE #( OrderUUID = ls_existing-OrderUUID ) TO lt_update ASSIGNING FIELD-SYMBOL(<ls_update>).
      IF ls_existing-Description <> ls_target-descr.
        <ls_update>-Description = ls_target-descr.     <ls_update>-%control-Description = if_abap_behv=>mk-on.
      ENDIF.
      IF ls_existing-SoldToParty <> ls_so-sold_to_party.
        <ls_update>-SoldToParty = ls_so-sold_to_party. <ls_update>-%control-SoldToParty = if_abap_behv=>mk-on.
      ENDIF.
      IF ls_existing-ShipToParty <> ls_so-ship_to_party.
        <ls_update>-ShipToParty = ls_so-ship_to_party. <ls_update>-%control-ShipToParty = if_abap_behv=>mk-on.
      ENDIF.
      IF ls_existing-Equipment <> ls_so-equipment.
        <ls_update>-Equipment = ls_so-equipment.       <ls_update>-%control-Equipment = if_abap_behv=>mk-on.
      ENDIF.
      IF ls_existing-PlannedStart <> ls_target-start_at.
        <ls_update>-PlannedStart = ls_target-start_at. <ls_update>-%control-PlannedStart = if_abap_behv=>mk-on.
      ENDIF.
      IF ls_existing-PlannedEnd <> ls_target-end_at.
        <ls_update>-PlannedEnd = ls_target-end_at.     <ls_update>-%control-PlannedEnd = if_abap_behv=>mk-on.
      ENDIF.
      IF <ls_update>-%control IS INITIAL.
        DELETE lt_update INDEX lines( lt_update ).     " nothing changed
      ENDIF.
    ENDLOOP.

    " Dropped items (per item) or further events (per order) -> cancel
    " (only as long as nothing has been reported back in Praxedo yet)
    DATA lt_cancel TYPE TABLE FOR ACTION IMPORT /cia/cprx_r_order\\Order~cancel.
    LOOP AT lt_existing INTO ls_existing
         WHERE Status = st-new OR Status = st-sent OR Status = st-error.
      IF ( lv_per_item = abap_true  AND NOT line_exists( ls_so-items[ service_order_item = ls_existing-ServiceOrderItem ] ) )
      OR ( lv_per_item = abap_false AND NOT line_exists( lt_target[ item = ls_existing-ServiceOrderItem ] ) ).
        APPEND VALUE #( OrderUUID = ls_existing-OrderUUID ) TO lt_cancel.
      ENDIF.
    ENDLOOP.

    " First line: summary; further lines (separated by \n): items
    rv_info = |Type { ls_so-order_type }, { COND string( WHEN lv_per_item = abap_true THEN `per item` ELSE `per order` ) }| &&
              COND string( WHEN lv_per_item = abap_false AND lt_target IS NOT INITIAL
                           THEN |, reference item { condense( CONV string( lt_target[ 1 ]-item ) ) }| ) &&
              |: { lines( lt_create ) } new, { lines( lt_update ) } changed, { lines( lt_cancel ) } cancelled, | &&
              |{ lv_skipped } filtered{ lv_item_list }|.
    CHECK lt_create IS NOT INITIAL OR lt_update IS NOT INITIAL OR lt_cancel IS NOT INITIAL.

    MODIFY ENTITIES OF /cia/cprx_r_order
      ENTITY Order
        CREATE FIELDS ( ServiceOrder ServiceOrderItem Description SoldToParty ShipToParty
                        Equipment PlannedStart PlannedEnd ) WITH lt_create
        UPDATE FROM lt_update
        EXECUTE cancel FROM lt_cancel
      FAILED DATA(ls_failed)
      REPORTED DATA(ls_reported) ##NEEDED.

    IF ls_failed IS NOT INITIAL.
      ROLLBACK ENTITIES.
      /cia/cprx_cx_error=>raise( |Events for service order { iv_service_order } could not be saved| ).
    ENDIF.

    COMMIT ENTITIES RESPONSE OF /cia/cprx_r_order
      FAILED DATA(ls_commit_failed)
      REPORTED DATA(ls_commit_reported) ##NEEDED.
    IF ls_commit_failed IS NOT INITIAL.
      /cia/cprx_cx_error=>raise( |Commit for service order { iv_service_order } failed| ).
    ENDIF.
  ENDMETHOD.

  METHOD set_result.
    MODIFY ENTITIES OF /cia/cprx_r_order
      ENTITY Order EXECUTE setSyncResult
      FROM VALUE #( ( OrderUUID = iv_order_uuid
                      %param    = VALUE #( PraxedoId   = iv_praxedo_id
                                           Status      = iv_status
                                           MessageText = iv_message ) ) )
      FAILED DATA(ls_failed) ##NEEDED.
    COMMIT ENTITIES.
  ENDMETHOD.

ENDCLASS.
