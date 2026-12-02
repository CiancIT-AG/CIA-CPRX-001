CLASS zcprx_cl_mapper DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    METHODS customer
      IMPORTING iv_customer        TYPE char10
      RETURNING VALUE(rs_customer) TYPE zcprx_if_praxedo_api=>ty_customer
      RAISING   zcprx_cx_error.

    METHODS location
      IMPORTING iv_ship_to         TYPE char10
                iv_sold_to         TYPE char10
                iv_customer_id     TYPE string
      RETURNING VALUE(rs_location) TYPE zcprx_if_praxedo_api=>ty_location
      RAISING   zcprx_cx_error.

    METHODS equipment
      IMPORTING iv_equipment        TYPE char18
                iv_customer_id      TYPE string
                iv_location_id      TYPE string
      RETURNING VALUE(rs_equipment) TYPE zcprx_if_praxedo_api=>ty_equipment
      RAISING   zcprx_cx_error.

    CLASS-METHODS to_iso
      IMPORTING iv_value        TYPE utclong
      RETURNING VALUE(rv_value) TYPE string.

    "! Zeitstempel lesbar in der Zeitzone des Benutzers, z. B. "25.11.2026 20:00:54 CET"
    CLASS-METHODS to_display
      IMPORTING iv_value       TYPE utclong
      RETURNING VALUE(rv_text) TYPE string.

    "! wie to_display, Eingabe im ISO-Format (Praxedo, Konfiguration)
    CLASS-METHODS iso_to_display
      IMPORTING iv_value       TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    "! Dauer zwischen Stunden- und Minuten-Einheiten umrechnen (H, HR, HUR, STD <-> MIN);
    "! andere Einheiten: Wert unverändert
    CLASS-METHODS convert_duration
      IMPORTING iv_value        TYPE decfloat34
                iv_from         TYPE csequence
                iv_to           TYPE csequence
      RETURNING VALUE(rv_value) TYPE decfloat34.

    "! Interne Mengeneinheit (z. B. ST, H) -> externes Format der Anmeldesprache (z. B. PC, HR),
    "! wie es Oberfläche und OData-APIs zeigen; bereits externe/unbekannte Werte bleiben
    CLASS-METHODS external_unit
      IMPORTING iv_unit        TYPE csequence
      RETURNING VALUE(rv_unit) TYPE string.

    CLASS-METHODS from_iso
      IMPORTING iv_value        TYPE string
      RETURNING VALUE(rv_value) TYPE utclong.

    CLASS-METHODS language
      RETURNING VALUE(rv_language) TYPE spras.
ENDCLASS.

CLASS zcprx_cl_mapper IMPLEMENTATION.

  METHOD customer.
    " OData liefert Nummern ohne führende Nullen (externes Format)
    DATA(lv_customer) = CONV char10( |{ iv_customer ALPHA = IN }| ).
    SELECT SINGLE Customer, CustomerName, StreetName, PostalCode, CityName, Country, TelephoneNumber1
      FROM I_Customer
      WHERE Customer = @lv_customer
      INTO @DATA(ls_customer).
    IF sy-subrc <> 0.
      zcprx_cx_error=>raise( iv_text = |Kunde { iv_customer } nicht gefunden| iv_permanent = abap_true ).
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
    " Location = Einsatzort = Adresse des Warenempfängers (Fallback Auftraggeber)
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
      zcprx_cx_error=>raise( iv_text = |Equipment { iv_equipment } nicht gefunden| iv_permanent = abap_true ).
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
    " Offset wird nach UTC umgerechnet (Praxedo liefert Ortszeit mit Offset)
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

