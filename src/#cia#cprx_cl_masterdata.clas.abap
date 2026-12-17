CLASS /cia/cprx_cl_masterdata DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES tt_key TYPE STANDARD TABLE OF string WITH EMPTY KEY.

    METHODS constructor
      IMPORTING io_praxedo TYPE REF TO /cia/cprx_if_praxedo_api OPTIONAL.

    METHODS get_sap_product_groups
      RETURNING VALUE(rt_groups) TYPE /cia/cprx_if_praxedo_api=>tt_code.

    METHODS get_sap_equipment_types
      RETURNING VALUE(rt_types) TYPE /cia/cprx_if_praxedo_api=>tt_code.

    "! Send active product groups (it_keys empty = all active)
    METHODS send_product_groups
      IMPORTING it_keys         TYPE tt_key OPTIONAL
      RETURNING VALUE(rv_count) TYPE i
      RAISING   /cia/cprx_cx_error.

    METHODS send_equipment_types
      IMPORTING it_keys         TYPE tt_key OPTIONAL
      RETURNING VALUE(rv_count) TYPE i
      RAISING   /cia/cprx_cx_error.

    "! Result per entry from the bulk response (public for unit tests)
    METHODS result_for
      IMPORTING it_result        TYPE /cia/cprx_if_praxedo_api=>tt_id_result
                iv_key           TYPE csequence
      RETURNING VALUE(rs_result) TYPE /cia/cprx_a_syncresult.

    "! Send products (it_keys empty = all products of the configured product types)
    METHODS send_products
      IMPORTING it_keys         TYPE tt_key OPTIONAL
                io_log          TYPE REF TO /cia/cprx_cl_log OPTIONAL
      RETURNING VALUE(rv_count) TYPE i
      RAISING   /cia/cprx_cx_error.

  PRIVATE SECTION.
    TYPES tt_range TYPE RANGE OF char40.
    DATA mo_praxedo TYPE REF TO /cia/cprx_if_praxedo_api.

    METHODS to_range
      IMPORTING it_keys         TYPE tt_key
      RETURNING VALUE(rt_range) TYPE tt_range.

ENDCLASS.

