INTERFACE /cia/cprx_if_praxedo_api PUBLIC.

  TYPES:
    "! Custom field (key/value). target defines where the adapter writes the field:
    "! Master data ATTRIBUTE (customAttributes, default) or EXTENSION (extensions);
    "! Event CORE (coreData/extensions, default), QUALIFICATION or EVENT.
    "! Inbound: report fields (completionData/fields), target = REPORT
    BEGIN OF ty_custom_field,
      key    TYPE string,
      value  TYPE string,
      target TYPE string,
    END OF ty_custom_field,
    tt_custom_field TYPE STANDARD TABLE OF ty_custom_field WITH EMPTY KEY,

    BEGIN OF ty_address,
      street   TYPE string,
      zip_code TYPE string,
      city     TYPE string,
      country  TYPE string,
    END OF ty_address,

    BEGIN OF ty_customer,
      external_id TYPE string,
      name        TYPE string,
      phone       TYPE string,
      address     TYPE ty_address,
      custom_fields TYPE tt_custom_field,
    END OF ty_customer,

    BEGIN OF ty_location,
      external_id TYPE string,
      name        TYPE string,
      customer_id TYPE string,
      address     TYPE ty_address,
      custom_fields TYPE tt_custom_field,
    END OF ty_location,

    BEGIN OF ty_equipment,
      external_id   TYPE string,
      name          TYPE string,
      serial_number TYPE string,
      type_id       TYPE string,
      customer_id   TYPE string,
      location_id   TYPE string,
      custom_fields TYPE tt_custom_field,
    END OF ty_equipment,

    BEGIN OF ty_order,
      id                 TYPE string,   " Praxedo code (empty = external_id)
      external_id        TYPE string,
      service_order      TYPE string,
      service_order_item TYPE string,
      description        TYPE string,
      customer_id        TYPE string,
      location_id        TYPE string,
      equipment_id       TYPE string,
      technician         TYPE string,
      planned_start      TYPE string,   " ISO 8601 UTC
      planned_end        TYPE string,
      custom_fields      TYPE tt_custom_field,
    END OF ty_order,

    BEGIN OF ty_time,
      line_id    TYPE string,
      technician TYPE string,
      product    TYPE string,
      start_at   TYPE string,
      end_at     TYPE string,
      duration   TYPE decfloat34,
      unit       TYPE string,
    END OF ty_time,
    tt_time TYPE STANDARD TABLE OF ty_time WITH EMPTY KEY,

    BEGIN OF ty_material,
      line_id          TYPE string,
      product          TYPE string,
      quantity         TYPE decfloat34,
      unit             TYPE string,
      plant            TYPE string,
      storage_location TYPE string,
    END OF ty_material,
    tt_material TYPE STANDARD TABLE OF ty_material WITH EMPTY KEY,

    BEGIN OF ty_completed_order,
      id                 TYPE string,   " Praxedo code of the event
      uuid               TYPE string,   " Praxedo UUID (for the report)
      external_id        TYPE string,
      service_order      TYPE string,
      service_order_item TYPE string,
      status             TYPE string,
      completed_at       TYPE string,
      times              TYPE tt_time,
      materials          TYPE tt_material,
      custom_fields      TYPE tt_custom_field,   " Event extensions and report fields (INBOUND_FIELDS)
    END OF ty_completed_order,
    tt_completed_order TYPE STANDARD TABLE OF ty_completed_order WITH EMPTY KEY,

    BEGIN OF ty_product,
      external_id TYPE string,
      name        TYPE string,
      group_id    TYPE string,
      unit        TYPE string,
      custom_fields TYPE tt_custom_field,
    END OF ty_product,
    tt_product TYPE STANDARD TABLE OF ty_product WITH EMPTY KEY,

    "! Product groups / equipment types
    BEGIN OF ty_code,
      external_id TYPE string,
      name        TYPE string,
      custom_fields TYPE tt_custom_field,
    END OF ty_code,
    tt_code TYPE STANDARD TABLE OF ty_code WITH EMPTY KEY,

    BEGIN OF ty_id_result,
      external_id TYPE string,
      id          TYPE string,
      error       TYPE string,
    END OF ty_id_result,
    tt_id_result TYPE STANDARD TABLE OF ty_id_result WITH EMPTY KEY.

  METHODS upsert_customer
    IMPORTING is_customer  TYPE ty_customer
    RETURNING VALUE(rv_id) TYPE string
    RAISING   /cia/cprx_cx_error.

  METHODS upsert_location
    IMPORTING is_location  TYPE ty_location
    RETURNING VALUE(rv_id) TYPE string
    RAISING   /cia/cprx_cx_error.

  METHODS upsert_equipment
    IMPORTING is_equipment TYPE ty_equipment
    RETURNING VALUE(rv_id) TYPE string
    RAISING   /cia/cprx_cx_error.

  "! Create or change event (BusinessEventManager), schedule with technician
  METHODS upsert_order
    IMPORTING is_order     TYPE ty_order
    RETURNING VALUE(rv_id) TYPE string
    RAISING   /cia/cprx_cx_error.

  "! Cancel event (cancelEvent) or delete it (config PRX_CANCEL_MODE)
  METHODS delete_order
    IMPORTING iv_id TYPE string
    RAISING   /cia/cprx_cx_error.

  "! Read event incl. times (ActivityManager) and material
  METHODS get_order
    IMPORTING iv_id           TYPE string
    RETURNING VALUE(rs_order) TYPE ty_completed_order
    RAISING   /cia/cprx_cx_error.

  "! Completed/validated events incl. times & materials since a point in time
  METHODS get_completed_orders
    IMPORTING iv_since         TYPE string
    RETURNING VALUE(rt_orders) TYPE tt_completed_order
    RAISING   /cia/cprx_cx_error.

  METHODS upsert_products
    IMPORTING it_products      TYPE tt_product
    RETURNING VALUE(rt_result) TYPE tt_id_result
    RAISING   /cia/cprx_cx_error.

  METHODS upsert_product_groups
    IMPORTING it_groups        TYPE tt_code
    RETURNING VALUE(rt_result) TYPE tt_id_result
    RAISING   /cia/cprx_cx_error.

  METHODS upsert_equipment_types
    IMPORTING it_types         TYPE tt_code
    RETURNING VALUE(rt_result) TYPE tt_id_result
    RAISING   /cia/cprx_cx_error.

  "! Installation check: SOAP call + REST v1 arrangement
  METHODS ping
    RAISING /cia/cprx_cx_error.

  "! Event report as PDF (REST v1 render, without logon)
  METHODS get_report_pdf
    IMPORTING iv_uuid       TYPE string
              iv_code       TYPE string
    RETURNING VALUE(rv_pdf) TYPE xstring
    RAISING   /cia/cprx_cx_error.

ENDINTERFACE.
