"! Reads the active extension classes (/CIA/CPRXENH), creates them dynamically
"! and calls them per area. Stores custom fields of the event (/CIA/CPRXFLD).
CLASS /cia/cprx_cl_extension DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    CONSTANTS c_interface TYPE string VALUE `/CIA/CPRX_IF_EXTENSION`.

    CONSTANTS:
      BEGIN OF direction,
        outbound TYPE c LENGTH 1 VALUE 'O',
        inbound  TYPE c LENGTH 1 VALUE 'I',
      END OF direction.

    TYPES:
      BEGIN OF ty_check,
        ok      TYPE abap_bool,
        message TYPE string,
      END OF ty_check,

      BEGIN OF ty_instance,
        class_name TYPE string,
        ref        TYPE REF TO /cia/cprx_if_extension,
      END OF ty_instance,
      tt_instance TYPE STANDARD TABLE OF ty_instance WITH EMPTY KEY.

    "! Check class: exists, can be instantiated, implements the interface
    CLASS-METHODS check_class
      IMPORTING iv_class        TYPE csequence
      RETURNING VALUE(rs_check) TYPE ty_check.

    "! Active instances of an area (incl. area ALL), in sequence
    CLASS-METHODS instances
      IMPORTING iv_area             TYPE csequence
      RETURNING VALUE(rt_instances) TYPE tt_instance
      RAISING   /cia/cprx_cx_error.

    "! For unit tests: fixed instances per area instead of the registry (empty = reset)
    CLASS-METHODS set_test_instances
      IMPORTING iv_area      TYPE csequence
                it_instances TYPE tt_instance.

    CLASS-METHODS refresh.

    CLASS-METHODS customer
      IMPORTING is_context  TYPE /cia/cprx_if_extension=>ty_context
      CHANGING  cs_customer TYPE /cia/cprx_if_extension=>ty_customer
      RAISING   /cia/cprx_cx_error.

    CLASS-METHODS location
      IMPORTING is_context  TYPE /cia/cprx_if_extension=>ty_context
      CHANGING  cs_location TYPE /cia/cprx_if_extension=>ty_location
      RAISING   /cia/cprx_cx_error.

    CLASS-METHODS equipment
      IMPORTING is_context   TYPE /cia/cprx_if_extension=>ty_context
      CHANGING  cs_equipment TYPE /cia/cprx_if_extension=>ty_equipment
      RAISING   /cia/cprx_cx_error.

    CLASS-METHODS equipment_type
      IMPORTING is_context        TYPE /cia/cprx_if_extension=>ty_context
      CHANGING  cs_equipment_type TYPE /cia/cprx_if_extension=>ty_code
      RAISING   /cia/cprx_cx_error.

    CLASS-METHODS product
      IMPORTING is_context TYPE /cia/cprx_if_extension=>ty_context
      CHANGING  cs_product TYPE /cia/cprx_if_extension=>ty_product
      RAISING   /cia/cprx_cx_error.

    CLASS-METHODS product_group
      IMPORTING is_context       TYPE /cia/cprx_if_extension=>ty_context
      CHANGING  cs_product_group TYPE /cia/cprx_if_extension=>ty_code
      RAISING   /cia/cprx_cx_error.

    CLASS-METHODS order
      IMPORTING is_context TYPE /cia/cprx_if_extension=>ty_context
      CHANGING  cs_order   TYPE /cia/cprx_if_extension=>ty_order
      RAISING   /cia/cprx_cx_error.

    CLASS-METHODS inbound
      IMPORTING is_context TYPE /cia/cprx_if_extension=>ty_context
      CHANGING  cs_order   TYPE /cia/cprx_if_extension=>ty_completed_order
      RAISING   /cia/cprx_cx_error.

    CLASS-METHODS before_posting
      IMPORTING is_context      TYPE /cia/cprx_if_extension=>ty_context
                it_fields       TYPE /cia/cprx_if_extension=>tt_custom_field
      CHANGING  cs_confirmation TYPE /cia/cprx_if_extension=>ty_confirmation
      RAISING   /cia/cprx_cx_error.

    CLASS-METHODS after_posting
      IMPORTING is_context      TYPE /cia/cprx_if_extension=>ty_context
                it_fields       TYPE /cia/cprx_if_extension=>tt_custom_field
                is_confirmation TYPE /cia/cprx_if_extension=>ty_confirmation
      RAISING   /cia/cprx_cx_error.

    "! Replace the custom fields of an event per direction (without COMMIT)
    CLASS-METHODS save_fields
      IMPORTING iv_order_uuid TYPE sysuuid_x16
                iv_direction  TYPE c
                it_fields     TYPE /cia/cprx_if_extension=>tt_custom_field.

    "! Stored custom fields of an event (both directions)
    CLASS-METHODS read_fields
      IMPORTING iv_order_uuid    TYPE sysuuid_x16
      RETURNING VALUE(rt_fields) TYPE /cia/cprx_if_extension=>tt_custom_field.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_cache,
        area      TYPE string,
        instances TYPE tt_instance,
      END OF ty_cache.
    CLASS-DATA gt_cache TYPE HASHED TABLE OF ty_cache WITH UNIQUE KEY area.
    CLASS-DATA gt_test  TYPE HASHED TABLE OF ty_cache WITH UNIQUE KEY area.

    "! Report errors of an extension class uniformly
    CLASS-METHODS fail
      IMPORTING iv_class    TYPE csequence
                iv_area     TYPE csequence
                ix_previous TYPE REF TO cx_root
      RAISING   /cia/cprx_cx_error.