CLASS /cia/cprx_cl_masterdata IMPLEMENTATION.

  METHOD constructor.
    mo_praxedo = COND #( WHEN io_praxedo IS BOUND THEN io_praxedo ELSE NEW /cia/cprx_cl_praxedo_api( ) ).
  ENDMETHOD.

  METHOD get_sap_product_groups.
    DATA(lv_language) = /cia/cprx_cl_mapper=>language( ).
    SELECT g~ProductGroup, t~ProductGroupName
      FROM I_ProductGroup_2 AS g
      LEFT OUTER JOIN I_ProductGroupText_2 AS t
        ON  t~ProductGroup = g~ProductGroup
        AND t~Language     = @lv_language
      INTO TABLE @DATA(lt_groups).
    rt_groups = VALUE #( FOR g IN lt_groups ( external_id = g-ProductGroup name = g-ProductGroupName ) ).
  ENDMETHOD.

  METHOD get_sap_equipment_types.
    " NOTE: released views for technical object types in the Business
    " check in the Accelerator Hub (names here: I_TechnicalObjectType/-Text)
    DATA(lv_language) = /cia/cprx_cl_mapper=>language( ).
    SELECT o~TechnicalObjectType, t~TechnicalObjectTypeDesc
      FROM I_TechnicalObjectType AS o
      LEFT OUTER JOIN I_TechnicalObjectTypeText AS t
        ON  t~TechnicalObjectType = o~TechnicalObjectType
        AND t~Language            = @lv_language
      INTO TABLE @DATA(lt_types).
    rt_types = VALUE #( FOR o IN lt_types ( external_id = o-TechnicalObjectType name = o-TechnicalObjectTypeDesc ) ).
  ENDMETHOD.

  METHOD send_product_groups.
    DATA lt_exec TYPE TABLE FOR ACTION IMPORT /cia/cprx_r_productgroup\\ProductGroup~setSyncResult.
    DATA lt_result TYPE /cia/cprx_if_praxedo_api=>tt_id_result.
    DATA(lr_keys) = to_range( it_keys ).

    SELECT ProductGroup, ProductGroupName FROM /cia/cprx_r_productgroup
      WHERE IsActive = @abap_true AND ProductGroup IN @lr_keys
      INTO TABLE @DATA(lt_groups).
    CHECK lt_groups IS NOT INITIAL.

    " Extensions per group; errors of a group stop only that group
    DATA lt_payload TYPE /cia/cprx_if_praxedo_api=>tt_code.
    DATA lt_ext_errors TYPE /cia/cprx_if_praxedo_api=>tt_id_result.
    LOOP AT lt_groups INTO DATA(ls_group).
      DATA(ls_code) = VALUE /cia/cprx_if_praxedo_api=>ty_code( external_id = ls_group-ProductGroup
                                                               name        = ls_group-ProductGroupName ).
      TRY.
          /cia/cprx_cl_extension=>product_group( EXPORTING is_context       = VALUE #( product_group = ls_group-ProductGroup )
                                                 CHANGING  cs_product_group = ls_code ).
          APPEND ls_code TO lt_payload.
        CATCH /cia/cprx_cx_error INTO DATA(lx_ext).
          APPEND VALUE #( external_id = ls_group-ProductGroup error = lx_ext->get_text( ) ) TO lt_ext_errors.
      ENDTRY.
    ENDLOOP.

    TRY.
        IF lt_payload IS NOT INITIAL.
          lt_result = mo_praxedo->upsert_product_groups( lt_payload ).
        ENDIF.
      CATCH /cia/cprx_cx_error INTO DATA(lx_error).
        lt_result = VALUE #( FOR pg IN lt_payload ( external_id = pg-external_id error = lx_error->get_text( ) ) ).
    ENDTRY.
    APPEND LINES OF lt_ext_errors TO lt_result.

    lt_exec = VALUE #( FOR g IN lt_groups ( ProductGroup = g-ProductGroup
                                            %param       = result_for( it_result = lt_result iv_key = g-ProductGroup ) ) ).
    MODIFY ENTITIES OF /cia/cprx_r_productgroup
      ENTITY ProductGroup EXECUTE setSyncResult FROM lt_exec
      FAILED DATA(ls_failed) ##NEEDED.
    COMMIT ENTITIES.

    IF lx_error IS BOUND.
      RAISE EXCEPTION lx_error.
    ENDIF.
    rv_count = lines( lt_groups ).
  ENDMETHOD.

  METHOD send_equipment_types.
    DATA lt_exec TYPE TABLE FOR ACTION IMPORT /cia/cprx_r_equipmenttype\\EquipmentType~setSyncResult.
    DATA lt_result TYPE /cia/cprx_if_praxedo_api=>tt_id_result.
    DATA(lr_keys) = to_range( it_keys ).

    SELECT EquipmentType, EquipmentTypeName FROM /cia/cprx_r_equipmenttype
      WHERE IsActive = @abap_true AND EquipmentType IN @lr_keys
      INTO TABLE @DATA(lt_types).
    CHECK lt_types IS NOT INITIAL.

    " Extensions per type; errors of a type stop only that type
    DATA lt_payload TYPE /cia/cprx_if_praxedo_api=>tt_code.
    DATA lt_ext_errors TYPE /cia/cprx_if_praxedo_api=>tt_id_result.
    LOOP AT lt_types INTO DATA(ls_type).
      DATA(ls_code) = VALUE /cia/cprx_if_praxedo_api=>ty_code( external_id = ls_type-EquipmentType
                                                               name        = ls_type-EquipmentTypeName ).
      TRY.
          /cia/cprx_cl_extension=>equipment_type( EXPORTING is_context        = VALUE #( equipment_type = ls_type-EquipmentType )
                                                  CHANGING  cs_equipment_type = ls_code ).
          APPEND ls_code TO lt_payload.
        CATCH /cia/cprx_cx_error INTO DATA(lx_ext).
          APPEND VALUE #( external_id = ls_type-EquipmentType error = lx_ext->get_text( ) ) TO lt_ext_errors.
      ENDTRY.
    ENDLOOP.

    TRY.
        IF lt_payload IS NOT INITIAL.
          lt_result = mo_praxedo->upsert_equipment_types( lt_payload ).
        ENDIF.
      CATCH /cia/cprx_cx_error INTO DATA(lx_error).
        lt_result = VALUE #( FOR pt IN lt_payload ( external_id = pt-external_id error = lx_error->get_text( ) ) ).
    ENDTRY.
    APPEND LINES OF lt_ext_errors TO lt_result.

    lt_exec = VALUE #( FOR t IN lt_types ( EquipmentType = t-EquipmentType
                                           %param        = result_for( it_result = lt_result iv_key = t-EquipmentType ) ) ).
    MODIFY ENTITIES OF /cia/cprx_r_equipmenttype
      ENTITY EquipmentType EXECUTE setSyncResult FROM lt_exec
      FAILED DATA(ls_failed) ##NEEDED.
    COMMIT ENTITIES.

    IF lx_error IS BOUND.
      RAISE EXCEPTION lx_error.
    ENDIF.
    rv_count = lines( lt_types ).
  ENDMETHOD.

  METHOD send_products.
    TYPES tt_type_range TYPE RANGE OF char4.
    DATA lt_create TYPE TABLE FOR CREATE /cia/cprx_r_product\\Product.
    DATA lt_exec   TYPE TABLE FOR ACTION IMPORT /cia/cprx_r_product\\Product~setSyncResult.
    DATA lt_result TYPE /cia/cprx_if_praxedo_api=>tt_id_result.
    DATA lv_errors TYPE i.

    DATA(lr_products) = to_range( it_keys ).
    DATA(lr_types)    = VALUE tt_type_range( FOR ty IN /cia/cprx_cl_config=>get_list( /cia/cprx_cl_config=>c_param-product_types )
                                             ( sign = 'I' option = 'EQ' low = ty ) ).
    DATA(lv_language) = /cia/cprx_cl_mapper=>language( ).
    " at least 1 -> no endless loop on misconfiguration
    DATA(lv_size)     = /cia/cprx_cl_config=>get_int( iv_param = /cia/cprx_cl_config=>c_param-package_size iv_min = 1 ).

    SELECT p~Product, p~ProductGroup, p~BaseUnit, d~ProductDescription
      FROM I_Product AS p
      LEFT OUTER JOIN I_ProductDescription AS d
        ON  d~Product  = p~Product
        AND d~Language = @lv_language
      WHERE p~Product             IN @lr_products
        AND p~ProductType         IN @lr_types
        AND p~IsMarkedForDeletion  = @abap_false
      ORDER BY p~Product
      INTO TABLE @DATA(lt_products).

    SELECT Product FROM /cia/cprx_r_product INTO TABLE @DATA(lt_existing).
    SORT lt_existing BY Product.

    " Log: which extension classes run (area PRODUCT incl. ALL)
    IF io_log IS BOUND.
      DATA(lt_ext) = /cia/cprx_cl_extension=>instances( /cia/cprx_if_extension=>area-product ).
      io_log->info( |{ lines( lt_products ) } products selected; extensions PRODUCT: | &&
                    COND string( WHEN lt_ext IS INITIAL THEN `none active`
                                 ELSE concat_lines_of( table = VALUE /cia/cprx_cl_ext_class_vh=>tt_name( FOR e IN lt_ext ( e-class_name ) ) sep = `, ` ) ) ).
    ENDIF.

    DATA(lv_from) = 1.
    WHILE lv_from <= lines( lt_products ).
      DATA(lv_to) = nmin( val1 = lv_from + lv_size - 1 val2 = lines( lt_products ) ).
      CLEAR: lt_create, lt_exec, lt_result.

      " 1) Package to Praxedo; extensions per product (errors stop only this product)
      DATA lt_payload TYPE /cia/cprx_if_praxedo_api=>tt_product.
      DATA lt_ext_errors TYPE /cia/cprx_if_praxedo_api=>tt_id_result.
      CLEAR: lt_payload, lt_ext_errors.
      LOOP AT lt_products INTO DATA(ls_source) FROM lv_from TO lv_to.
        DATA(ls_payload) = VALUE /cia/cprx_if_praxedo_api=>ty_product( external_id = ls_source-Product
                                                                       name        = ls_source-ProductDescription
                                                                       group_id    = ls_source-ProductGroup
                                                                       unit        = ls_source-BaseUnit ).
        TRY.
            /cia/cprx_cl_extension=>product( EXPORTING is_context = VALUE #( product       = ls_source-Product
                                                                             product_group = ls_source-ProductGroup )
                                             CHANGING  cs_product = ls_payload ).
            APPEND ls_payload TO lt_payload.
          CATCH /cia/cprx_cx_error INTO DATA(lx_ext).
            lv_errors += 1.
            IF io_log IS BOUND.
              io_log->error( |Product { ls_source-Product }: { lx_ext->get_text( ) }| ).
            ENDIF.
            APPEND VALUE #( external_id = ls_source-Product error = lx_ext->get_text( ) ) TO lt_ext_errors.
        ENDTRY.
      ENDLOOP.
      TRY.
          IF lt_payload IS NOT INITIAL.
            lt_result = mo_praxedo->upsert_products( lt_payload ).
          ENDIF.
        CATCH /cia/cprx_cx_error INTO DATA(lx_error).
          lv_errors += 1.
          IF io_log IS BOUND.
            io_log->error( |Product package { lv_from }-{ lv_to }: { lx_error->get_text( ) }| ).
          ENDIF.
          lt_result = VALUE #( FOR pl IN lt_payload ( external_id = pl-external_id error = lx_error->get_text( ) ) ).
      ENDTRY.
      APPEND LINES OF lt_ext_errors TO lt_result.

      " 2) Update sync status in the RAP BO (create new products)
      DO lv_to - lv_from + 1 TIMES.
        DATA(ls_product) = lt_products[ lv_from + sy-index - 1 ].
        READ TABLE lt_existing WITH KEY Product = ls_product-Product BINARY SEARCH TRANSPORTING NO FIELDS.
        IF sy-subrc <> 0.
          " Status is read-only; it is set right afterwards via setSyncResult
          APPEND VALUE #( %cid = |P{ sy-index }| Product = ls_product-Product ) TO lt_create.
        ENDIF.
        APPEND VALUE #( Product = ls_product-Product
                        %param  = result_for( it_result = lt_result iv_key = ls_product-Product ) ) TO lt_exec.
      ENDDO.

      IF lt_create IS NOT INITIAL.
        MODIFY ENTITIES OF /cia/cprx_r_product
          ENTITY Product CREATE FIELDS ( Product ) WITH lt_create
          FAILED DATA(ls_create_failed) ##NEEDED.
        COMMIT ENTITIES.
      ENDIF.

      MODIFY ENTITIES OF /cia/cprx_r_product
        ENTITY Product EXECUTE setSyncResult FROM lt_exec
        FAILED DATA(ls_exec_failed) ##NEEDED.
      COMMIT ENTITIES.

      rv_count += lv_to - lv_from + 1.
      lv_from = lv_to + 1.
    ENDWHILE.

    IF lv_errors > 0 AND it_keys IS NOT INITIAL.
      /cia/cprx_cx_error=>raise( 'Product could not be transferred to Praxedo' ).
    ENDIF.
  ENDMETHOD.

  METHOD to_range.
    rt_range = VALUE #( FOR k IN it_keys ( sign = 'I' option = 'EQ' low = k ) ).
  ENDMETHOD.

  METHOD result_for.
    " If Praxedo returns no single results (empty response = bulk ok),
    " every entry counts as transferred; if only this entry is missing -> error.
    READ TABLE it_result INTO DATA(ls_result) WITH KEY external_id = CONV string( iv_key ).
    IF sy-subrc <> 0 AND it_result IS NOT INITIAL.
      rs_result = VALUE #( Status = /cia/cprx_if_constants=>sync_status-error MessageText = 'No response from Praxedo for this entry' ).
    ELSEIF ls_result-error IS NOT INITIAL.
      rs_result = VALUE #( Status = /cia/cprx_if_constants=>sync_status-error MessageText = ls_result-error ).
    ELSE.
      rs_result = VALUE #( PraxedoId   = COND #( WHEN ls_result-id IS NOT INITIAL THEN ls_result-id ELSE iv_key )
                           Status      = /cia/cprx_if_constants=>sync_status-sent
                           MessageText = '' ).
    ENDIF.
  ENDMETHOD.

ENDCLASS.
