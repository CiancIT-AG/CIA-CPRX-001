CLASS /cia/cprx_cl_mapper DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    METHODS customer
      IMPORTING iv_customer        TYPE char10
      RETURNING VALUE(rs_customer) TYPE /cia/cprx_if_praxedo_api=>ty_customer
      RAISING   /cia/cprx_cx_error.

    METHODS location
      IMPORTING iv_ship_to         TYPE char10
                iv_sold_to         TYPE char10
                iv_customer_id     TYPE string
      RETURNING VALUE(rs_location) TYPE /cia/cprx_if_praxedo_api=>ty_location
      RAISING   /cia/cprx_cx_error.

    METHODS equipment
      IMPORTING iv_equipment        TYPE char18
                iv_customer_id      TYPE string
                iv_location_id      TYPE string
      RETURNING VALUE(rs_equipment) TYPE /cia/cprx_if_praxedo_api=>ty_equipment
      RAISING   /cia/cprx_cx_error.

    CLASS-METHODS to_iso
      IMPORTING iv_value        TYPE utclong
      RETURNING VALUE(rv_value) TYPE string.

    "! Timestamp readable in the user's time zone, e.g. "25.11.2026 20:00:54 CET"
    CLASS-METHODS to_display
      IMPORTING iv_value       TYPE utclong
      RETURNING VALUE(rv_text) TYPE string.

    "! like to_display, input in ISO format (Praxedo, configuration)
    CLASS-METHODS iso_to_display
      IMPORTING iv_value       TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    "! Convert duration between hour and minute units (H, HR, HUR, STD <-> MIN);
    "! other units: value unchanged
    CLASS-METHODS convert_duration
      IMPORTING iv_value        TYPE decfloat34
                iv_from         TYPE csequence
                iv_to           TYPE csequence
      RETURNING VALUE(rv_value) TYPE decfloat34.

    "! Duration in seconds for time units (hour, minute); 0 for other units
    CLASS-METHODS duration_seconds
      IMPORTING iv_value          TYPE decfloat34
                iv_unit           TYPE csequence
      RETURNING VALUE(rv_seconds) TYPE decfloat34.

    "! External unit of measure (e.g. PC, HR from an SAP API) -> internal code (e.g. ST, H),
    "! as tables and Fiori apps expect it; already internal/unknown values stay
    CLASS-METHODS internal_unit
      IMPORTING iv_unit        TYPE csequence
      RETURNING VALUE(rv_unit) TYPE string.

    "! Internal unit of measure (e.g. ST, H) -> external format of the logon language (e.g. PC, HR),
    "! as the OData V2 APIs expect it; already external/unknown values stay
    CLASS-METHODS external_unit
      IMPORTING iv_unit        TYPE csequence
      RETURNING VALUE(rv_unit) TYPE string.

    CLASS-METHODS from_iso
      IMPORTING iv_value        TYPE string
      RETURNING VALUE(rv_value) TYPE utclong.

    CLASS-METHODS language
      RETURNING VALUE(rv_language) TYPE spras.
ENDCLASS.

