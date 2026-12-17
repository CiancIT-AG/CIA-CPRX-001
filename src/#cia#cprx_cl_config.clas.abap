CLASS /cia/cprx_cl_config DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES tt_values TYPE STANDARD TABLE OF string WITH EMPTY KEY.

    CONSTANTS:
      BEGIN OF c_param,
        " Praxedo SOAP v6 / REST v1 (paths relative to the host in the communication system)
        prx_soap_path        TYPE c LENGTH 30 VALUE 'PRX_SOAP_PATH',
        prx_rest_path        TYPE c LENGTH 30 VALUE 'PRX_REST_PATH',
        prx_event_type       TYPE c LENGTH 30 VALUE 'PRX_EVENT_TYPE',
        prx_event_duration   TYPE c LENGTH 30 VALUE 'PRX_EVENT_DURATION',
        prx_agent_id_type    TYPE c LENGTH 30 VALUE 'PRX_AGENT_ID_TYPE',
        prx_populate         TYPE c LENGTH 30 VALUE 'PRX_POPULATE',
        prx_search_dates     TYPE c LENGTH 30 VALUE 'PRX_SEARCH_DATES',
        prx_batch_size       TYPE c LENGTH 30 VALUE 'PRX_BATCH_SIZE',
        prx_uuid_key         TYPE c LENGTH 30 VALUE 'PRX_UUID_KEY',
        prx_cancel_mode      TYPE c LENGTH 30 VALUE 'PRX_CANCEL_MODE',
        activity_types       TYPE c LENGTH 30 VALUE 'ACTIVITY_TYPES',
        activity_products    TYPE c LENGTH 30 VALUE 'ACTIVITY_PRODUCTS',
        activity_validated   TYPE c LENGTH 30 VALUE 'ACTIVITY_VALIDATED',
        default_item_cat     TYPE c LENGTH 30 VALUE 'DEFAULT_ITEM_CAT',
        " Report (PDF) -> attachment at the service order
        report_statuses      TYPE c LENGTH 30 VALUE 'REPORT_STATUSES',
        report_path          TYPE c LENGTH 30 VALUE 'REPORT_PATH',
        attach_api_path      TYPE c LENGTH 30 VALUE 'ATTACH_API_PATH',
        attach_object_type   TYPE c LENGTH 30 VALUE 'ATTACH_OBJECT_TYPE',
        " SAP loopback APIs (service order / service confirmation)
        so_api_path          TYPE c LENGTH 30 VALUE 'SO_API_PATH',
        so_changed_field     TYPE c LENGTH 30 VALUE 'SO_CHANGED_FIELD',
        conf_api_path        TYPE c LENGTH 30 VALUE 'CONF_API_PATH',
        conf_type            TYPE c LENGTH 30 VALUE 'CONF_TYPE',
        conf_itemcat_time    TYPE c LENGTH 30 VALUE 'CONF_ITEMCAT_TIME',
        conf_itemcat_mat     TYPE c LENGTH 30 VALUE 'CONF_ITEMCAT_MAT',
        conf_completed_field TYPE c LENGTH 30 VALUE 'CONF_COMPLETED_FIELD',
        default_srv_product  TYPE c LENGTH 30 VALUE 'DEFAULT_SRV_PRODUCT',
        " Filter
        relevant_so_types    TYPE c LENGTH 30 VALUE 'RELEVANT_SO_TYPES',
        relevant_item_cats   TYPE c LENGTH 30 VALUE 'RELEVANT_ITEM_CATS',
        product_types        TYPE c LENGTH 30 VALUE 'PRODUCT_TYPES',
        completed_statuses   TYPE c LENGTH 30 VALUE 'COMPLETED_STATUSES',
        " Runtime
        last_fetch_ts        TYPE c LENGTH 30 VALUE 'LAST_FETCH_TS',
        last_delta_ts        TYPE c LENGTH 30 VALUE 'LAST_DELTA_TS',
        max_retries          TYPE c LENGTH 30 VALUE 'MAX_RETRIES',
        package_size         TYPE c LENGTH 30 VALUE 'PACKAGE_SIZE',
        " Mail alerting
        alert_active         TYPE c LENGTH 30 VALUE 'ALERT_ACTIVE',
        alert_recipients     TYPE c LENGTH 30 VALUE 'ALERT_RECIPIENTS',
        alert_sender         TYPE c LENGTH 30 VALUE 'ALERT_SENDER',
        alert_warnings       TYPE c LENGTH 30 VALUE 'ALERT_WARNINGS',
        alert_throttle_min   TYPE c LENGTH 30 VALUE 'ALERT_THROTTLE_MIN',
        alert_ts_prefix      TYPE c LENGTH 30 VALUE 'ALERT_TS_',
        " Installation: scheduled jobs ('JOB_<NAME>' = job name;job count)
        job_prefix           TYPE c LENGTH 30 VALUE 'JOB_',
        " Queue: Backoff/Timeout
        retry_base_min       TYPE c LENGTH 30 VALUE 'RETRY_BASE_MIN',
        retry_max_min        TYPE c LENGTH 30 VALUE 'RETRY_MAX_MIN',
        running_timeout_min  TYPE c LENGTH 30 VALUE 'RUNNING_TIMEOUT_MIN',
        fetch_overlap_min    TYPE c LENGTH 30 VALUE 'FETCH_OVERLAP_MIN',
        fetch_initial_days   TYPE c LENGTH 30 VALUE 'FETCH_INITIAL_DAYS',
        prx_search_days      TYPE c LENGTH 30 VALUE 'PRX_SEARCH_DAYS',
        prx_event_scope      TYPE c LENGTH 30 VALUE 'PRX_EVENT_SCOPE',
        conf_time_unit       TYPE c LENGTH 30 VALUE 'CONF_TIME_UNIT',
        default_srv_employee TYPE c LENGTH 30 VALUE 'DEFAULT_SRV_EMPLOYEE',
        technician_map       TYPE c LENGTH 30 VALUE 'TECHNICIAN_MAP',
        main_item_cats       TYPE c LENGTH 30 VALUE 'MAIN_ITEM_CATS',
        so_only_released     TYPE c LENGTH 30 VALUE 'SO_ONLY_RELEASED',
        auto_add_parts       TYPE c LENGTH 30 VALUE 'AUTO_ADD_PARTS',
        part_item_cat        TYPE c LENGTH 30 VALUE 'PART_ITEM_CAT',
        check_sales_org      TYPE c LENGTH 30 VALUE 'CHECK_SALES_ORG',
        check_distr_channel  TYPE c LENGTH 30 VALUE 'CHECK_DISTR_CHANNEL',
        check_plant          TYPE c LENGTH 30 VALUE 'CHECK_PLANT',
        check_storage_loc    TYPE c LENGTH 30 VALUE 'CHECK_STORAGE_LOC',
        " Extensions (customer classes, admin app tab "Extensions")
        ext_active           TYPE c LENGTH 30 VALUE 'EXT_ACTIVE',
        inbound_fields       TYPE c LENGTH 30 VALUE 'INBOUND_FIELDS',
      END OF c_param.

    TYPES:
      BEGIN OF ty_default,
        param       TYPE c LENGTH 30,
        value       TYPE string,
        description TYPE string,
        technical   TYPE abap_bool,
      END OF ty_default,
      tt_default TYPE STANDARD TABLE OF ty_default WITH EMPTY KEY.

    "! Delivered defaults (same for all customers). Customer-specific
    "! are only the values that the installation log reports as "check".
    CLASS-METHODS get_defaults
      RETURNING VALUE(rt_defaults) TYPE tt_default.

    "! Description of a parameter for the maintenance app
    CLASS-METHODS describe
      IMPORTING iv_param       TYPE csequence
      RETURNING VALUE(rv_text) TYPE string.

    CONSTANTS:
      BEGIN OF c_category,
        technical   TYPE c LENGTH 12 VALUE 'TECHNICAL',
        customizing TYPE c LENGTH 12 VALUE 'CUSTOMIZING',
      END OF c_category.

    "! TECHNICAL: managed by the adapter, not changeable in the maintenance app
    "! (technical defaults and runtime values); otherwise CUSTOMIZING
    CLASS-METHODS category
      IMPORTING iv_param           TYPE csequence
      RETURNING VALUE(rv_category) TYPE string.

    "! Writes missing defaults into /CIA/CPRXCFG (existing ones stay)
    CLASS-METHODS init_defaults
      RETURNING VALUE(rv_inserted) TYPE i.

    CLASS-METHODS get
      IMPORTING iv_param        TYPE csequence
                iv_default      TYPE csequence OPTIONAL
      RETURNING VALUE(rv_value) TYPE string.

    "! Comma-separated value list, e.g. 'SVO1,SVO2'
    CLASS-METHODS get_list
      IMPORTING iv_param         TYPE csequence
      RETURNING VALUE(rt_values) TYPE tt_values.

    "! Writes value; commit by the caller
    CLASS-METHODS set
      IMPORTING iv_param TYPE csequence
                iv_value TYPE csequence.

    "! Discard buffer (e.g. after maintenance in the app during a long run)
    CLASS-METHODS refresh.

    "! Delete parameters no longer used (REST paths before the SOAP switch)
    CLASS-METHODS delete_obsolete
      RETURNING VALUE(rv_deleted) TYPE i.

    "! Integer parameter; invalid/empty -> default, at least iv_min
    CLASS-METHODS get_int
      IMPORTING iv_param        TYPE csequence
                iv_min          TYPE i DEFAULT 0
      RETURNING VALUE(rv_value) TYPE i.

  PRIVATE SECTION.
    TYPES tt_cache TYPE HASHED TABLE OF /cia/cprxcfg WITH UNIQUE KEY param.
    CLASS-DATA gt_cache  TYPE tt_cache.
    CLASS-DATA gv_loaded TYPE abap_bool.

    "! Never buffer runtime values (timestamps, job numbers)
    CLASS-METHODS is_volatile
      IMPORTING iv_param         TYPE csequence
      RETURNING VALUE(rv_result) TYPE abap_bool.
