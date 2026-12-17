INTERFACE /cia/cprx_if_srvord_api PUBLIC.

  TYPES:
    BEGIN OF ty_item,
      service_order_item TYPE c LENGTH 6,
      product            TYPE c LENGTH 40,
      description        TYPE string,
      item_category      TYPE c LENGTH 4,
      quantity           TYPE decfloat34,
      unit               TYPE string,
      planned_start      TYPE utclong,
      planned_end        TYPE utclong,
    END OF ty_item,
    tt_item TYPE STANDARD TABLE OF ty_item WITH EMPTY KEY,

    BEGIN OF ty_service_order,
      service_order TYPE c LENGTH 10,
      order_type    TYPE c LENGTH 4,
      description   TYPE string,
      sold_to_party TYPE c LENGTH 10,
      ship_to_party TYPE c LENGTH 10,
      equipment     TYPE c LENGTH 18,
      planned_start TYPE utclong,
      planned_end   TYPE utclong,
      is_released   TYPE abap_bool,
      sales_org     TYPE c LENGTH 4,
      distr_channel TYPE c LENGTH 2,
      items         TYPE tt_item,
    END OF ty_service_order,

    tt_service_order_id TYPE STANDARD TABLE OF char10 WITH EMPTY KEY,

    "! Additional field in the request of the SAP API, e.g. a custom field YY1_…_SCH.
    "! raw = X: value unchanged (number, true/false), otherwise as a JSON string
    BEGIN OF ty_json_field,
      name  TYPE string,
      value TYPE string,
      raw   TYPE abap_bool,
    END OF ty_json_field,
    tt_json_field TYPE STANDARD TABLE OF ty_json_field WITH EMPTY KEY,

    BEGIN OF ty_conf_item,
      service_order_item TYPE c LENGTH 6,
      product            TYPE c LENGTH 40,
      item_category      TYPE c LENGTH 4,
      quantity           TYPE decfloat34,
      unit               TYPE string,
      start_at           TYPE utclong,
      end_at             TYPE utclong,
      plant              TYPE c LENGTH 4,
      storage_location   TYPE c LENGTH 4,
      employee           TYPE c LENGTH 10,
      custom_fields      TYPE tt_json_field,
    END OF ty_conf_item,
    tt_conf_item TYPE STANDARD TABLE OF ty_conf_item WITH EMPTY KEY,

    BEGIN OF ty_confirmation,
      service_order TYPE c LENGTH 10,
      description   TYPE string,
      sold_to_party TYPE c LENGTH 10,
      items         TYPE tt_conf_item,
      custom_fields TYPE tt_json_field,
    END OF ty_confirmation.

  METHODS get_service_order
    IMPORTING iv_service_order        TYPE char10
    RETURNING VALUE(rs_service_order) TYPE ty_service_order
    RAISING   /cia/cprx_cx_error.

  METHODS get_changed_service_orders
    IMPORTING iv_since      TYPE utclong
    RETURNING VALUE(rt_ids) TYPE tt_service_order_id
    RAISING   /cia/cprx_cx_error.

  "! Installation check: loopback arrangement + authorization for both APIs
  METHODS ping
    RAISING /cia/cprx_cx_error.

  METHODS create_confirmation
    IMPORTING is_confirmation        TYPE ty_confirmation
    RETURNING VALUE(rv_confirmation) TYPE char10
    RAISING   /cia/cprx_cx_error.

  "! Create an item in the service order (e.g. unplanned spare part from Praxedo);
  "! returns the new item number. Unit in external format (e.g. PC)
  METHODS add_order_item
    IMPORTING iv_service_order TYPE char10
              is_item          TYPE ty_item
    RETURNING VALUE(rv_item)   TYPE ty_item-service_order_item
    RAISING   /cia/cprx_cx_error.

  "! Attachment with this file name already at the service order?
  METHODS has_attachment
    IMPORTING iv_service_order TYPE char10
              iv_file_name     TYPE string
    RETURNING VALUE(rv_exists) TYPE abap_bool
    RAISING   /cia/cprx_cx_error.

  "! Attach the file to the service order
  METHODS add_attachment
    IMPORTING iv_service_order TYPE char10
              iv_file_name     TYPE string
              iv_mime_type     TYPE string
              iv_content       TYPE xstring
    RAISING   /cia/cprx_cx_error.

ENDINTERFACE.
