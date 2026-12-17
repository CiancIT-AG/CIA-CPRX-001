CLASS /cia/cprx_cl_inbound DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    METHODS constructor
      IMPORTING io_praxedo TYPE REF TO /cia/cprx_if_praxedo_api OPTIONAL
                io_srvord  TYPE REF TO /cia/cprx_if_srvord_api  OPTIONAL.

    "! Fetch all Praxedo orders completed since the last run
    METHODS fetch_completed
      IMPORTING io_log          TYPE REF TO /cia/cprx_cl_log
      RETURNING VALUE(rv_count) TYPE i
      RAISING   /cia/cprx_cx_error.

    "! Update a single event (admin action)
    METHODS fetch_order
      IMPORTING iv_order_uuid TYPE sysuuid_x16
      RAISING   /cia/cprx_cx_error.

  PRIVATE SECTION.
    DATA mo_praxedo TYPE REF TO /cia/cprx_if_praxedo_api.
    DATA mo_srvord  TYPE REF TO /cia/cprx_if_srvord_api.

    TYPES ty_so_item TYPE c LENGTH 6.

    TYPES: BEGIN OF ty_item_info,
             product TYPE string,
             unit    TYPE string,
           END OF ty_item_info.

    "! Product and unit of measure (external format) of a service order item
    "! (empty if not readable)
    METHODS item_info
      IMPORTING iv_service_order TYPE char10
                iv_item          TYPE ty_so_item
      RETURNING VALUE(rs_info)   TYPE ty_item_info.

    TYPES: BEGIN OF ty_store_result,
             stored TYPE abap_bool,
             info   TYPE string,
           END OF ty_store_result.

    "! stored = X: saved, '' = skipped; info: log text with details
    METHODS store
      IMPORTING is_praxedo       TYPE /cia/cprx_if_praxedo_api=>ty_completed_order
      RETURNING VALUE(rs_result) TYPE ty_store_result
      RAISING   /cia/cprx_cx_error.

    METHODS is_completed
      IMPORTING iv_status        TYPE string
      RETURNING VALUE(rv_result) TYPE abap_bool.

    METHODS report_due
      IMPORTING iv_praxedo_status TYPE csequence
                iv_report_status  TYPE csequence
      RETURNING VALUE(rv_result)  TYPE abap_bool.

    METHODS fill_units
      CHANGING ct_materials TYPE /cia/cprx_if_praxedo_api=>tt_material.

    "! Call extensions (area INBOUND) before saving
    METHODS prepare
      CHANGING cs_order TYPE /cia/cprx_if_praxedo_api=>ty_completed_order
      RAISING  /cia/cprx_cx_error.
ENDCLASS.