CLASS /cia/cprx_cl_mapper IMPLEMENTATION.

  METHOD customer.
    " OData returns numbers without leading zeros (external format)
    DATA(lv_customer) = CONV char10( |{ iv_customer ALPHA = IN }| ).
    SELECT SINGLE Customer, CustomerName, StreetName, PostalCode, CityName, Country, TelephoneNumber1
      FROM I_Customer
      WHERE Customer = @lv_customer
      INTO @DATA(ls_customer).
    IF sy-subrc <> 0.
      /cia/cprx_cx_error=>raise( iv_text = |Customer { iv_customer } not found| iv_permanent = abap_true ).
    ENDIF.

    rs_customer = VALUE #( external_id = ls_customer-Customer
                           name        = ls_customer-CustomerName
                           phone       = ls_customer-TelephoneNumber1
                           address     = VALUE #( street   = ls_customer-StreetName
                                                  zip_code = ls_customer-PostalCode
                                                  city     = ls_customer-CityName
                                                  country  = ls_customer-Country ) ).
  ENDMETHOD.

  METHOD location.
    " Location = address of the ship-to party (fallback sold-to party)
    DATA(lv_partner) = COND char10( WHEN iv_ship_to IS NOT INITIAL THEN iv_ship_to ELSE iv_sold_to ).
    lv_partner = |{ lv_partner ALPHA = IN }|.
    DATA(lv_sold_to) = CONV char10( |{ iv_sold_to ALPHA = IN }| ).
    DATA(ls_customer) = customer( lv_partner ).

    rs_location = VALUE #( external_id = |{ lv_sold_to }-{ lv_partner }|
                           name        = ls_customer-name
                           customer_id = iv_customer_id
                           address     = ls_customer-address ).
  ENDMETHOD.

  METHOD equipment.
    DATA(lv_equipment) = CONV char18( |{ iv_equipment ALPHA = IN }| ).
    SELECT SINGLE Equipment, TechnicalObjectType, SerialNumber
      FROM I_Equipment
      WHERE Equipment = @lv_equipment
      INTO @DATA(ls_equipment).
    IF sy-subrc <> 0.
      /cia/cprx_cx_error=>raise( iv_text = |Equipment { iv_equipment } not found| iv_permanent = abap_true ).
    ENDIF.

    DATA(lv_language) = language( ).
    SELECT SINGLE EquipmentName
      FROM I_EquipmentText
      WHERE Equipment = @lv_equipment
        AND Language  = @lv_language
      INTO @DATA(lv_name).

    rs_equipment = VALUE #( external_id   = ls_equipment-Equipment
                            name          = COND #( WHEN lv_name IS NOT INITIAL THEN lv_name ELSE ls_equipment-Equipment )
                            serial_number = ls_equipment-SerialNumber
                            type_id       = ls_equipment-TechnicalObjectType
                            customer_id   = iv_customer_id
                            location_id   = iv_location_id ).
  ENDMETHOD.

  METHOD to_iso.
    CHECK iv_value IS NOT INITIAL.
    rv_value = |{ substring( val = |{ iv_value TIMESTAMP = ISO }| len = 19 ) }Z|.
  ENDMETHOD.

  METHOD to_display.
    DATA lv_tz   TYPE c LENGTH 6.
    DATA lv_date TYPE d.
    DATA lv_time TYPE t.
    CHECK iv_value IS NOT INITIAL.
    TRY.
        lv_tz = cl_abap_context_info=>get_user_time_zone( ).
      CATCH cx_abap_context_info_error.
        CLEAR lv_tz.
    ENDTRY.
    IF lv_tz IS INITIAL.
      lv_tz = 'UTC'.
    ENDIF.
    CONVERT UTCLONG iv_value TIME ZONE lv_tz INTO DATE lv_date TIME lv_time.
    IF sy-subrc <> 0.
      lv_tz = 'UTC'.
      CONVERT UTCLONG iv_value TIME ZONE lv_tz INTO DATE lv_date TIME lv_time.
    ENDIF.
    rv_text = |{ lv_date+6(2) }.{ lv_date+4(2) }.{ lv_date(4) } | &&
              |{ lv_time(2) }:{ lv_time+2(2) }:{ lv_time+4(2) } { condense( lv_tz ) }|.
  ENDMETHOD.

  METHOD convert_duration.
    DATA(lv_from) = to_upper( condense( CONV string( iv_from ) ) ).
    DATA(lv_to)   = to_upper( condense( CONV string( iv_to ) ) ).
    DATA(lv_from_hours) = xsdbool( lv_from = `H` OR lv_from = `HR` OR lv_from = `HUR` OR lv_from = `STD` ).
    DATA(lv_to_hours)   = xsdbool( lv_to = `H` OR lv_to = `HR` OR lv_to = `HUR` OR lv_to = `STD` ).
    rv_value = iv_value.
    IF lv_from_hours = abap_true AND lv_to = `MIN`.
      rv_value = round( val = iv_value * 60 dec = 0 ).
    ELSEIF lv_from = `MIN` AND lv_to_hours = abap_true.
      rv_value = round( val = iv_value / 60 dec = 3 ).
    ENDIF.
  ENDMETHOD.

  METHOD duration_seconds.
    DATA(lv_unit) = to_upper( condense( CONV string( iv_unit ) ) ).
    IF lv_unit = `H` OR lv_unit = `HR` OR lv_unit = `HUR` OR lv_unit = `STD`.
      rv_seconds = round( val = iv_value * 3600 dec = 0 ).
    ELSEIF lv_unit = `MIN`.
      rv_seconds = round( val = iv_value * 60 dec = 0 ).
    ENDIF.
  ENDMETHOD.

  METHOD internal_unit.
    rv_unit = condense( CONV string( iv_unit ) ).
    CHECK rv_unit IS NOT INITIAL.
    " already an internal code? then unchanged
    SELECT SINGLE @abap_true FROM I_UnitOfMeasure WHERE UnitOfMeasure = @rv_unit INTO @DATA(lv_is_internal).
    IF sy-subrc = 0.
      RETURN.
    ENDIF.
    SELECT SINGLE UnitOfMeasure FROM I_UnitOfMeasure
      WHERE UnitOfMeasure_E = @rv_unit
      INTO @DATA(lv_internal).
    IF sy-subrc = 0 AND lv_internal IS NOT INITIAL.
      rv_unit = condense( CONV string( lv_internal ) ).
    ENDIF.
  ENDMETHOD.

  METHOD external_unit.
    rv_unit = condense( CONV string( iv_unit ) ).
    CHECK rv_unit IS NOT INITIAL.
    SELECT SINGLE UnitOfMeasure_E FROM I_UnitOfMeasure
      WHERE UnitOfMeasure = @rv_unit
      INTO @DATA(lv_external).
    IF sy-subrc = 0 AND lv_external IS NOT INITIAL.
      rv_unit = condense( CONV string( lv_external ) ).
    ENDIF.
  ENDMETHOD.

  METHOD iso_to_display.
    rv_text = to_display( from_iso( iv_value ) ).
    IF rv_text IS INITIAL.
      rv_text = iv_value.
    ENDIF.
  ENDMETHOD.

  METHOD from_iso.
    " 2026-11-24T10:15:30Z | 2026-11-24T10:15:30.123+01:00 | 2026-11-24T10:15:30
    " Offset is converted to UTC (Praxedo delivers local time with offset)
    CHECK strlen( iv_value ) >= 19.
    TRY.
        rv_value = CONV utclong( substring( val = iv_value len = 19 ) ).
        IF strlen( iv_value ) > 19.
          FIND PCRE `([+-])(\d{2}):?(\d{2})$` IN iv_value SUBMATCHES DATA(lv_sign) DATA(lv_hours) DATA(lv_minutes).
          IF sy-subrc = 0.
            DATA(lv_offset) = CONV i( lv_hours ) * 3600 + CONV i( lv_minutes ) * 60.
            rv_value = utclong_add( val     = rv_value
                                    seconds = COND i( WHEN lv_sign = '+' THEN 0 - lv_offset ELSE lv_offset ) ).
          ENDIF.
        ENDIF.
      CATCH cx_root.
        CLEAR rv_value.
    ENDTRY.
  ENDMETHOD.

  METHOD language.
    TRY.
        rv_language = cl_abap_context_info=>get_user_language_abap_format( ).
      CATCH cx_abap_context_info_error.
        rv_language = 'E'.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
