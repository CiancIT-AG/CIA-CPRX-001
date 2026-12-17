CLASS ltcl_praxedo_mapping DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS sample_event RETURNING VALUE(rv_xml) TYPE string.
    METHODS maps_code_status_order    FOR TESTING RAISING cx_static_check.
    METHODS maps_used_items           FOR TESTING RAISING cx_static_check.
    METHODS takes_completion_date     FOR TESTING RAISING cx_static_check.
    METHODS finds_uuid_by_key         FOR TESTING RAISING cx_static_check.
    METHODS finds_uuid_by_pattern     FOR TESTING RAISING cx_static_check.
    METHODS order_code_maps_order_only FOR TESTING RAISING cx_static_check.
    METHODS praxedo_number_has_no_order FOR TESTING RAISING cx_static_check.
    METHODS foreign_code_has_no_order FOR TESTING RAISING cx_static_check.
    METHODS path_has_no_double_slash  FOR TESTING.
ENDCLASS.

CLASS ltcl_praxedo_mapping IMPLEMENTATION.
  METHOD sample_event.
    rv_xml = `<soap:Envelope xmlns:soap="http://www.w3.org/2003/05/soap-envelope"><soap:Body>` &&
             `<ns2:getEventsResponse xmlns:ns2="http://ws.praxedo.com/v6/businessEvent"><return><resultCode>0</resultCode>` &&
             `<entities><completionData>` &&
             `<lifecycleTransitionDates><date>2026-11-20T09:00:00.000+01:00</date><name>STARTED</name></lifecycleTransitionDates>` &&
             `<lifecycleTransitionDates><date>2026-11-20T11:30:00.000+01:00</date><name>COMPLETED</name></lifecycleTransitionDates>` &&
             `<usedItems><booked>false</booked><id>MAT-1</id><ordered>false</ordered><quantity>2.0</quantity><storeId>1010/0001</storeId></usedItems>` &&
             `<usedItems><booked>false</booked><id>MAT-2</id><ordered>false</ordered><quantity>0.5</quantity></usedItems>` &&
             `</completionData><coreData><anomaly>false</anomaly><priority>0</priority></coreData>` &&
             `<extensions><key>other</key><value>x</value></extensions>` &&
             `<extensions><key>businessEvent.uuid</key><value>19aebf92-5d8b-4f2d-9a07-c30f07aff26e</value></extensions>` &&
             `<id>8000000123-10</id><status>VALIDATED</status></entities>` &&
             `</return></ns2:getEventsResponse></soap:Body></soap:Envelope>`.
  ENDMETHOD.

  METHOD maps_code_status_order.
    DATA(lo_xml)   = /cia/cprx_cl_xml=>parse_string( sample_event( ) ).
    DATA(ls_order) = /cia/cprx_cl_praxedo_api=>map_event( io_xml = lo_xml iv_node = lo_xml->find( `entities` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `8000000123-10` act = ls_order-id ).
    cl_abap_unit_assert=>assert_equals( exp = `VALIDATED`     act = ls_order-status ).
    cl_abap_unit_assert=>assert_equals( exp = `8000000123`    act = ls_order-service_order ).
    cl_abap_unit_assert=>assert_equals( exp = `10`            act = ls_order-service_order_item ).
  ENDMETHOD.

  METHOD maps_used_items.
    DATA(lo_xml)   = /cia/cprx_cl_xml=>parse_string( sample_event( ) ).
    DATA(ls_order) = /cia/cprx_cl_praxedo_api=>map_event( io_xml = lo_xml iv_node = lo_xml->find( `entities` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( ls_order-materials ) ).
    DATA(ls_first) = ls_order-materials[ 1 ].
    cl_abap_unit_assert=>assert_equals( exp = `MAT-1` act = ls_first-product ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( 2 ) act = ls_first-quantity ).
    cl_abap_unit_assert=>assert_equals( exp = `1010` act = ls_first-plant ).
    cl_abap_unit_assert=>assert_equals( exp = `0001` act = ls_first-storage_location ).
    cl_abap_unit_assert=>assert_initial( ls_order-materials[ 2 ]-plant ).
  ENDMETHOD.

  METHOD takes_completion_date.
    DATA(lo_xml)   = /cia/cprx_cl_xml=>parse_string( sample_event( ) ).
    DATA(ls_order) = /cia/cprx_cl_praxedo_api=>map_event( io_xml = lo_xml iv_node = lo_xml->find( `entities` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `2026-11-20T10:30:00Z` act = ls_order-completed_at ).
  ENDMETHOD.

  METHOD finds_uuid_by_key.
    DATA(lo_xml) = /cia/cprx_cl_xml=>parse_string( sample_event( ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = `19aebf92-5d8b-4f2d-9a07-c30f07aff26e`
      act = /cia/cprx_cl_praxedo_api=>extract_uuid( io_xml = lo_xml iv_node = lo_xml->find( `entities` ) iv_key = `uuid` ) ).
  ENDMETHOD.

  METHOD finds_uuid_by_pattern.
    " Key does not match -> UUID pattern in any extension
    DATA(lo_xml) = /cia/cprx_cl_xml=>parse_string( sample_event( ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = `19aebf92-5d8b-4f2d-9a07-c30f07aff26e`
      act = /cia/cprx_cl_praxedo_api=>extract_uuid( io_xml = lo_xml iv_node = lo_xml->find( `entities` ) iv_key = `reportId` ) ).
  ENDMETHOD.

  METHOD path_has_no_double_slash.
    " Arrangement path "/" + relative path = "/eTech/…", never "//eTech/…"
    cl_abap_unit_assert=>assert_equals( exp = `eTech/services/cxf/v6/BusinessEventManager`
                                        act = /cia/cprx_cl_praxedo_api=>relative_path( `/eTech/services/cxf/v6/BusinessEventManager` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `eTech/rest/api/v1/workOrder/uuid:1/render`
                                        act = /cia/cprx_cl_praxedo_api=>relative_path( `//eTech/rest/api/v1//workOrder/uuid:1/render` ) ).
  ENDMETHOD.

  METHOD order_code_maps_order_only.
    DATA(lo_xml)   = /cia/cprx_cl_xml=>parse_string( replace( val = sample_event( ) sub = `8000000123-10` with = `8000000123` ) ).
    DATA(ls_order) = /cia/cprx_cl_praxedo_api=>map_event( io_xml = lo_xml iv_node = lo_xml->find( `entities` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `8000000123` act = ls_order-service_order ).
    cl_abap_unit_assert=>assert_initial( ls_order-service_order_item ).
  ENDMETHOD.

  METHOD praxedo_number_has_no_order.
    DATA(lo_xml)   = /cia/cprx_cl_xml=>parse_string( replace( val = sample_event( ) sub = `8000000123-10` with = `4000068` ) ).
    DATA(ls_order) = /cia/cprx_cl_praxedo_api=>map_event( io_xml = lo_xml iv_node = lo_xml->find( `entities` ) ).
    cl_abap_unit_assert=>assert_initial( ls_order-service_order ).
  ENDMETHOD.

  METHOD foreign_code_has_no_order.
    DATA(lo_xml)   = /cia/cprx_cl_xml=>parse_string( replace( val = sample_event( ) sub = `8000000123-10` with = `PX-4711` ) ).
    DATA(ls_order) = /cia/cprx_cl_praxedo_api=>map_event( io_xml = lo_xml iv_node = lo_xml->find( `entities` ) ).
    cl_abap_unit_assert=>assert_initial( ls_order-service_order ).
  ENDMETHOD.
ENDCLASS.
CLASS ltcl_praxedo_custom DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS event_with_fields RETURNING VALUE(rv_xml) TYPE string.
    METHODS reads_selected_report_fields FOR TESTING RAISING cx_static_check.
    METHODS reads_all_report_fields      FOR TESTING RAISING cx_static_check.
    METHODS no_fields_without_filter     FOR TESTING RAISING cx_static_check.
    METHODS reads_event_extensions       FOR TESTING RAISING cx_static_check.
    METHODS location_attributes_in_order FOR TESTING.
    METHODS event_extensions_in_order    FOR TESTING.
    METHODS empty_value_is_sent          FOR TESTING.
    METHODS unknown_target_is_rejected   FOR TESTING.
ENDCLASS.

CLASS ltcl_praxedo_custom IMPLEMENTATION.
  METHOD event_with_fields.
    rv_xml = `<soap:Envelope xmlns:soap="http://www.w3.org/2003/05/soap-envelope"><soap:Body>` &&
             `<ns2:getEventsResponse xmlns:ns2="http://ws.praxedo.com/v6/businessEvent"><return><resultCode>0</resultCode>` &&
             `<entities><completionData>` &&
             `<fields><id>MILEAGE</id><value>48211</value></fields>` &&
             `<fields><id>CONDITION</id><valueCode>OK</valueCode></fields>` &&
             `<fields><id>FOTO</id><binaryData>AAEC</binaryData></fields>` &&
             `</completionData><id>8000000123-10</id><status>COMPLETED</status></entities>` &&
             `</return></ns2:getEventsResponse></soap:Body></soap:Envelope>`.
  ENDMETHOD.

  METHOD reads_selected_report_fields.
    DATA(lo_xml)   = /cia/cprx_cl_xml=>parse_string( event_with_fields( ) ).
    DATA(ls_order) = /cia/cprx_cl_praxedo_api=>map_event( io_xml    = lo_xml
                                                          iv_node   = lo_xml->find( `entities` )
                                                          iv_fields = `mileage, CONDITION` ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( ls_order-custom_fields ) ).
    cl_abap_unit_assert=>assert_equals( exp = `48211` act = ls_order-custom_fields[ key = `MILEAGE` ]-value ).
    " without value: code of the selection
    cl_abap_unit_assert=>assert_equals( exp = `OK` act = ls_order-custom_fields[ key = `CONDITION` ]-value ).
    cl_abap_unit_assert=>assert_equals( exp = `REPORT` act = ls_order-custom_fields[ 1 ]-target ).
  ENDMETHOD.

  METHOD reads_all_report_fields.
    DATA(lo_xml)   = /cia/cprx_cl_xml=>parse_string( event_with_fields( ) ).
    DATA(ls_order) = /cia/cprx_cl_praxedo_api=>map_event( io_xml    = lo_xml
                                                          iv_node   = lo_xml->find( `entities` )
                                                          iv_fields = `*` ).
    " Photo (binary data only) with empty value
    cl_abap_unit_assert=>assert_equals( exp = 3 act = lines( ls_order-custom_fields ) ).
    cl_abap_unit_assert=>assert_initial( ls_order-custom_fields[ key = `FOTO` ]-value ).
  ENDMETHOD.

  METHOD no_fields_without_filter.
    DATA(lo_xml)   = /cia/cprx_cl_xml=>parse_string( event_with_fields( ) ).
    DATA(ls_order) = /cia/cprx_cl_praxedo_api=>map_event( io_xml = lo_xml iv_node = lo_xml->find( `entities` ) ).
    cl_abap_unit_assert=>assert_initial( ls_order-custom_fields ).
  ENDMETHOD.

  METHOD reads_event_extensions.
    DATA(lv_xml) = `<soap:Envelope xmlns:soap="http://www.w3.org/2003/05/soap-envelope"><soap:Body>` &&
                   `<ns2:getEventsResponse xmlns:ns2="http://ws.praxedo.com/v6/businessEvent"><return><resultCode>0</resultCode>` &&
                   `<entities><coreData><description>X</description>` &&
                   `<extensions><key>uuid</key><value>0f8fad5b-d9cb-469f-a165-70867728950e</value></extensions>` &&
                   `<extensions><key>SAP_ORDER</key><value>8000000123/10</value></extensions></coreData>` &&
                   `<extensions><key>CUSTOMER_PRIO</key><value>A</value></extensions>` &&
                   `<id>8000000123-10</id>` &&
                   `<qualificationData><extensions><key>SKILL</key><value>KAELTE</value></extensions><type><id>W</id></type></qualificationData>` &&
                   `<status>COMPLETED</status></entities>` &&
                   `</return></ns2:getEventsResponse></soap:Body></soap:Envelope>`.
    DATA(lo_xml)   = /cia/cprx_cl_xml=>parse_string( lv_xml ).
    DATA(ls_order) = /cia/cprx_cl_praxedo_api=>map_event( io_xml = lo_xml iv_node = lo_xml->find( `entities` ) ).
    " The UUID key of the adapter is not one of the custom fields
    cl_abap_unit_assert=>assert_equals( exp = 3 act = lines( ls_order-custom_fields ) ).
    cl_abap_unit_assert=>assert_equals( exp = `CORE`          act = ls_order-custom_fields[ key = `SAP_ORDER` ]-target ).
    cl_abap_unit_assert=>assert_equals( exp = `EVENT`         act = ls_order-custom_fields[ key = `CUSTOMER_PRIO` ]-target ).
    cl_abap_unit_assert=>assert_equals( exp = `QUALIFICATION` act = ls_order-custom_fields[ key = `SKILL` ]-target ).
  ENDMETHOD.

  METHOD location_attributes_in_order.
    DATA(lv_xml) = /cia/cprx_cl_praxedo_api=>location_xml( VALUE #(
                     external_id   = `0022100001-0022100001`
                     name          = `Domestic Customer CH 1`
                     customer_id   = `0022100001`
                     address       = VALUE #( street = `Station Road 20` country = `CH` )
                     custom_fields = VALUE #( ( key = `CF_LOCATION` value = `Gate 3` )
                                              ( key = `ERP_REGION`  value = `BE` target = `extension` ) ) ) ).
    " WSDL order: country, customAttributes, customer, extensions, id
    cl_abap_unit_assert=>assert_char_cp(
      act = lv_xml
      exp = |*<country>CH</country><customAttributes><key>CF_LOCATION</key><value>Gate 3</value></customAttributes>| &&
            |<customer>0022100001</customer><extensions><key>ERP_REGION</key><value>BE</value></extensions><id>*| ).
  ENDMETHOD.

  METHOD event_extensions_in_order.
    DATA(lv_xml) = /cia/cprx_cl_praxedo_api=>event_xml(
                     is_order    = VALUE #( description   = `Maintenance`
                                            custom_fields = VALUE #( ( key = `A` value = `1` )
                                                                     ( key = `B` value = `2` target = `QUALIFICATION` )
                                                                     ( key = `C` value = `3` target = `EVENT` ) ) )
                     iv_code     = `8000000123`
                     iv_type     = `WARTUNG`
                     iv_duration = 60 ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_xml
                                         exp = |*<description>Maintenance</description><extensions><key>A</key>*<priority>*| ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_xml
                                         exp = |*</coreData><extensions><key>C</key><value>3</value></extensions><id>8000000123</id>*| ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_xml
                                         exp = |*<qualificationData><extensions><key>B</key><value>2</value></extensions><type>*| ).
  ENDMETHOD.

  METHOD empty_value_is_sent.
    DATA(lv_xml) = /cia/cprx_cl_praxedo_api=>custom_xml( it_fields  = VALUE #( ( key = `EMPTY` ) )
                                                         iv_element = `customAttributes`
                                                         iv_target  = `ATTRIBUTE`
                                                         iv_default = `ATTRIBUTE` ).
    cl_abap_unit_assert=>assert_equals( exp = `<customAttributes><key>EMPTY</key><value/></customAttributes>` act = lv_xml ).
  ENDMETHOD.

  METHOD unknown_target_is_rejected.
    TRY.
        /cia/cprx_cl_praxedo_api=>check_targets( it_fields  = VALUE #( ( key = `X` value = `1` target = `CORE` ) )
                                                 iv_allowed = `ATTRIBUTE,EXTENSION`
                                                 iv_context = `Location 1` ).
        cl_abap_unit_assert=>fail( 'Target CORE is not allowed for master data' ).
      CATCH /cia/cprx_cx_error INTO DATA(lx_error).
        cl_abap_unit_assert=>assert_char_cp( act = lx_error->get_text( ) exp = '*Location 1*CORE*' ).
        cl_abap_unit_assert=>assert_true( lx_error->mv_permanent ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