ENDCLASS.

CLASS /cia/cprx_cl_config IMPLEMENTATION.

  METHOD get.
    DATA lv_value TYPE /cia/cprxcfg-value.
    DATA(lv_param) = CONV /cia/cprxcfg-param( iv_param ).

    IF is_volatile( lv_param ) = abap_true.
      SELECT SINGLE value FROM /cia/cprxcfg WHERE param = @lv_param INTO @lv_value.
    ELSE.
      IF gv_loaded = abap_false.
        SELECT * FROM /cia/cprxcfg INTO TABLE @gt_cache.
        gv_loaded = abap_true.
      ENDIF.
      lv_value = VALUE #( gt_cache[ param = lv_param ]-value OPTIONAL ).
    ENDIF.

    IF lv_value IS NOT INITIAL.
      rv_value = condense( lv_value ).
    ELSEIF iv_default IS SUPPLIED.
      rv_value = iv_default.
    ELSE.
      " Fallback: delivered default
      READ TABLE get_defaults( ) INTO DATA(ls_default) WITH KEY param = lv_param.
      rv_value = ls_default-value.
    ENDIF.
  ENDMETHOD.

  METHOD get_defaults.
    rt_defaults = VALUE #(
      ( param = c_param-prx_soap_path value = `/eTech/services/cxf/v6`
        description = `Path of the Praxedo SOAP v6 services (manager name is appended)`
        technical = abap_true )
      ( param = c_param-prx_rest_path value = `/eTech/rest/api/v1`
        description = `Path of the Praxedo REST v1 API (for the PDF report)`
        technical = abap_true )
      ( param = c_param-prx_event_type value = ``
        description = `Mandatory: code of the Praxedo event type for new events, e.g. SE (not the event number)` )
      ( param = c_param-prx_event_duration value = `60`
        description = `Duration of an event in minutes if the service order has no planned period` )
      ( param = c_param-prx_agent_id_type value = `praxedoEntityId`
        description = `Type of technician ID when scheduling: praxedoEntityId or externalEntityId` )
      ( param = c_param-prx_populate value = `coreData,qualificationData,completionData.items,completionData.lifecycleTransitionDate`
        description = `Data sections requested when reading events from Praxedo`
        technical = abap_true )
      ( param = c_param-prx_search_dates value = `completionDate,validationDate`
        description = `Date types for searching completed events (completionDate, validationDate)`
        technical = abap_true )
      ( param = c_param-prx_batch_size value = `50`
        description = `Number of entries per Praxedo call (page size)`
        technical = abap_true )
      ( param = c_param-prx_uuid_key value = `uuid`
        description = `Key of the Praxedo extension holding the event UUID (for the PDF report)`
        technical = abap_true )
      ( param = c_param-prx_cancel_mode value = `CANCEL`
        description = `Cancellation in Praxedo: CANCEL or DELETE` )
      ( param = c_param-activity_types value = ``
        description = `Praxedo activity types copied as times (empty = all)` )
      ( param = c_param-activity_products value = ``
        description = `Service product per Praxedo activity type, format TYPE=PRODUCT,TYPE=PRODUCT` )
      ( param = c_param-activity_validated value = ``
        description = `Copy only validated activities: empty = all, true, false` )
      ( param = c_param-default_item_cat value = ``
        description = `Praxedo item category for products without assignment` )
      ( param = c_param-report_statuses value = `VALIDATED`
        description = `Praxedo status from which the PDF report is attached to the service order` )
      ( param = c_param-report_path value = `/workOrder/uuid:{UUID}/render`
        description = `Path of the PDF report in the REST API ({UUID} and {CODE} are replaced)`
        technical = abap_true )
      ( param = c_param-attach_api_path value = `/sap/opu/odata/sap/API_CV_ATTACHMENT_SRV`
        description = `SAP API for attachments (attach report to service order)`
        technical = abap_true )
      ( param = c_param-attach_object_type value = `BUS2000116`
        description = `SAP object type of the service order for attachments`
        technical = abap_true )
      ( param = c_param-so_api_path value = `/sap/opu/odata/sap/API_SERVICE_ORDER_SRV`
        description = `SAP API for service orders`
        technical = abap_true )
      ( param = c_param-so_changed_field value = `ServiceDocChangedDateTime`
        description = `Change timestamp in A_ServiceOrder for the delta query (OUTBOUND)`
        technical = abap_true )
      ( param = c_param-conf_api_path value = `/sap/opu/odata/sap/API_SERVICE_CONFIRMATION_SRV`
        description = `SAP API for service confirmations`
        technical = abap_true )
      ( param = c_param-conf_type value = `SVC1`
        description = `Transaction type of the service confirmation, e.g. SVC1` )
      ( param = c_param-conf_itemcat_time value = ``
        description = `Item category for times in the confirmation (empty = SAP determines it from the reference item)` )
      ( param = c_param-conf_itemcat_mat value = ``
        description = `Item category for material in the confirmation (empty = SAP determines it)` )
      ( param = c_param-conf_completed_field value = ``
        description = `API field that completes the confirmation directly (empty = confirmation stays open)` )
      ( param = c_param-default_srv_product value = ``
        description = `Service product for times without assignment (empty = product of the reference item)` )
      ( param = c_param-relevant_so_types value = ``
        description = `Service order types sent to Praxedo (empty = all)` )
      ( param = c_param-relevant_item_cats value = ``
        description = `Item categories sent to Praxedo (empty = all)` )
      ( param = c_param-product_types value = ``
        description = `Product types for the product transfer (job PRODUCTS, empty = all)` )
      ( param = c_param-completed_statuses value = `COMPLETED,VALIDATED`
        description = `Praxedo statuses for which times and material are fetched` )
      ( param = c_param-max_retries value = `5`
        description = `Maximum retries of a failed queue entry` )
      ( param = c_param-package_size value = `500`
        description = `Package size for mass processing (master data, queue)`
        technical = abap_true )
      ( param = c_param-alert_active value = `X`
        description = `Error mails active (X) or off (empty)` )
      ( param = c_param-alert_recipients value = ``
        description = `Recipients of error mails, comma-separated (empty = no mails)` )
      ( param = c_param-alert_sender value = ``
        description = `Sender address of error mails (released mail domain)` )
      ( param = c_param-alert_warnings value = `X`
        description = `X = also send a mail for warnings (own throttling per job), empty = errors only` )
      ( param = c_param-alert_throttle_min value = `60`
        description = `Minimum interval in minutes between two error mails of the same kind` )
      ( param = c_param-retry_base_min value = `5`
        description = `Wait time in minutes before the first retry (doubles with each attempt)`
        technical = abap_true )
      ( param = c_param-retry_max_min value = `60`
        description = `Maximum wait time in minutes between retries`
        technical = abap_true )
      ( param = c_param-running_timeout_min value = `30`
        description = `Minutes after which a hanging queue entry is processed again`
        technical = abap_true )
      ( param = c_param-fetch_overlap_min value = `5`
        description = `Overlap in minutes when fetching, so that nothing is lost`
        technical = abap_true )
      ( param = c_param-fetch_initial_days value = `30`
        description = `First fetch from Praxedo: this many days back` )
      ( param = c_param-prx_search_days value = `7`
        description = `Time window in days per Praxedo search (Praxedo limits the period)`
        technical = abap_true )
      ( param = c_param-prx_event_scope value = `ORDER`
        description = `ORDER = one Praxedo event per service order, ITEM = per item` )
      ( param = c_param-conf_time_unit value = ``
        description = `Unit of times in the confirmation (empty = unit of the reference item, e.g. HR; MIN is converted)` )
      ( param = c_param-default_srv_employee value = ``
        description = `Business partner of the executing employee if TECHNICIAN_MAP does not apply` )
      ( param = c_param-technician_map value = ``
        description = `Praxedo technician to SAP business partner, format AGENT=BP,AGENT=BP` )
      ( param = c_param-main_item_cats value = `SVP1,SRVP`
        description = `Item categories of the service item (reference for event and times with ORDER), e.g. SVP1` )
      ( param = c_param-so_only_released value = `X`
        description = `X = transfer only released service orders to Praxedo, empty = also unreleased ones` )
      ( param = c_param-auto_add_parts value = `X`
        description = `X = when posting, create material missing in the service order as a spare part item` )
      ( param = c_param-part_item_cat value = `SVR1`
        description = `Item category for automatically created spare part items (e.g. SVR1), empty = SAP determination` )
      ( param = c_param-check_sales_org value = ``
        description = `Master data check (SETUP): sales organization in which products must exist; SETUP proposes it from the service orders` )
      ( param = c_param-check_distr_channel value = ``
        description = `Master data check (SETUP): distribution channel of the sales organization, e.g. 10` )
      ( param = c_param-check_plant value = ``
        description = `Master data check (SETUP): plant of the spare parts, e.g. 2210 (empty = no plant check)` )
      ( param = c_param-check_storage_loc value = ``
        description = `Master data check (SETUP): storage location of the spare parts, e.g. 221A (empty = no storage location and stock check)` )
      ( param = c_param-ext_active value = `X`
        description = `X = call the extension classes from the "Extensions" tab of the admin app, empty = call none (kill switch)` )
      ( param = c_param-inbound_fields value = ``
        description = `Praxedo report fields stored as custom fields with the inbound result (IDs comma-separated, * = all, empty = none)` ) ).
  ENDMETHOD.

  METHOD get_int.
    TRY.
        rv_value = CONV i( condense( get( iv_param ) ) ).
      CATCH cx_sy_conversion_error.
        DATA(lv_param) = CONV /cia/cprxcfg-param( iv_param ).
        READ TABLE get_defaults( ) INTO DATA(ls_default) WITH KEY param = lv_param.
        TRY.
            rv_value = CONV i( ls_default-value ).
          CATCH cx_sy_conversion_error.
            rv_value = iv_min.
        ENDTRY.
    ENDTRY.
    rv_value = nmax( val1 = rv_value val2 = iv_min ).
  ENDMETHOD.

  METHOD refresh.
    CLEAR: gt_cache, gv_loaded.
  ENDMETHOD.

  METHOD is_volatile.
    DATA(lv_param) = to_upper( CONV string( iv_param ) ).
    rv_result = xsdbool( lv_param CP 'LAST_*'
                      OR lv_param CP |{ c_param-job_prefix }*|
                      OR lv_param CP |{ c_param-alert_ts_prefix }*| ).
  ENDMETHOD.

  METHOD init_defaults.
    DATA lv_now TYPE timestampl.
    GET TIME STAMP FIELD lv_now.
    SELECT param, value, description, category FROM /cia/cprxcfg INTO TABLE @DATA(lt_existing).

    LOOP AT get_defaults( ) INTO DATA(ls_default).
      IF line_exists( lt_existing[ param = ls_default-param ] ).
        CONTINUE.
      ENDIF.
      INSERT /cia/cprxcfg FROM @( VALUE #( param           = ls_default-param
                                          value           = ls_default-value
                                          description     = ls_default-description
                                          category        = category( ls_default-param )
                                          last_changed_at = lv_now ) ).
      IF sy-subrc = 0.
        rv_inserted += 1.
      ENDIF.
    ENDLOOP.

    " Keep description and category of existing entries up to date. Customer values stay;
    " the adapter manages technical defaults (new state from the code)
    DATA(lt_defaults) = get_defaults( ).
    LOOP AT lt_existing INTO DATA(ls_existing).
      DATA(lv_description) = CONV /cia/cprxcfg-description( describe( ls_existing-param ) ).
      DATA(lv_category)    = CONV /cia/cprxcfg-category( category( ls_existing-param ) ).
      DATA(lv_value)       = ls_existing-value.
      READ TABLE lt_defaults INTO DATA(ls_tech) WITH KEY param = ls_existing-param technical = abap_true.
      IF sy-subrc = 0.
        lv_value = ls_tech-value.
      ENDIF.
      IF lv_description <> ls_existing-description OR lv_category <> ls_existing-category OR lv_value <> ls_existing-value.
        UPDATE /cia/cprxcfg SET description     = @lv_description,
                                category        = @lv_category,
                                value           = @lv_value,
                                last_changed_at = @lv_now
          WHERE param = @ls_existing-param.
      ENDIF.
    ENDLOOP.
    refresh( ).
  ENDMETHOD.

  METHOD category.
    DATA(lv_param) = CONV ty_default-param( to_upper( condense( CONV string( iv_param ) ) ) ).
    DATA(lt_defaults) = get_defaults( ).
    rv_category = COND #( WHEN line_exists( lt_defaults[ param = lv_param technical = abap_true ] )
                            OR is_volatile( lv_param ) = abap_true
                          THEN c_category-technical
                          ELSE c_category-customizing ).
  ENDMETHOD.

  METHOD describe.
    DATA(lv_param) = to_upper( condense( CONV string( iv_param ) ) ).
    DATA(lt_defaults) = get_defaults( ).
    rv_text = VALUE #( lt_defaults[ param = lv_param ]-description OPTIONAL ).
    CHECK rv_text IS INITIAL.
    rv_text = COND #( WHEN lv_param = c_param-last_fetch_ts THEN `Time of the last fetch from Praxedo (set by the adapter)`
                      WHEN lv_param = c_param-last_delta_ts THEN `Time of the last delta query of service orders (set by the adapter)`
                      WHEN lv_param CP |{ c_param-job_prefix }*| THEN `Scheduled job (name;count), set by job SETUP – do not change`
                      WHEN lv_param CP |{ c_param-alert_ts_prefix }*| THEN `Time of the last error mail of this kind (throttling, set by the adapter)`
                      WHEN lv_param CP 'LAST_*' THEN `Runtime value (set by the adapter)` ).
  ENDMETHOD.

  METHOD delete_obsolete.
    " ALERT_SENDER_NAME: SAP does not take a display name into the sender address
    DELETE FROM /cia/cprxcfg WHERE param LIKE 'PATH\_%' ESCAPE '\' OR param = 'REPORT_ID' OR param = 'ALERT_SENDER_NAME'.
    rv_deleted = sy-dbcnt.
    " Old default does not exist in A_ServiceOrder
    UPDATE /cia/cprxcfg SET value = 'ServiceDocChangedDateTime'
      WHERE param = 'SO_CHANGED_FIELD' AND value = 'LastChangeDateTime'.
    rv_deleted = rv_deleted + sy-dbcnt.
    refresh( ).
  ENDMETHOD.

  METHOD get_list.
    DATA(lv_value) = get( iv_param ).
    CHECK lv_value IS NOT INITIAL.
    SPLIT lv_value AT ',' INTO TABLE rt_values.
    LOOP AT rt_values ASSIGNING FIELD-SYMBOL(<lv_value>).
      <lv_value> = condense( <lv_value> ).
    ENDLOOP.
    DELETE rt_values WHERE table_line IS INITIAL.
  ENDMETHOD.

  METHOD set.
    DATA lv_now TYPE timestampl.
    GET TIME STAMP FIELD lv_now.
    DATA(ls_row) = VALUE /cia/cprxcfg( param           = iv_param
                                       value           = iv_value
                                       description     = describe( iv_param )
                                       category        = category( iv_param )
                                       last_changed_at = lv_now ).
    MODIFY /cia/cprxcfg FROM @ls_row.
    IF gv_loaded = abap_true AND is_volatile( iv_param ) = abap_false.
      DELETE gt_cache WHERE param = ls_row-param.
      INSERT ls_row INTO TABLE gt_cache.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