ENDCLASS.

CLASS /cia/cprx_cl_extension IMPLEMENTATION.

  METHOD check_class.
    DATA lo_object TYPE REF TO object.
    DATA(lv_class) = to_upper( condense( CONV string( iv_class ) ) ).
    IF lv_class IS INITIAL.
      rs_check-message = `Class is missing`.
      RETURN.
    ENDIF.

    TRY.
        CREATE OBJECT lo_object TYPE (lv_class).
      CATCH cx_sy_create_object_error INTO DATA(lx_create).
        rs_check-message = |Class { lv_class } not found, not active or not instantiable | &&
                           |(public constructor without mandatory parameters required): { lx_create->get_text( ) }|.
        RETURN.
      CATCH cx_root INTO DATA(lx_constructor).
        rs_check-message = |Constructor of { lv_class } reports an error: { lx_constructor->get_text( ) }|.
        RETURN.
    ENDTRY.

    TRY.
        DATA(lo_extension) = CAST /cia/cprx_if_extension( lo_object ).
      CATCH cx_sy_move_cast_error.
        rs_check-message = |Class { lv_class } does not implement { c_interface }|.
        RETURN.
    ENDTRY.
    IF lo_extension IS BOUND.
      rs_check = VALUE #( ok = abap_true message = |Class { lv_class } is ready| ).
    ENDIF.
  ENDMETHOD.

  METHOD instances.
    DATA(lv_area) = to_upper( condense( CONV string( iv_area ) ) ).

    " Unit tests: fixed instances
    IF gt_test IS NOT INITIAL.
      rt_instances = VALUE #( gt_test[ area = lv_area ]-instances OPTIONAL ).
      RETURN.
    ENDIF.

    READ TABLE gt_cache INTO DATA(ls_cache) WITH TABLE KEY area = lv_area.
    IF sy-subrc = 0.
      rt_instances = ls_cache-instances.
      RETURN.
    ENDIF.

    " Kill switch: EXT_ACTIVE empty -> no extensions
    IF to_upper( condense( /cia/cprx_cl_config=>get( /cia/cprx_cl_config=>c_param-ext_active ) ) ) = `X`.
      DATA(lv_all) = CONV /cia/cprxenh-area( /cia/cprx_if_extension=>area-all ).
      DATA(lv_db_area) = CONV /cia/cprxenh-area( lv_area ).
      SELECT class_name, area FROM /cia/cprxenh
        WHERE is_active = @abap_true
          AND ( area = @lv_db_area OR area = @lv_all )
        ORDER BY sequence, class_name
        INTO TABLE @DATA(lt_registry).

      LOOP AT lt_registry INTO DATA(ls_registry).
        DATA(lv_class) = to_upper( condense( CONV string( ls_registry-class_name ) ) ).
        CHECK NOT line_exists( rt_instances[ class_name = lv_class ] ).
        DATA lo_object TYPE REF TO object.
        CLEAR lo_object.
        TRY.
            CREATE OBJECT lo_object TYPE (lv_class).
            APPEND VALUE #( class_name = lv_class ref = CAST /cia/cprx_if_extension( lo_object ) ) TO rt_instances.
          CATCH cx_root INTO DATA(lx_error).
            " Maintained as active but not usable: abort the operation instead of skipping silently
            fail( iv_class = lv_class iv_area = lv_area ix_previous = lx_error ).
        ENDTRY.
      ENDLOOP.
    ENDIF.

    INSERT VALUE #( area = lv_area instances = rt_instances ) INTO TABLE gt_cache.
  ENDMETHOD.

  METHOD set_test_instances.
    DATA(lv_area) = to_upper( condense( CONV string( iv_area ) ) ).
    DELETE gt_test WHERE area = lv_area.
    IF it_instances IS NOT INITIAL.
      INSERT VALUE #( area = lv_area instances = it_instances ) INTO TABLE gt_test.
    ENDIF.
    CLEAR gt_cache.
  ENDMETHOD.

  METHOD refresh.
    CLEAR: gt_cache, gt_test.
  ENDMETHOD.

  METHOD fail.
    DATA(lv_text) = |Extension { iv_class } ({ iv_area }): { ix_previous->get_text( ) }|.
    " An error of the customer class repeats on retry; our own message keeps its classification
    DATA(lv_permanent) = abap_true.
    IF ix_previous IS INSTANCE OF /cia/cprx_cx_error.
      lv_permanent = CAST /cia/cprx_cx_error( ix_previous )->mv_permanent.
    ENDIF.
    /cia/cprx_cx_error=>raise( iv_text = lv_text iv_permanent = lv_permanent ix_previous = ix_previous ).
  ENDMETHOD.

  METHOD customer.
    LOOP AT instances( /cia/cprx_if_extension=>area-customer ) INTO DATA(ls_instance).
      TRY.
          ls_instance-ref->map_customer( EXPORTING is_context  = VALUE #( BASE is_context area = /cia/cprx_if_extension=>area-customer )
                                         CHANGING  cs_customer = cs_customer ).
        CATCH cx_root INTO DATA(lx_error).
          fail( iv_class = ls_instance-class_name iv_area = /cia/cprx_if_extension=>area-customer ix_previous = lx_error ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD location.
    LOOP AT instances( /cia/cprx_if_extension=>area-location ) INTO DATA(ls_instance).
      TRY.
          ls_instance-ref->map_location( EXPORTING is_context  = VALUE #( BASE is_context area = /cia/cprx_if_extension=>area-location )
                                         CHANGING  cs_location = cs_location ).
        CATCH cx_root INTO DATA(lx_error).
          fail( iv_class = ls_instance-class_name iv_area = /cia/cprx_if_extension=>area-location ix_previous = lx_error ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD equipment.
    LOOP AT instances( /cia/cprx_if_extension=>area-equipment ) INTO DATA(ls_instance).
      TRY.
          ls_instance-ref->map_equipment( EXPORTING is_context   = VALUE #( BASE is_context area = /cia/cprx_if_extension=>area-equipment )
                                          CHANGING  cs_equipment = cs_equipment ).
        CATCH cx_root INTO DATA(lx_error).
          fail( iv_class = ls_instance-class_name iv_area = /cia/cprx_if_extension=>area-equipment ix_previous = lx_error ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD equipment_type.
    LOOP AT instances( /cia/cprx_if_extension=>area-equipment_type ) INTO DATA(ls_instance).
      TRY.
          ls_instance-ref->map_equipment_type(
            EXPORTING is_context        = VALUE #( BASE is_context area = /cia/cprx_if_extension=>area-equipment_type )
            CHANGING  cs_equipment_type = cs_equipment_type ).
        CATCH cx_root INTO DATA(lx_error).
          fail( iv_class = ls_instance-class_name iv_area = /cia/cprx_if_extension=>area-equipment_type ix_previous = lx_error ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD product.
    LOOP AT instances( /cia/cprx_if_extension=>area-product ) INTO DATA(ls_instance).
      TRY.
          ls_instance-ref->map_product( EXPORTING is_context = VALUE #( BASE is_context area = /cia/cprx_if_extension=>area-product )
                                        CHANGING  cs_product = cs_product ).
        CATCH cx_root INTO DATA(lx_error).
          fail( iv_class = ls_instance-class_name iv_area = /cia/cprx_if_extension=>area-product ix_previous = lx_error ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD product_group.
    LOOP AT instances( /cia/cprx_if_extension=>area-product_group ) INTO DATA(ls_instance).
      TRY.
          ls_instance-ref->map_product_group(
            EXPORTING is_context       = VALUE #( BASE is_context area = /cia/cprx_if_extension=>area-product_group )
            CHANGING  cs_product_group = cs_product_group ).
        CATCH cx_root INTO DATA(lx_error).
          fail( iv_class = ls_instance-class_name iv_area = /cia/cprx_if_extension=>area-product_group ix_previous = lx_error ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD order.
    LOOP AT instances( /cia/cprx_if_extension=>area-order ) INTO DATA(ls_instance).
      TRY.
          ls_instance-ref->map_order( EXPORTING is_context = VALUE #( BASE is_context area = /cia/cprx_if_extension=>area-order )
                                      CHANGING  cs_order   = cs_order ).
        CATCH cx_root INTO DATA(lx_error).
          fail( iv_class = ls_instance-class_name iv_area = /cia/cprx_if_extension=>area-order ix_previous = lx_error ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD inbound.
    LOOP AT instances( /cia/cprx_if_extension=>area-inbound ) INTO DATA(ls_instance).
      TRY.
          ls_instance-ref->map_inbound( EXPORTING is_context = VALUE #( BASE is_context area = /cia/cprx_if_extension=>area-inbound )
                                        CHANGING  cs_order   = cs_order ).
        CATCH cx_root INTO DATA(lx_error).
          fail( iv_class = ls_instance-class_name iv_area = /cia/cprx_if_extension=>area-inbound ix_previous = lx_error ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD before_posting.
    LOOP AT instances( /cia/cprx_if_extension=>area-posting ) INTO DATA(ls_instance).
      TRY.
          ls_instance-ref->before_posting(
            EXPORTING is_context      = VALUE #( BASE is_context area = /cia/cprx_if_extension=>area-posting )
                      it_fields       = it_fields
            CHANGING  cs_confirmation = cs_confirmation ).
        CATCH cx_root INTO DATA(lx_error).
          fail( iv_class = ls_instance-class_name iv_area = /cia/cprx_if_extension=>area-posting ix_previous = lx_error ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD after_posting.
    LOOP AT instances( /cia/cprx_if_extension=>area-posting ) INTO DATA(ls_instance).
      TRY.
          ls_instance-ref->after_posting(
            is_context      = VALUE #( BASE is_context area = /cia/cprx_if_extension=>area-posting )
            it_fields       = it_fields
            is_confirmation = is_confirmation ).
        CATCH cx_root INTO DATA(lx_error).
          fail( iv_class = ls_instance-class_name iv_area = /cia/cprx_if_extension=>area-posting ix_previous = lx_error ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD save_fields.
    DATA lt_rows TYPE STANDARD TABLE OF /cia/cprxfld WITH EMPTY KEY.
    DATA lv_now  TYPE timestampl.
    GET TIME STAMP FIELD lv_now.

    DELETE FROM /cia/cprxfld WHERE order_uuid = @iv_order_uuid AND direction = @iv_direction.
    LOOP AT it_fields INTO DATA(ls_field) WHERE key IS NOT INITIAL.
      " Key unique per direction: last value wins
      DATA(lv_key) = CONV /cia/cprxfld-field_key( ls_field-key ).
      DELETE lt_rows WHERE field_key = lv_key.
      APPEND VALUE #( order_uuid  = iv_order_uuid
                      direction   = iv_direction
                      field_key   = lv_key
                      field_value = substring( val = ls_field-value len = nmin( val1 = strlen( ls_field-value ) val2 = 1333 ) )
                      target      = to_upper( ls_field-target )
                      changed_at  = lv_now ) TO lt_rows.
    ENDLOOP.
    IF lt_rows IS NOT INITIAL.
      INSERT /cia/cprxfld FROM TABLE @lt_rows.
    ENDIF.
  ENDMETHOD.

  METHOD read_fields.
    SELECT field_key, field_value, target FROM /cia/cprxfld
      WHERE order_uuid = @iv_order_uuid
      ORDER BY direction, field_key
      INTO TABLE @DATA(lt_rows).
    rt_fields = VALUE #( FOR r IN lt_rows ( key = r-field_key value = r-field_value target = r-target ) ).
  ENDMETHOD.

ENDCLASS.
