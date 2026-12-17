CLASS /cia/cprx_cl_preflight DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_count,
        value TYPE string,
        count TYPE i,
      END OF ty_count,
      tt_count TYPE SORTED TABLE OF ty_count WITH UNIQUE KEY value,

      BEGIN OF ty_issue,
        kind    TYPE c LENGTH 8,
        product TYPE string,
        text    TYPE string,
      END OF ty_issue,
      tt_issue TYPE STANDARD TABLE OF ty_issue WITH EMPTY KEY,
      "! 'X' found, ' ' not found, '?' view not readable
      ty_state TYPE c LENGTH 1.

    CONSTANTS:
      BEGIN OF c_issue,
        missing TYPE c LENGTH 8 VALUE 'MISSING',
        sales   TYPE c LENGTH 8 VALUE 'SALES',
        plant   TYPE c LENGTH 8 VALUE 'PLANT',
        sloc    TYPE c LENGTH 8 VALUE 'SLOC',
        batch   TYPE c LENGTH 8 VALUE 'BATCH',
        stock   TYPE c LENGTH 8 VALUE 'STOCK',
      END OF c_issue.

    CONSTANTS c_days         TYPE i VALUE 30.
    CONSTANTS c_max_orders   TYPE i VALUE 30.
    CONSTANTS c_max_products TYPE i VALUE 500.
    CONSTANTS c_max_list     TYPE i VALUE 20.

    METHODS constructor
      IMPORTING io_log TYPE REF TO /cia/cprx_cl_log.

    "! Determine parameters from Praxedo and S/4. iv_apply = X sets empty
    "! Parameters for which exactly one value was found
    METHODS discover
      IMPORTING iv_apply TYPE abap_bool DEFAULT abap_true.

    "! Check master data (read only); returns the number of findings
    METHODS check_masterdata
      RETURNING VALUE(rv_findings) TYPE i.

    "! Customer values (category CUSTOMIZING) as lines "CFG PARAM=VALUE" into the log
    METHODS export_config
      RETURNING VALUE(rv_count) TYPE i.

    "! Take over lines "PARAM=VALUE", only parameters of category CUSTOMIZING
    METHODS import_config
      IMPORTING it_lines        TYPE /cia/cprx_cl_config=>tt_values
      RETURNING VALUE(rv_count) TYPE i.

    "! Count values (public for unit tests)
    CLASS-METHODS add_count
      IMPORTING iv_value  TYPE csequence
      CHANGING  ct_counts TYPE tt_count.

    "! Values by frequency, e.g. "SVO1 (12), SVO2 (3)"
    CLASS-METHODS counts_text
      IMPORTING it_counts      TYPE tt_count
      RETURNING VALUE(rv_text) TYPE string.

    "! Split "PARAM=VALUE" or "CFG PARAM=VALUE"; parameter in upper case
    CLASS-METHODS parse_config_line
      IMPORTING iv_line        TYPE csequence
      RETURNING VALUE(rs_pair) TYPE /cia/cprx_cl_config=>ty_default.

    TYPES:
      BEGIN OF ty_ext_line,
        area        TYPE c LENGTH 20,
        class_name  TYPE c LENGTH 30,
        sequence    TYPE i,
        is_active   TYPE abap_bool,
        description TYPE c LENGTH 80,
      END OF ty_ext_line.

    "! Read export line "EXT area;class;sequence;active;description"
    "! (empty if the line is not an extension)
    CLASS-METHODS parse_extension_line
      IMPORTING iv_line        TYPE csequence
      RETURNING VALUE(rs_line) TYPE ty_ext_line.

    "! Hour or minute, internal or external (H, HR, MIN …)?
    CLASS-METHODS is_time_unit
      IMPORTING iv_unit          TYPE csequence
      RETURNING VALUE(rv_result) TYPE abap_bool.

  PRIVATE SECTION.
    DATA mo_log         TYPE REF TO /cia/cprx_cl_log.
    DATA mv_findings    TYPE i.
    DATA mt_unavailable TYPE /cia/cprx_cl_config=>tt_values.

    METHODS discover_event_type
      IMPORTING iv_apply TYPE abap_bool.
    METHODS discover_from_orders
      IMPORTING iv_apply TYPE abap_bool.
    METHODS propose
      IMPORTING iv_param  TYPE csequence
                it_counts TYPE tt_count
                iv_apply  TYPE abap_bool
                iv_what   TYPE csequence.

    METHODS check_employees.
    METHODS check_service_products.
    METHODS check_open_materials.
    METHODS check_catalog.
    METHODS check_product
      IMPORTING iv_product       TYPE csequence
                iv_sales_org     TYPE csequence OPTIONAL
                iv_channel       TYPE csequence OPTIONAL
                iv_plant         TYPE csequence OPTIONAL
                iv_sloc          TYPE csequence OPTIONAL
                iv_quantity      TYPE decfloat34 OPTIONAL
                iv_unit          TYPE csequence OPTIONAL
                iv_stock         TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(rt_issues) TYPE tt_issue.

    METHODS exists
      IMPORTING iv_view         TYPE csequence
                iv_where        TYPE csequence
      RETURNING VALUE(rv_state) TYPE ty_state.
    METHODS read_value
      IMPORTING iv_view         TYPE csequence
                iv_field        TYPE csequence
                iv_where        TYPE csequence
      EXPORTING ev_state        TYPE ty_state
      RETURNING VALUE(rv_value) TYPE string.
    METHODS sum_value
      IMPORTING iv_view         TYPE csequence
                iv_field        TYPE csequence
                iv_where        TYPE csequence
      EXPORTING ev_state        TYPE ty_state
      RETURNING VALUE(rv_value) TYPE decfloat34.
    METHODS unavailable
      IMPORTING iv_view TYPE csequence
                ix_sql  TYPE REF TO cx_root.

    METHODS finding
      IMPORTING iv_text TYPE csequence.

    CLASS-METHODS q
      IMPORTING iv_value         TYPE csequence
      RETURNING VALUE(rv_quoted) TYPE string.
