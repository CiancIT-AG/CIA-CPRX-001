CLASS ltcl_srvord_dates DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS parses_v2_epoch           FOR TESTING.
    METHODS parses_v2_with_offset     FOR TESTING.
    METHODS parses_iso                FOR TESTING.
    METHODS writes_v2                 FOR TESTING.
    METHODS error_uses_errordetails FOR TESTING.
    METHODS error_falls_back_to_raw FOR TESTING.
    METHODS order_item_json         FOR TESTING.
ENDCLASS.

CLASS ltcl_srvord_dates IMPLEMENTATION.
  METHOD order_item_json.
    DATA(lv_json) = /cia/cprx_cl_srvord_api=>build_order_item_json(
      iv_service_order = '8000000017'
      is_item          = VALUE #( product = 'SP001' quantity = 11 unit = `PC` item_category = 'SVR1' ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = `{"ServiceOrder":"8000000017","Product":"SP001","Quantity":"11","QuantityUnit":"PC","ServiceOrderItemCategory":"SVR1"}`
      act = lv_json ).
    lv_json = /cia/cprx_cl_srvord_api=>build_order_item_json(
      iv_service_order = '8000000017'
      is_item          = VALUE #( product = 'FG0512' quantity = '1.5' unit = `KG` ) ).
    cl_abap_unit_assert=>assert_char_np( act = lv_json exp = '*ServiceOrderItemCategory*' ).
  ENDMETHOD.

  METHOD error_uses_errordetails.
    DATA(lv_json) = `{"error":{"code":"/IWBEP/CM_MGW_RT/022","message":{"lang":"en","value":"MESSAGE"},` &&
                    `"innererror":{"errordetails":[` &&
                    `{"code":"/IWBEP/CX_MGW_BUSI_EXCEPTION","message":"MESSAGE","severity":"error"},` &&
                    `{"code":"CRM_SRV/123","message":"Note","severity":"info"},` &&
                    `{"code":"CRM_SRV/042","message":"Product not allowed","severity":"error"}]}}}`.
    cl_abap_unit_assert=>assert_equals( exp = `Product not allowed | Note`
                                        act = /cia/cprx_cl_srvord_api=>odata_error_text( lv_json ) ).
  ENDMETHOD.

  METHOD error_falls_back_to_raw.
    cl_abap_unit_assert=>assert_equals( exp = `Internal Server Error`
                                        act = /cia/cprx_cl_srvord_api=>odata_error_text( `Internal Server Error` ) ).
  ENDMETHOD.

  METHOD parses_v2_epoch.
    cl_abap_unit_assert=>assert_equals(
      exp = CONV utclong( '1970-01-01T00:00:00' )
      act = /cia/cprx_cl_srvord_api=>parse_v2_date( `/Date(0)/` ) ).
  ENDMETHOD.

  METHOD parses_v2_with_offset.
    cl_abap_unit_assert=>assert_equals(
      exp = CONV utclong( '2023-11-14T22:13:20' )
      act = /cia/cprx_cl_srvord_api=>parse_v2_date( `/Date(1700000000000+0000)/` ) ).
  ENDMETHOD.

  METHOD parses_iso.
    cl_abap_unit_assert=>assert_equals(
      exp = CONV utclong( '2026-11-24T08:00:00' )
      act = /cia/cprx_cl_srvord_api=>parse_v2_date( `2026-11-24T08:00:00Z` ) ).
  ENDMETHOD.

  METHOD writes_v2.
    cl_abap_unit_assert=>assert_equals(
      exp = `/Date(1700000000000)/`
      act = /cia/cprx_cl_srvord_api=>to_v2_date( CONV utclong( '2023-11-14T22:13:20' ) ) ).
  ENDMETHOD.
ENDCLASS.
CLASS ltcl_srvord_custom DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS json_fields_quoted_and_raw FOR TESTING.
ENDCLASS.

CLASS ltcl_srvord_custom IMPLEMENTATION.
  METHOD json_fields_quoted_and_raw.
    cl_abap_unit_assert=>assert_equals(
      exp = `,"YY1_PraxedoRef_SCH":"PX \"1\"","YY1_Km_SCH":48211,"YY1_Empty_SCH":null`
      act = /cia/cprx_cl_srvord_api=>json_fields( VALUE #( ( name = `YY1_PraxedoRef_SCH` value = `PX "1"` )
                                                           ( name = `YY1_Km_SCH` value = `48211` raw = abap_true )
                                                           ( name = `YY1_Empty_SCH` raw = abap_true ) ) ) ).
  ENDMETHOD.
ENDCLASS.