CLASS /cia/cprx_cl_inbound IMPLEMENTATION.

  METHOD constructor.
    mo_praxedo = COND #( WHEN io_praxedo IS BOUND THEN io_praxedo ELSE NEW /cia/cprx_cl_praxedo_api( ) ).
    mo_srvord  = COND #( WHEN io_srvord  IS BOUND THEN io_srvord  ELSE NEW /cia/cprx_cl_srvord_api( ) ).
  ENDMETHOD.

  METHOD item_info.
    TRY.
        DATA(ls_so)   = mo_srvord->get_service_order( iv_service_order ).
        DATA(ls_item) = VALUE #( ls_so-items[ service_order_item = iv_item ] OPTIONAL ).
        rs_info = VALUE #( product = condense( CONV string( ls_item-product ) )
                           unit    = condense( CONV string( ls_item-unit ) ) ).
      CATCH /cia/cprx_cx_error.
        CLEAR rs_info.
    ENDTRY.
  ENDMETHOD.

  METHOD fetch_completed.
    DATA lv_failed TYPE i.

    " Remember the run start (not the run end); query with overlap against
    " clock deviations. store() is idempotent, duplicate deliveries are not critical.
    DATA(lv_run_start) = utclong_current( ).
    DATA(lv_last)      = /cia/cprx_cl_mapper=>from_iso(
                           /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-last_fetch_ts ) ).
    DATA(lv_overlap)   = /cia/cprx_cl_config=>get_int( /cia/cprx_cl_config=>c_param-fetch_overlap_min ).
    DATA(lv_back_min)  = 0 - lv_overlap.
    DATA(lv_back_days) = 0 - /cia/cprx_cl_config=>get_int( iv_param = /cia/cprx_cl_config=>c_param-fetch_initial_days
                                                          iv_min   = 1 ).
    " First run: only FETCH_INITIAL_DAYS back (Praxedo limits date ranges)
    DATA(lv_since)     = /cia/cprx_cl_mapper=>to_iso(
                           COND #( WHEN lv_last IS INITIAL
                                   THEN utclong_add( val = lv_run_start days = lv_back_days )
                                   ELSE utclong_add( val = lv_last minutes = lv_back_min ) ) ).

    DATA lv_skipped TYPE i.
    io_log->info( |Search in Praxedo from { /cia/cprx_cl_mapper=>iso_to_display( lv_since ) } | &&
                  |to { /cia/cprx_cl_mapper=>to_display( lv_run_start ) } | &&
                  |(date types { /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-prx_search_dates ) }; | &&
                  |Status { /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-completed_statuses ) }, | &&
                  |{ /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-report_statuses ) })| ).
    DATA(lt_orders) = mo_praxedo->get_completed_orders( lv_since ).
    io_log->info( |{ lines( lt_orders ) } completed Praxedo events found| ).

    LOOP AT lt_orders INTO DATA(ls_order).
      TRY.
          prepare( CHANGING cs_order = ls_order ).
          DATA(ls_result) = store( ls_order ).
          IF ls_result-stored = abap_true.
            rv_count += 1.
            io_log->success( ls_result-info ).
          ELSE.
            lv_skipped += 1.
            io_log->info( ls_result-info ).
          ENDIF.
        CATCH /cia/cprx_cx_error INTO DATA(lx_error).
          lv_failed += 1.
          io_log->error( |Praxedo { ls_order-id } ({ ls_order-status }): { lx_error->get_text( ) }| ).
      ENDTRY.
    ENDLOOP.
    io_log->info( |Result: { rv_count } saved, { lv_skipped } skipped, { lv_failed } failed| ).

    " Update the timestamp only if everything was saved. Otherwise
    " the next run fetches the same orders again (e.g. after a draft lock).
    IF lv_failed = 0.
      /cia/cprx_cl_config=>set( iv_param = /cia/cprx_cl_config=>c_param-last_fetch_ts
                                iv_value = /cia/cprx_cl_mapper=>to_iso( lv_run_start ) ).
      COMMIT WORK.
      io_log->info( |Next fetch from { /cia/cprx_cl_mapper=>to_display( lv_run_start ) } | &&
                    |(minus { lv_overlap } min. overlap)| ).
    ELSE.
      io_log->warning( |{ lv_failed } inbound result(s) failed – timestamp kept, next run retries| ).
    ENDIF.
  ENDMETHOD.

  METHOD fetch_order.
    SELECT SINGLE PraxedoId FROM /cia/cprx_r_order WHERE OrderUUID = @iv_order_uuid INTO @DATA(lv_praxedo_id).
    IF lv_praxedo_id IS INITIAL.
      /cia/cprx_cx_error=>raise( 'Event has no Praxedo ID' ).
    ENDIF.
    DATA(ls_order) = mo_praxedo->get_order( CONV #( lv_praxedo_id ) ).
    prepare( CHANGING cs_order = ls_order ).
    store( ls_order ).
  ENDMETHOD.

  METHOD prepare.
    SELECT SINGLE OrderUUID FROM /cia/cprx_r_order WHERE PraxedoId = @cs_order-id INTO @DATA(lv_uuid).
    /cia/cprx_cl_extension=>inbound( EXPORTING is_context = VALUE #( order_uuid         = lv_uuid
                                                                     praxedo_id         = cs_order-id
                                                                     service_order      = cs_order-service_order
                                                                     service_order_item = cs_order-service_order_item )
                                     CHANGING  cs_order   = cs_order ).
  ENDMETHOD.

  METHOD report_due.
    " Report due: Praxedo status in REPORT_STATUSES and not yet attached
    rv_result = xsdbool( /cia/cprx_cl_report=>is_report_status( iv_praxedo_status ) = abap_true
                     AND iv_report_status <> /cia/cprx_if_constants=>report_status-attached ).
  ENDMETHOD.

  METHOD fill_units.
    " Praxedo knows no unit of measure -> base unit of measure of the product
    LOOP AT ct_materials ASSIGNING FIELD-SYMBOL(<ls_material>) WHERE unit IS INITIAL AND product IS NOT INITIAL.
      DATA lv_product TYPE I_Product-Product.
      lv_product = <ls_material>-product.
      SELECT SINGLE BaseUnit FROM I_Product WHERE Product = @lv_product INTO @DATA(lv_unit).
      IF sy-subrc = 0.
        <ls_material>-unit = lv_unit.
      ENDIF.
    ENDLOOP.
    " The internal code is stored (Fiori shows it in the logon format)
    LOOP AT ct_materials ASSIGNING <ls_material> WHERE unit IS NOT INITIAL.
      <ls_material>-unit = /cia/cprx_cl_mapper=>internal_unit( <ls_material>-unit ).
    ENDLOOP.
  ENDMETHOD.

  METHOD store.
    DATA(st) = /cia/cprx_if_constants=>order_status.
    DATA lv_uuid          TYPE sysuuid_x16.
    DATA lv_status        TYPE c LENGTH 12.
    DATA lv_report_status TYPE c LENGTH 12.
    DATA lv_so            TYPE c LENGTH 10.
    DATA lv_so_item       TYPE c LENGTH 6.
    DATA lv_action        TYPE string.

    " 1) Determine event: Praxedo ID, otherwise service order/item
    SELECT SINGLE OrderUUID, Status, ReportStatus, ServiceOrder, ServiceOrderItem FROM /cia/cprx_r_order
      WHERE PraxedoId = @is_praxedo-id
      INTO (@lv_uuid, @lv_status, @lv_report_status, @lv_so, @lv_so_item).

    IF sy-subrc <> 0 AND is_praxedo-service_order IS NOT INITIAL AND is_praxedo-service_order_item IS NOT INITIAL.
      SELECT SINGLE OrderUUID, Status, ReportStatus, ServiceOrder, ServiceOrderItem FROM /cia/cprx_r_order
        WHERE ServiceOrder     = @is_praxedo-service_order
          AND ServiceOrderItem = @is_praxedo-service_order_item
          AND Status          <> @st-cancelled
        INTO (@lv_uuid, @lv_status, @lv_report_status, @lv_so, @lv_so_item).
    ELSEIF sy-subrc <> 0 AND is_praxedo-service_order IS NOT INITIAL.
      " Code = service order (one event per order)
      SELECT OrderUUID, Status, ReportStatus, ServiceOrder, ServiceOrderItem FROM /cia/cprx_r_order
        WHERE ServiceOrder = @is_praxedo-service_order
          AND Status      <> @st-cancelled
        ORDER BY ServiceOrderItem
        INTO (@lv_uuid, @lv_status, @lv_report_status, @lv_so, @lv_so_item)
        UP TO 1 ROWS.
      ENDSELECT.
    ENDIF.

    DATA(lv_completed)  = is_completed( is_praxedo-status ).
    DATA(lv_report_due) = report_due( iv_praxedo_status = is_praxedo-status iv_report_status = lv_report_status ).

    " Head of the log text: Praxedo code, status, completion time
    DATA(lv_head) = |Praxedo { is_praxedo-id } ({ is_praxedo-status }| &&
                    COND string( WHEN is_praxedo-completed_at IS NOT INITIAL
                                 THEN |, completed { /cia/cprx_cl_mapper=>iso_to_display( is_praxedo-completed_at ) }| ) &&
                    |)|.

    " 2) Unknown -> create only completed orders with a service order reference
    IF lv_uuid IS INITIAL.
      IF lv_completed = abap_false.
        rs_result-info = |{ lv_head }: no event in SAP and not completed – ignored|.
        RETURN.                                   " open foreign order – ignore
      ENDIF.
      IF is_praxedo-service_order IS INITIAL OR is_praxedo-service_order_item IS INITIAL.
        /cia/cprx_cx_error=>raise( iv_text = |Praxedo event { is_praxedo-id } without reference to an event in SAP| iv_permanent = abap_true ).
      ENDIF.
      MODIFY ENTITIES OF /cia/cprx_r_order
        ENTITY Order CREATE FIELDS ( ServiceOrder ServiceOrderItem Description )
        WITH VALUE #( ( %cid             = 'NEW'
                        ServiceOrder     = is_praxedo-service_order
                        ServiceOrderItem = is_praxedo-service_order_item
                        Description      = |Praxedo { is_praxedo-id }| ) )
        MAPPED DATA(ls_mapped)
        FAILED DATA(ls_create_failed) ##NEEDED.
      IF ls_mapped-order IS INITIAL.
        ROLLBACK ENTITIES.
        /cia/cprx_cx_error=>raise( |Event for Praxedo { is_praxedo-id } could not be created| ).
      ENDIF.
      lv_uuid    = ls_mapped-order[ 1 ]-OrderUUID.
      lv_status  = st-new.
      lv_so      = is_praxedo-service_order.
      lv_so_item = is_praxedo-service_order_item.
      lv_action  = `Event newly created in SAP, `.
    ENDIF.
    lv_head = |{ lv_head } → service order { lv_so }/{ lv_so_item }|.

    " 3) Status check
    IF lv_status = st-cancelled.
      ROLLBACK ENTITIES.
      rs_result-info = |{ lv_head }: event cancelled in SAP – skipped|.
      RETURN.                                     " cancelled
    ENDIF.
    IF lv_status = st-in_process.
      ROLLBACK ENTITIES.
      /cia/cprx_cx_error=>raise( |Event for Praxedo { is_praxedo-id } in process| ).
    ENDIF.

    " 4) Replace times/materials (only unposted ones) – only if completed
    "    and not yet posted. Posted events only get
    "    Praxedo status/UUID (e.g. VALIDATED -> attach report).
    IF lv_completed = abap_true AND lv_status <> st-processed.
      READ ENTITIES OF /cia/cprx_r_order
        ENTITY Order BY \_Time     FIELDS ( IsPosted ) WITH VALUE #( ( OrderUUID = lv_uuid ) ) RESULT DATA(lt_time)
        ENTITY Order BY \_Material FIELDS ( IsPosted ) WITH VALUE #( ( OrderUUID = lv_uuid ) ) RESULT DATA(lt_material).
      DELETE lt_time     WHERE IsPosted = abap_true.
      DELETE lt_material WHERE IsPosted = abap_true.

      " Service product: activity type (ACTIVITY_PRODUCTS), DEFAULT_SRV_PRODUCT,
      " otherwise the product of the event's service order item
      " Unit of times: CONF_TIME_UNIT, otherwise that of the reference item (e.g. HR); Praxedo delivers hours
      DATA(lv_default_product) = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-default_srv_product ).
      DATA(lv_time_unit)       = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-conf_time_unit ).
      IF is_praxedo-times IS NOT INITIAL
         AND ( lv_time_unit IS INITIAL OR ( lv_default_product IS INITIAL AND line_exists( is_praxedo-times[ product = `` ] ) ) ).
        DATA(ls_item_info) = item_info( iv_service_order = lv_so iv_item = lv_so_item ).
        IF lv_default_product IS INITIAL.
          lv_default_product = ls_item_info-product.
        ENDIF.
        IF lv_time_unit IS INITIAL.
          lv_time_unit = ls_item_info-unit.
        ENDIF.
      ENDIF.
      " the internal code is stored (e.g. HR from the API -> internal code)
      lv_time_unit = COND #( WHEN lv_time_unit IS INITIAL THEN `H`
                             ELSE /cia/cprx_cl_mapper=>internal_unit( lv_time_unit ) ).
      DATA(lt_new_material)    = is_praxedo-materials.
      fill_units( CHANGING ct_materials = lt_new_material ).

      MODIFY ENTITIES OF /cia/cprx_r_order
        ENTITY OrderTime     DELETE FROM VALUE #( FOR old_t IN lt_time     ( %tky = old_t-%tky ) )
        ENTITY OrderMaterial DELETE FROM VALUE #( FOR old_m IN lt_material ( %tky = old_m-%tky ) )
        ENTITY Order
          CREATE BY \_Time
            FIELDS ( PraxedoLineId Technician ServiceProduct StartAt EndAt Duration DurationUnit )
            WITH VALUE #( ( OrderUUID = lv_uuid
                            %target   = VALUE #( FOR t IN is_praxedo-times INDEX INTO i
                                          ( %cid           = |T{ i }|
                                            PraxedoLineId  = t-line_id
                                            Technician     = t-technician
                                            ServiceProduct = COND #( WHEN t-product IS NOT INITIAL THEN t-product ELSE lv_default_product )
                                            StartAt        = /cia/cprx_cl_mapper=>from_iso( t-start_at )
                                            EndAt          = /cia/cprx_cl_mapper=>from_iso( t-end_at )
                                            Duration       = /cia/cprx_cl_mapper=>convert_duration(
                                                               iv_value = t-duration
                                                               iv_from  = COND #( WHEN t-unit IS NOT INITIAL THEN t-unit ELSE `H` )
                                                               iv_to    = lv_time_unit )
                                            DurationUnit   = lv_time_unit ) ) ) )
          CREATE BY \_Material
            FIELDS ( PraxedoLineId Product Quantity QuantityUnit Plant StorageLocation )
            WITH VALUE #( ( OrderUUID = lv_uuid
                            %target   = VALUE #( FOR m IN lt_new_material INDEX INTO j
                                          ( %cid            = |M{ j }|
                                            PraxedoLineId   = m-line_id
                                            Product         = m-product
                                            Quantity        = m-quantity
                                            QuantityUnit    = m-unit
                                            Plant           = m-plant
                                            StorageLocation = m-storage_location ) ) ) )
        FAILED DATA(ls_child_failed) ##NEEDED.

      IF ls_child_failed IS NOT INITIAL.
        ROLLBACK ENTITIES.
        /cia/cprx_cx_error=>raise( |Times/materials for Praxedo { is_praxedo-id } failed| ).
      ENDIF.
      lv_action = |{ lv_action }{ lines( is_praxedo-times ) } time(s) and { lines( lt_new_material ) } material(s) copied| &&
                  COND string( WHEN lt_time IS NOT INITIAL OR lt_material IS NOT INITIAL
                               THEN | (replaces { lines( lt_time ) } time(s), { lines( lt_material ) } material(s))| ).
    ELSEIF lv_status = st-processed.
      lv_action = |{ lv_action }already posted – only Praxedo status/UUID updated|.
    ELSE.
      lv_action = |{ lv_action }not yet completed – only Praxedo status updated|.
    ENDIF.
    DATA(lv_new_status) = COND string( WHEN lv_status = st-processed THEN lv_status
                                       WHEN lv_completed = abap_true THEN st-received
                                       WHEN lv_status IS INITIAL     THEN st-sent
                                       ELSE lv_status ).

    " 5) Status: completed -> RECEIVED (postable), posted stays PROCESSED,
    "    otherwise keep the status. Report due -> ReportStatus OPEN.
    MODIFY ENTITIES OF /cia/cprx_r_order
      ENTITY Order EXECUTE setInboundData
      FROM VALUE #( ( OrderUUID = lv_uuid
                      %param    = VALUE #( PraxedoId     = is_praxedo-id
                                           PraxedoUUID   = is_praxedo-uuid
                                           PraxedoStatus = is_praxedo-status
                                           ReportStatus  = COND #( WHEN lv_report_due = abap_true
                                                                   THEN /cia/cprx_if_constants=>report_status-open )
                                           Status        = COND #( WHEN lv_status = st-processed THEN lv_status
                                                                   WHEN lv_completed = abap_true THEN st-received
                                                                   WHEN lv_status IS INITIAL     THEN st-sent
                                                                   ELSE lv_status )
                                           MessageText   = `` ) ) )
      FAILED DATA(ls_action_failed).
    IF ls_action_failed IS NOT INITIAL.
      ROLLBACK ENTITIES.
      /cia/cprx_cx_error=>raise( |Inbound result Praxedo { is_praxedo-id }: event locked (open draft?)| ).
    ENDIF.

    COMMIT ENTITIES RESPONSE OF /cia/cprx_r_order
      FAILED DATA(ls_commit_failed)
      REPORTED DATA(ls_commit_reported) ##NEEDED.
    IF ls_commit_failed IS NOT INITIAL.
      /cia/cprx_cx_error=>raise( |Inbound result Praxedo { is_praxedo-id } could not be saved| ).
    ENDIF.

    " Store custom fields from Praxedo (report fields, extension INBOUND) at the event
    /cia/cprx_cl_extension=>save_fields( iv_order_uuid = lv_uuid
                                         iv_direction  = /cia/cprx_cl_extension=>direction-inbound
                                         it_fields     = is_praxedo-custom_fields ).
    COMMIT WORK.

    " 6) Attach report decoupled via the queue (job OUTBOUND or REPORT
    "    processes the entry; no bgPF, because store() itself may run in bgPF)
    IF lv_report_due = abap_true.
      /cia/cprx_cl_queue=>enqueue( it_entries    = VALUE #( ( object_type = /cia/cprx_if_constants=>object_type-order
                                                              operation   = /cia/cprx_if_constants=>operation-report
                                                              object_key  = |{ lv_uuid }| ) )
                                   iv_start_bgpf = abap_false ).
      COMMIT WORK.
    ENDIF.
    rs_result = VALUE #( stored = abap_true
                         info   = |{ lv_head }: { lv_action }; Status { lv_new_status }| &&
                                  COND string( WHEN is_praxedo-custom_fields IS NOT INITIAL
                                               THEN |; { lines( is_praxedo-custom_fields ) } custom field(s)| ) &&
                                  COND string( WHEN lv_report_due = abap_true THEN `; report due` ) ).
  ENDMETHOD.

  METHOD is_completed.
    DATA(lt_status) = /cia/cprx_cl_config=>get_list( /cia/cprx_cl_config=>c_param-completed_statuses ).
    IF lt_status IS INITIAL.
      lt_status = VALUE #( ( `COMPLETED` ) ( `VALIDATED` ) ).
    ENDIF.
    rv_result = xsdbool( line_exists( lt_status[ table_line = to_upper( iv_status ) ] ) ).
  ENDMETHOD.

ENDCLASS.