ENDCLASS.

CLASS /cia/cprx_cl_preflight IMPLEMENTATION.

  METHOD constructor.
    mo_log = io_log.
  ENDMETHOD.

  METHOD add_count.
    DATA(lv_value) = condense( CONV string( iv_value ) ).
    CHECK lv_value IS NOT INITIAL.
    READ TABLE ct_counts ASSIGNING FIELD-SYMBOL(<ls_count>) WITH TABLE KEY value = lv_value.
    IF sy-subrc = 0.
      <ls_count>-count += 1.
    ELSE.
      INSERT VALUE #( value = lv_value count = 1 ) INTO TABLE ct_counts.
    ENDIF.
  ENDMETHOD.

  METHOD counts_text.
    DATA lt_sorted TYPE STANDARD TABLE OF ty_count WITH EMPTY KEY.
    lt_sorted = it_counts.
    SORT lt_sorted BY count DESCENDING value ASCENDING.
    LOOP AT lt_sorted INTO DATA(ls_count).
      rv_text = |{ rv_text }{ COND string( WHEN rv_text IS NOT INITIAL THEN `, ` ) }{ ls_count-value } ({ ls_count-count })|.
    ENDLOOP.
  ENDMETHOD.

  METHOD parse_config_line.
    DATA(lv_line) = shift_left( val = shift_right( val = CONV string( iv_line ) sub = ` ` ) sub = ` ` ).
    IF strlen( lv_line ) > 4 AND to_upper( substring( val = lv_line len = 4 ) ) = `CFG `.
      lv_line = shift_left( val = substring( val = lv_line off = 4 ) sub = ` ` ).
    ENDIF.
    DATA(lv_off) = find( val = lv_line sub = `=` ).
    CHECK lv_off > 0.
    rs_pair-param = to_upper( condense( substring( val = lv_line len = lv_off ) ) ).
    rs_pair-value = shift_left( val = shift_right( val = substring( val = lv_line off = lv_off + 1 ) sub = ` ` ) sub = ` ` ).
  ENDMETHOD.

  METHOD is_time_unit.
    rv_result = xsdbool( /cia/cprx_cl_mapper=>duration_seconds( iv_value = 1 iv_unit = iv_unit ) > 0 ).
  ENDMETHOD.

  METHOD q.
    rv_quoted = cl_abap_dyn_prg=>quote( to_upper( condense( CONV string( iv_value ) ) ) ).
  ENDMETHOD.

  METHOD discover.
    mo_log->info( |Determine parameters from Praxedo and the service orders of the last { c_days } days| ).
    discover_event_type( iv_apply ).
    discover_from_orders( iv_apply ).
  ENDMETHOD.

  METHOD discover_event_type.
    DATA lt_counts TYPE tt_count.
    TRY.
        DATA(lt_types) = NEW /cia/cprx_cl_praxedo_api( )->get_event_types( c_days ).
      CATCH /cia/cprx_cx_error INTO DATA(lx_error).
        mo_log->warning( |Event types not readable from Praxedo: { lx_error->get_text( ) }| ).
        RETURN.
    ENDTRY.
    LOOP AT lt_types INTO DATA(ls_type).
      INSERT VALUE #( value = ls_type-code count = ls_type-count ) INTO TABLE lt_counts.
    ENDLOOP.
    propose( iv_param  = /cia/cprx_cl_config=>c_param-prx_event_type
             it_counts = lt_counts
             iv_apply  = iv_apply
             iv_what   = |event types of the Praxedo events (last { c_days } days)| ).
  ENDMETHOD.

  METHOD discover_from_orders.
    DATA lt_types    TYPE tt_count.
    DATA lt_cats     TYPE tt_count.
    DATA lt_orgs     TYPE tt_count.
    DATA lt_channels TYPE tt_count.
    DATA(lv_read) = 0.
    DATA(lo_api)  = NEW /cia/cprx_cl_srvord_api( ).

    TRY.
        DATA(lt_ids) = lo_api->/cia/cprx_if_srvord_api~get_changed_service_orders(
                         utclong_add( val = utclong_current( ) days = 0 - c_days ) ).
      CATCH /cia/cprx_cx_error INTO DATA(lx_error).
        mo_log->warning( |Service orders not readable: { lx_error->get_text( ) }| ).
        RETURN.
    ENDTRY.

    " newest orders first
    SORT lt_ids DESCENDING.
    LOOP AT lt_ids INTO DATA(lv_id) TO c_max_orders.
      TRY.
          DATA(ls_so) = lo_api->/cia/cprx_if_srvord_api~get_service_order( lv_id ).
        CATCH /cia/cprx_cx_error ##NO_HANDLER.
          CONTINUE.
      ENDTRY.
      lv_read += 1.
      add_count( EXPORTING iv_value = ls_so-order_type    CHANGING ct_counts = lt_types ).
      add_count( EXPORTING iv_value = ls_so-sales_org     CHANGING ct_counts = lt_orgs ).
      add_count( EXPORTING iv_value = ls_so-distr_channel CHANGING ct_counts = lt_channels ).
      LOOP AT ls_so-items INTO DATA(ls_item) WHERE item_category IS NOT INITIAL.
        IF is_time_unit( ls_item-unit ) = abap_true.
          add_count( EXPORTING iv_value = ls_item-item_category CHANGING ct_counts = lt_cats ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.

    IF lv_read = 0.
      mo_log->info( |No service orders of the last { c_days } days found – order types, item categories and sales area not determined| ).
      RETURN.
    ENDIF.
    mo_log->info( |{ lv_read } service order(s) evaluated| ).

    " empty = all order types is allowed, therefore only a proposal
    propose( iv_param  = /cia/cprx_cl_config=>c_param-relevant_so_types
             it_counts = lt_types
             iv_apply  = abap_false
             iv_what   = `order types of the service orders` ).
    propose( iv_param  = /cia/cprx_cl_config=>c_param-main_item_cats
             it_counts = lt_cats
             iv_apply  = iv_apply
             iv_what   = `item categories with time unit (service items)` ).
    propose( iv_param  = /cia/cprx_cl_config=>c_param-check_sales_org
             it_counts = lt_orgs
             iv_apply  = iv_apply
             iv_what   = `sales organizations of the service orders` ).
    propose( iv_param  = /cia/cprx_cl_config=>c_param-check_distr_channel
             it_counts = lt_channels
             iv_apply  = iv_apply
             iv_what   = `distribution channels of the service orders` ).
  ENDMETHOD.

  METHOD propose.
    DATA(lv_current) = /cia/cprx_cl_config=>get( iv_param ).
    IF it_counts IS INITIAL.
      IF lv_current IS INITIAL.
        mo_log->info( |{ iv_param }: no proposal possible, no { iv_what } found| ).
      ENDIF.
      RETURN.
    ENDIF.

    DATA(lv_found) = counts_text( it_counts ).
    IF lv_current IS INITIAL.
      IF lines( it_counts ) = 1 AND iv_apply = abap_true.
        DATA(lv_value) = it_counts[ 1 ]-value.
        /cia/cprx_cl_config=>set( iv_param = iv_param iv_value = lv_value ).
        COMMIT WORK.
        mo_log->success( |{ iv_param } set automatically: { lv_value } (only value of the { iv_what })| ).
      ELSE.
        mo_log->warning( |CHECK: { iv_param } – proposal from { iv_what }: { lv_found }| ).
      ENDIF.
      RETURN.
    ENDIF.

    " maintained value: only cross-check, never overwrite
    LOOP AT /cia/cprx_cl_config=>get_list( iv_param ) INTO DATA(lv_entry).
      IF line_exists( it_counts[ value = to_upper( lv_entry ) ] ) OR line_exists( it_counts[ value = lv_entry ] ).
        RETURN.
      ENDIF.
    ENDLOOP.
    mo_log->warning( |CHECK: { iv_param } = { lv_current } does not occur in the { iv_what }. Found: { lv_found }| ).
  ENDMETHOD.

  METHOD check_masterdata.
    CLEAR mv_findings.
    mo_log->info( 'Master data check: employees, service products, material of open events, Praxedo products' ).
    check_employees( ).
    check_service_products( ).
    check_open_materials( ).
    check_catalog( ).
    IF mv_findings = 0.
      mo_log->success( 'Master data check without findings' ).
    ELSE.
      mo_log->warning( |Master data check: { mv_findings } finding(s), details in the lines "MASTERDATA"| ).
    ENDIF.
    rv_findings = mv_findings.
  ENDMETHOD.

  METHOD finding.
    mv_findings += 1.
    mo_log->warning( |MASTERDATA: { iv_text }| ).
  ENDMETHOD.

  METHOD check_employees.
    DATA lt_partners TYPE /cia/cprx_cl_config=>tt_values.
    DATA lv_partner  TYPE c LENGTH 10.

    DATA(lv_default) = condense( /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-default_srv_employee ) ).
    IF lv_default IS NOT INITIAL.
      APPEND lv_default TO lt_partners.
    ENDIF.
    LOOP AT /cia/cprx_cl_config=>get_list( /cia/cprx_cl_config=>c_param-technician_map ) INTO DATA(lv_pair).
      SPLIT lv_pair AT '=' INTO DATA(lv_agent) DATA(lv_mapped) ##NEEDED.
      lv_mapped = condense( lv_mapped ).
      IF lv_mapped IS NOT INITIAL AND NOT line_exists( lt_partners[ table_line = lv_mapped ] ).
        APPEND lv_mapped TO lt_partners.
      ENDIF.
    ENDLOOP.

    IF lt_partners IS INITIAL.
      finding( 'No executing employee maintained (DEFAULT_SRV_EMPLOYEE, TECHNICIAN_MAP) – posting not possible' ).
      RETURN.
    ENDIF.

    LOOP AT lt_partners INTO DATA(lv_bp).
      lv_partner = lv_bp.
      lv_partner = |{ lv_partner ALPHA = IN }|.
      SELECT SINGLE BusinessPartnerCategory FROM I_BusinessPartner
        WHERE BusinessPartner = @lv_partner
        INTO @DATA(lv_category).
      IF sy-subrc <> 0.
        finding( |Employee { lv_bp }: business partner does not exist| ).
        CONTINUE.
      ENDIF.
      IF lv_category <> '1'.
        finding( |Employee { lv_bp }: business partner is not a person (category { lv_category })| ).
        CONTINUE.
      ENDIF.
      IF exists( iv_view  = `I_BUSINESSPARTNERROLE`
                 iv_where = |BUSINESSPARTNER = { q( lv_partner ) } AND BUSINESSPARTNERROLE = 'BUP003'| ) = ' '.
        finding( |Employee { lv_bp }: business partner has no employee role (BUP003)| ).
      ENDIF.
    ENDLOOP.
    " The cost center of the employees is not readable via any released interface
    mo_log->info( |CHECK manually: cost center of the employees { concat_lines_of( table = lt_partners sep = `, ` ) } | &&
                  |in Manage Workforce (required for valuating the times via the activity type)| ).
  ENDMETHOD.

  METHOD check_service_products.
    DATA lt_products TYPE /cia/cprx_cl_config=>tt_values.
    DATA(lv_org)     = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-check_sales_org ).
    DATA(lv_channel) = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-check_distr_channel ).

    DATA(lv_default) = condense( /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-default_srv_product ) ).
    IF lv_default IS NOT INITIAL.
      APPEND lv_default TO lt_products.
    ENDIF.
    LOOP AT /cia/cprx_cl_config=>get_list( /cia/cprx_cl_config=>c_param-activity_products ) INTO DATA(lv_entry).
      SPLIT lv_entry AT '=' INTO DATA(lv_left) DATA(lv_right).
      DATA(lv_product) = condense( COND string( WHEN lv_right IS NOT INITIAL THEN lv_right ELSE lv_left ) ).
      IF lv_product IS NOT INITIAL AND NOT line_exists( lt_products[ table_line = lv_product ] ).
        APPEND lv_product TO lt_products.
      ENDIF.
    ENDLOOP.

    LOOP AT lt_products INTO lv_product.
      LOOP AT check_product( iv_product = lv_product iv_sales_org = lv_org iv_channel = lv_channel ) INTO DATA(ls_issue).
        finding( |Service product { ls_issue-text }| ).
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

  METHOD check_open_materials.
    TYPES:
      BEGIN OF ty_need,
        service_order TYPE c LENGTH 10,
        product       TYPE c LENGTH 40,
        plant         TYPE c LENGTH 4,
        sloc          TYPE c LENGTH 4,
        unit          TYPE c LENGTH 3,
        quantity      TYPE decfloat34,
      END OF ty_need,
      BEGIN OF ty_area,
        service_order TYPE c LENGTH 10,
        sales_org     TYPE c LENGTH 4,
        channel       TYPE c LENGTH 2,
      END OF ty_area.
    DATA lt_need  TYPE SORTED TABLE OF ty_need WITH UNIQUE KEY service_order product plant sloc unit.
    DATA lt_areas TYPE HASHED TABLE OF ty_area WITH UNIQUE KEY service_order.

    DATA(st)         = /cia/cprx_if_constants=>order_status.
    DATA(lv_plant)   = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-check_plant ).
    DATA(lv_sloc)    = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-check_storage_loc ).
    DATA(lv_org)     = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-check_sales_org ).
    DATA(lv_channel) = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-check_distr_channel ).

    SELECT o~service_order, m~product, m~quantity, m~quantity_unit, m~plant, m~storage_location
      FROM /cia/cprxmat AS m
      INNER JOIN /cia/cprxord AS o ON o~order_uuid = m~order_uuid
      WHERE m~is_posted = @abap_false
        AND ( o~status = @st-received OR o~status = @st-error )
      ORDER BY o~service_order, m~product
      INTO TABLE @DATA(lt_open)
      UP TO 500 ROWS.
    IF lt_open IS INITIAL.
      mo_log->info( 'Material of open events: no unposted materials' ).
      RETURN.
    ENDIF.

    " sum the required quantity per order, product, plant and storage location
    LOOP AT lt_open INTO DATA(ls_open).
      DATA(ls_need) = VALUE ty_need( service_order = ls_open-service_order
                                     product       = to_upper( ls_open-product )
                                     plant         = COND #( WHEN ls_open-plant IS NOT INITIAL THEN ls_open-plant ELSE lv_plant )
                                     sloc          = COND #( WHEN ls_open-storage_location IS NOT INITIAL
                                                             THEN ls_open-storage_location ELSE lv_sloc )
                                     unit          = ls_open-quantity_unit ).
      READ TABLE lt_need ASSIGNING FIELD-SYMBOL(<ls_need>)
           WITH TABLE KEY service_order = ls_need-service_order product = ls_need-product
                          plant = ls_need-plant sloc = ls_need-sloc unit = ls_need-unit.
      IF sy-subrc = 0.
        <ls_need>-quantity += ls_open-quantity.
      ELSE.
        ls_need-quantity = ls_open-quantity.
        INSERT ls_need INTO TABLE lt_need.
      ENDIF.
    ENDLOOP.

    " Sales area per service order, otherwise CHECK_SALES_ORG / CHECK_DISTR_CHANNEL
    DATA(lo_api) = NEW /cia/cprx_cl_srvord_api( ).
    LOOP AT lt_need INTO ls_need.
      IF NOT line_exists( lt_areas[ service_order = ls_need-service_order ] ).
        DATA(ls_area) = VALUE ty_area( service_order = ls_need-service_order sales_org = lv_org channel = lv_channel ).
        TRY.
            DATA(ls_so) = lo_api->/cia/cprx_if_srvord_api~get_service_order( ls_need-service_order ).
            IF ls_so-sales_org IS NOT INITIAL.
              ls_area-sales_org = ls_so-sales_org.
              ls_area-channel   = ls_so-distr_channel.
            ENDIF.
          CATCH /cia/cprx_cx_error ##NO_HANDLER.
        ENDTRY.
        INSERT ls_area INTO TABLE lt_areas.
      ENDIF.
      ls_area = lt_areas[ service_order = ls_need-service_order ].

      LOOP AT check_product( iv_product   = ls_need-product
                             iv_sales_org = ls_area-sales_org
                             iv_channel   = ls_area-channel
                             iv_plant     = ls_need-plant
                             iv_sloc      = ls_need-sloc
                             iv_quantity  = ls_need-quantity
                             iv_unit      = ls_need-unit
                             iv_stock     = abap_true ) INTO DATA(ls_issue).
        IF ls_issue-kind = c_issue-batch.
          mo_log->info( |Event { ls_need-service_order }: { ls_issue-text }| ).
        ELSE.
          finding( |Event { ls_need-service_order }: { ls_issue-text }| ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.
    mo_log->info( |Material of open events: { lines( lt_need ) } item(s) checked| ).
  ENDMETHOD.

  METHOD check_catalog.
    TYPES:
      BEGIN OF ty_group,
        kind     TYPE c LENGTH 8,
        count    TYPE i,
        products TYPE string,
      END OF ty_group.
    DATA lt_groups TYPE SORTED TABLE OF ty_group WITH UNIQUE KEY kind.

    DATA(lv_org)     = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-check_sales_org ).
    DATA(lv_channel) = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-check_distr_channel ).
    DATA(lv_plant)   = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-check_plant ).
    DATA(lv_sloc)    = /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-check_storage_loc ).
    IF lv_org IS INITIAL AND lv_plant IS INITIAL.
      mo_log->info( 'Praxedo products: check skipped (CHECK_SALES_ORG and CHECK_PLANT empty)' ).
      RETURN.
    ENDIF.

    SELECT product FROM /cia/cprxart
      WHERE praxedo_id <> ''
      ORDER BY product
      INTO TABLE @DATA(lt_products)
      UP TO @c_max_products ROWS.
    IF lt_products IS INITIAL.
      mo_log->info( 'Praxedo products: no products transferred yet' ).
      RETURN.
    ENDIF.

    LOOP AT lt_products INTO DATA(ls_product).
      LOOP AT check_product( iv_product   = ls_product-product
                             iv_sales_org = lv_org
                             iv_channel   = lv_channel
                             iv_plant     = lv_plant
                             iv_sloc      = lv_sloc ) INTO DATA(ls_issue).
        READ TABLE lt_groups ASSIGNING FIELD-SYMBOL(<ls_group>) WITH TABLE KEY kind = ls_issue-kind.
        IF sy-subrc <> 0.
          INSERT VALUE #( kind = ls_issue-kind ) INTO TABLE lt_groups ASSIGNING <ls_group>.
        ENDIF.
        <ls_group>-count += 1.
        IF <ls_group>-count <= c_max_list.
          <ls_group>-products = |{ <ls_group>-products }{ COND string( WHEN <ls_group>-count > 1 THEN `, ` ) }{ ls_issue-product }|.
        ENDIF.
      ENDLOOP.
    ENDLOOP.

    LOOP AT lt_groups INTO DATA(ls_group).
      DATA(lv_more) = COND string( WHEN ls_group-count > c_max_list THEN | … and { ls_group-count - c_max_list } more| ).
      DATA(lv_what) = SWITCH string( ls_group-kind
        WHEN c_issue-missing THEN `do not exist in S/4`
        WHEN c_issue-sales   THEN |without sales data for { lv_org }/{ lv_channel }|
        WHEN c_issue-plant   THEN |not created in plant { lv_plant }|
        WHEN c_issue-sloc    THEN |not created in storage location { lv_plant }/{ lv_sloc }|
        WHEN c_issue-batch   THEN `batch-managed (add the batch in the confirmation manually)`
        ELSE ls_group-kind ).
      DATA(lv_text) = |Praxedo products { lv_what }: { ls_group-count } – { ls_group-products }{ lv_more }|.
      IF ls_group-kind = c_issue-batch.
        mo_log->info( lv_text ).
      ELSE.
        finding( lv_text ).
      ENDIF.
    ENDLOOP.
    mo_log->info( |Praxedo products: { lines( lt_products ) } checked{ COND string( WHEN lines( lt_products ) = c_max_products
                                                                        THEN | (limit { c_max_products })| ) }| ).
  ENDMETHOD.

  METHOD check_product.
    DATA lv_product TYPE I_Product-Product.
    lv_product = to_upper( condense( CONV string( iv_product ) ) ).
    DATA(lv_name) = condense( CONV string( lv_product ) ).

    SELECT SINGLE BaseUnit FROM I_Product WHERE Product = @lv_product INTO @DATA(lv_base_unit).
    IF sy-subrc <> 0.
      APPEND VALUE #( kind = c_issue-missing product = lv_name text = |{ lv_name } does not exist in S/4| ) TO rt_issues.
      RETURN.
    ENDIF.
    DATA(lv_p) = q( lv_product ).

    IF iv_sales_org IS NOT INITIAL AND iv_channel IS NOT INITIAL.
      IF exists( iv_view  = `I_PRODUCTSALESDELIVERY`
                 iv_where = |PRODUCT = { lv_p } AND PRODUCTSALESORG = { q( iv_sales_org ) } | &&
                            |AND PRODUCTDISTRIBUTIONCHNL = { q( iv_channel ) }| ) = ' '.
        APPEND VALUE #( kind = c_issue-sales product = lv_name
                        text = |{ lv_name }: no sales data for { iv_sales_org }/{ iv_channel }| ) TO rt_issues.
      ENDIF.
    ENDIF.

    CHECK iv_plant IS NOT INITIAL.
    DATA lv_state TYPE ty_state.
    DATA(lv_batch) = read_value( EXPORTING iv_view  = `I_PRODUCTPLANTBASIC`
                                           iv_field = `ISBATCHMANAGEMENTREQUIRED`
                                           iv_where = |PRODUCT = { lv_p } AND PLANT = { q( iv_plant ) }|
                                 IMPORTING ev_state = lv_state ).
    IF lv_state = ' '.
      APPEND VALUE #( kind = c_issue-plant product = lv_name
                      text = |{ lv_name }: not created in plant { iv_plant }| ) TO rt_issues.
      RETURN.
    ENDIF.
    IF lv_state = 'X' AND lv_batch = 'X'.
      APPEND VALUE #( kind = c_issue-batch product = lv_name
                      text = |{ lv_name }: batch-managed – add the batch in the confirmation manually| ) TO rt_issues.
    ENDIF.

    CHECK iv_sloc IS NOT INITIAL.
    IF exists( iv_view  = `I_PRODUCTSTORAGELOCATIONBASIC`
               iv_where = |PRODUCT = { lv_p } AND PLANT = { q( iv_plant ) } AND STORAGELOCATION = { q( iv_sloc ) }| ) = ' '.
      APPEND VALUE #( kind = c_issue-sloc product = lv_name
                      text = |{ lv_name }: not created in storage location { iv_plant }/{ iv_sloc }| ) TO rt_issues.
      RETURN.
    ENDIF.

    CHECK iv_stock = abap_true.
    DATA(lv_stock) = sum_value( EXPORTING iv_view  = `I_MATERIALSTOCK_2`
                                          iv_field = `MATLWRHSSTKQTYINMATLBASEUNIT`
                                          iv_where = |MATERIAL = { lv_p } AND PLANT = { q( iv_plant ) } | &&
                                                     |AND STORAGELOCATION = { q( iv_sloc ) } AND INVENTORYSTOCKTYPE = '01'|
                                IMPORTING ev_state = lv_state ).
    CHECK lv_state <> '?'.
    " Quantity only comparable if it is in the base unit of measure
    DATA(lv_required) = COND decfloat34( WHEN iv_unit IS INITIAL OR iv_unit = lv_base_unit THEN iv_quantity ).
    IF lv_stock <= 0 OR lv_stock < lv_required.
      APPEND VALUE #( kind = c_issue-stock product = lv_name
                      text = |{ lv_name }: unrestricted stock in { iv_plant }/{ iv_sloc }: | &&
                             |{ lv_stock NUMBER = USER } { lv_base_unit }, required { iv_quantity NUMBER = USER } { iv_unit }| )
             TO rt_issues.
    ENDIF.
  ENDMETHOD.

  METHOD exists.
    IF line_exists( mt_unavailable[ table_line = to_upper( iv_view ) ] ).
      rv_state = '?'.
      RETURN.
    ENDIF.
    DATA(lv_from)  = CONV string( iv_view ).
    DATA(lv_where) = CONV string( iv_where ).
    TRY.
        SELECT SINGLE @abap_true FROM (lv_from) WHERE (lv_where) INTO @DATA(lv_found) ##NEEDED.
        rv_state = COND #( WHEN sy-subrc = 0 THEN 'X' ELSE ' ' ).
      CATCH cx_sy_dynamic_osql_error INTO DATA(lx_sql).
        rv_state = '?'.
        unavailable( iv_view = iv_view ix_sql = lx_sql ).
    ENDTRY.
  ENDMETHOD.

  METHOD read_value.
    DATA lv_value TYPE c LENGTH 40.
    ev_state = '?'.
    CHECK NOT line_exists( mt_unavailable[ table_line = to_upper( iv_view ) ] ).
    DATA(lv_from)  = CONV string( iv_view ).
    DATA(lv_field) = CONV string( iv_field ).
    DATA(lv_where) = CONV string( iv_where ).
    TRY.
        SELECT SINGLE (lv_field) FROM (lv_from) WHERE (lv_where) INTO @lv_value.
        ev_state = COND #( WHEN sy-subrc = 0 THEN 'X' ELSE ' ' ).
        rv_value = condense( lv_value ).
      CATCH cx_sy_dynamic_osql_error INTO DATA(lx_sql).
        unavailable( iv_view = iv_view ix_sql = lx_sql ).
    ENDTRY.
  ENDMETHOD.

  METHOD sum_value.
    ev_state = '?'.
    CHECK NOT line_exists( mt_unavailable[ table_line = to_upper( iv_view ) ] ).
    DATA(lv_from)  = CONV string( iv_view ).
    DATA(lv_list)  = |SUM( { iv_field } )|.
    DATA(lv_where) = CONV string( iv_where ).
    TRY.
        SELECT SINGLE (lv_list) FROM (lv_from) WHERE (lv_where) INTO @rv_value.
        ev_state = 'X'.
      CATCH cx_sy_dynamic_osql_error INTO DATA(lx_sql).
        unavailable( iv_view = iv_view ix_sql = lx_sql ).
    ENDTRY.
  ENDMETHOD.

  METHOD unavailable.
    APPEND to_upper( iv_view ) TO mt_unavailable.
    mo_log->warning( |Check via { iv_view } not possible ({ ix_sql->get_text( ) }) – please check manually| ).
  ENDMETHOD.

  METHOD export_config.
    SELECT param, value FROM /cia/cprxcfg ORDER BY param INTO TABLE @DATA(lt_rows).
    mo_log->info( 'Configuration export: copy the lines "CFG …" and enter them in P_CFG in the target system with P_MODE = M, one per line' ).
    LOOP AT lt_rows INTO DATA(ls_row).
      CHECK /cia/cprx_cl_config=>category( ls_row-param ) = /cia/cprx_cl_config=>c_category-customizing.
      mo_log->info( |CFG { condense( CONV string( ls_row-param ) ) }={ ls_row-value }| ).
      rv_count += 1.
    ENDLOOP.
    " Extension classes (admin app, tab "Extensions") – the classes themselves come by transport
    SELECT area, class_name, sequence, is_active, description FROM /cia/cprxenh
      ORDER BY area, sequence, class_name INTO TABLE @DATA(lt_ext).
    LOOP AT lt_ext INTO DATA(ls_ext).
      mo_log->info( |EXT { condense( CONV string( ls_ext-area ) ) };{ condense( CONV string( ls_ext-class_name ) ) };| &&
                    |{ ls_ext-sequence };{ ls_ext-is_active };{ ls_ext-description }| ).
    ENDLOOP.
    mo_log->success( |{ rv_count } customer value(s) and { lines( lt_ext ) } extension(s) exported | &&
                     |(technical parameters not included)| ).
  ENDMETHOD.

  METHOD parse_extension_line.
    DATA(lv_line) = condense( CONV string( iv_line ) ).
    CHECK strlen( lv_line ) > 4 AND to_upper( substring( val = lv_line len = 4 ) ) = `EXT `.
    SPLIT substring( val = lv_line off = 4 ) AT ';' INTO DATA(lv_area) DATA(lv_class) DATA(lv_seq) DATA(lv_active) DATA(lv_descr).
    rs_line = VALUE #( area        = to_upper( condense( lv_area ) )
                       class_name  = to_upper( condense( lv_class ) )
                       is_active   = xsdbool( to_upper( condense( lv_active ) ) = `X` )
                       description = condense( lv_descr ) ).
    TRY.
        rs_line-sequence = CONV i( condense( lv_seq ) ).
      CATCH cx_sy_conversion_error.
        rs_line-sequence = 0.
    ENDTRY.
  ENDMETHOD.

  METHOD import_config.
    DATA(lt_known) = /cia/cprx_cl_config=>get_defaults( ).
    LOOP AT it_lines INTO DATA(lv_line).
      CHECK condense( lv_line ) <> ``.
      " Extension class: create, or take over sequence/active/description
      DATA(ls_ext) = parse_extension_line( lv_line ).
      IF ls_ext-class_name IS NOT INITIAL.
        DATA lv_now TYPE timestampl.
        GET TIME STAMP FIELD lv_now.
        DATA(ls_check) = /cia/cprx_cl_extension=>check_class( ls_ext-class_name ).
        IF ls_ext-is_active = abap_true AND ls_check-ok = abap_false.
          mo_log->warning( |Import: { ls_ext-class_name } ({ ls_ext-area }) imported as inactive – { ls_check-message }| ).
          ls_ext-is_active = abap_false.
        ENDIF.
        SELECT SINGLE extension_uuid FROM /cia/cprxenh
          WHERE area = @ls_ext-area AND class_name = @ls_ext-class_name
          INTO @DATA(lv_ext_uuid).
        IF sy-subrc <> 0.
          TRY.
              lv_ext_uuid = cl_system_uuid=>create_uuid_x16_static( ).
            CATCH cx_uuid_error INTO DATA(lx_uuid).
              mo_log->warning( |Import: { ls_ext-class_name } not created – { lx_uuid->get_text( ) }| ).
              CONTINUE.
          ENDTRY.
        ENDIF.
        MODIFY /cia/cprxenh FROM @( VALUE #( extension_uuid        = lv_ext_uuid
                                            area                  = ls_ext-area
                                            class_name            = ls_ext-class_name
                                            sequence              = ls_ext-sequence
                                            is_active             = ls_ext-is_active
                                            description           = ls_ext-description
                                            check_status          = COND #( WHEN ls_check-ok = abap_true THEN 'S' ELSE 'E' )
                                            check_message         = ls_check-message
                                            created_by            = cl_abap_context_info=>get_user_technical_name( )
                                            created_at            = lv_now
                                            last_changed_by       = cl_abap_context_info=>get_user_technical_name( )
                                            last_changed_at       = lv_now
                                            local_last_changed_at = lv_now ) ).
        mo_log->success( |Import: extension { ls_ext-class_name } ({ ls_ext-area }, | &&
                         |{ COND string( WHEN ls_ext-is_active = abap_true THEN `active` ELSE `inactive` ) })| ).
        rv_count += 1.
        CLEAR lv_ext_uuid.
        CONTINUE.
      ENDIF.
      DATA(ls_pair) = parse_config_line( lv_line ).
      IF ls_pair-param IS INITIAL.
        mo_log->warning( |Import: line without PARAM=VALUE skipped: { lv_line }| ).
        CONTINUE.
      ENDIF.
      IF NOT line_exists( lt_known[ param = ls_pair-param ] ).
        mo_log->warning( |Import: parameter { ls_pair-param } unknown – skipped| ).
        CONTINUE.
      ENDIF.
      IF /cia/cprx_cl_config=>category( ls_pair-param ) <> /cia/cprx_cl_config=>c_category-customizing.
        mo_log->warning( |Import: { ls_pair-param } is a technical parameter – skipped| ).
        CONTINUE.
      ENDIF.
      DATA(lv_old) = /cia/cprx_cl_config=>get( ls_pair-param ).
      IF lv_old = ls_pair-value.
        CONTINUE.
      ENDIF.
      /cia/cprx_cl_config=>set( iv_param = ls_pair-param iv_value = ls_pair-value ).
      mo_log->success( |Import: { ls_pair-param } = { ls_pair-value } (before: { COND string( WHEN lv_old IS INITIAL THEN `empty` ELSE lv_old ) })| ).
      rv_count += 1.
    ENDLOOP.
    COMMIT WORK.
    mo_log->info( |Import: { rv_count } value(s) changed| ).
  ENDMETHOD.

ENDCLASS.
