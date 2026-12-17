"! Extension points of the Praxedo adapter. All methods are optional
"! (DEFAULT IGNORE). Custom fields for Praxedo are in cs_…-custom_fields.
INTERFACE /cia/cprx_if_extension PUBLIC.

  CONSTANTS:
    "! Areas (field "Area" in the admin app, fixed values of the domain: at most 10 characters)
    BEGIN OF area,
      all            TYPE c LENGTH 20 VALUE 'ALL',
      customer       TYPE c LENGTH 20 VALUE 'CUSTOMER',
      location       TYPE c LENGTH 20 VALUE 'LOCATION',
      equipment      TYPE c LENGTH 20 VALUE 'EQUIPMENT',
      equipment_type TYPE c LENGTH 20 VALUE 'EQUI_TYPE',
      product        TYPE c LENGTH 20 VALUE 'PRODUCT',
      product_group  TYPE c LENGTH 20 VALUE 'PROD_GROUP',
      order          TYPE c LENGTH 20 VALUE 'ORDER',
      inbound        TYPE c LENGTH 20 VALUE 'INBOUND',
      posting        TYPE c LENGTH 20 VALUE 'POSTING',
    END OF area,
    "! Targets for custom fields (field target)
    BEGIN OF target,
      attribute     TYPE string VALUE `ATTRIBUTE`,       " Master data: customAttributes (default)
      extension     TYPE string VALUE `EXTENSION`,       " Master data: extensions
      core          TYPE string VALUE `CORE`,            " Event: coreData/extensions (default)
      qualification TYPE string VALUE `QUALIFICATION`,   " Event: qualificationData/extensions
      event         TYPE string VALUE `EVENT`,           " Event: businessEvent/extensions
      report        TYPE string VALUE `REPORT`,          " Inbound: report field (completionData/fields)
    END OF target.

  TYPES:
    "! Context of the call (only the fields matching the area are filled)
    BEGIN OF ty_context,
      area               TYPE c LENGTH 20,
      order_uuid         TYPE sysuuid_x16,
      praxedo_id         TYPE string,
      service_order      TYPE c LENGTH 10,
      service_order_item TYPE c LENGTH 6,
      sold_to_party      TYPE c LENGTH 10,
      ship_to_party      TYPE c LENGTH 10,
      equipment          TYPE c LENGTH 18,
      equipment_type     TYPE c LENGTH 10,
      product            TYPE c LENGTH 40,
      product_group      TYPE c LENGTH 9,
      confirmation       TYPE c LENGTH 10,
    END OF ty_context,

    ty_custom_field    TYPE /cia/cprx_if_praxedo_api=>ty_custom_field,
    tt_custom_field    TYPE /cia/cprx_if_praxedo_api=>tt_custom_field,
    ty_customer        TYPE /cia/cprx_if_praxedo_api=>ty_customer,
    ty_location        TYPE /cia/cprx_if_praxedo_api=>ty_location,
    ty_equipment       TYPE /cia/cprx_if_praxedo_api=>ty_equipment,
    ty_code            TYPE /cia/cprx_if_praxedo_api=>ty_code,
    ty_product         TYPE /cia/cprx_if_praxedo_api=>ty_product,
    ty_order           TYPE /cia/cprx_if_praxedo_api=>ty_order,
    ty_completed_order TYPE /cia/cprx_if_praxedo_api=>ty_completed_order,
    ty_confirmation    TYPE /cia/cprx_if_srvord_api=>ty_confirmation,
    ty_json_field      TYPE /cia/cprx_if_srvord_api=>ty_json_field.

  "! SAP -> Praxedo: customer (sold-to party), before creation in Praxedo
  METHODS map_customer DEFAULT IGNORE
    IMPORTING is_context  TYPE ty_context
    CHANGING  cs_customer TYPE ty_customer
    RAISING   /cia/cprx_cx_error.

  "! SAP -> Praxedo: location (ship-to party), before creation in Praxedo
  METHODS map_location DEFAULT IGNORE
    IMPORTING is_context  TYPE ty_context
    CHANGING  cs_location TYPE ty_location
    RAISING   /cia/cprx_cx_error.

  "! SAP -> Praxedo: equipment, before creation in Praxedo
  METHODS map_equipment DEFAULT IGNORE
    IMPORTING is_context   TYPE ty_context
    CHANGING  cs_equipment TYPE ty_equipment
    RAISING   /cia/cprx_cx_error.

  "! SAP -> Praxedo: equipment type (job PRODUCTS or admin app)
  METHODS map_equipment_type DEFAULT IGNORE
    IMPORTING is_context        TYPE ty_context
    CHANGING  cs_equipment_type TYPE ty_code
    RAISING   /cia/cprx_cx_error.

  "! SAP -> Praxedo: product (job PRODUCTS or admin app)
  METHODS map_product DEFAULT IGNORE
    IMPORTING is_context TYPE ty_context
    CHANGING  cs_product TYPE ty_product
    RAISING   /cia/cprx_cx_error.

  "! SAP -> Praxedo: product group (only target EXTENSION possible)
  METHODS map_product_group DEFAULT IGNORE
    IMPORTING is_context       TYPE ty_context
    CHANGING  cs_product_group TYPE ty_code
    RAISING   /cia/cprx_cx_error.

  "! SAP -> Praxedo: event (service order or item), before create/change.
  "! The custom fields are stored at the event (direction O)
  METHODS map_order DEFAULT IGNORE
    IMPORTING is_context TYPE ty_context
    CHANGING  cs_order   TYPE ty_order
    RAISING   /cia/cprx_cx_error.

  "! Praxedo -> SAP: inbound result before saving. Times, material and
  "! Custom fields (extensions of the event with target CORE/QUALIFICATION/EVENT,
  "! report fields according to INBOUND_FIELDS with target REPORT) can be changed;
  "! the custom fields are stored at the event (direction I)
  METHODS map_inbound DEFAULT IGNORE
    IMPORTING is_context TYPE ty_context
    CHANGING  cs_order   TYPE ty_completed_order
    RAISING   /cia/cprx_cx_error.

  "! Praxedo -> SAP: service confirmation before creation. it_fields = stored
  "! Custom fields of the event (both directions). Header and item fields of the
  "! API (e.g. YY1_…) via cs_confirmation-custom_fields or -items[…]-custom_fields
  METHODS before_posting DEFAULT IGNORE
    IMPORTING is_context      TYPE ty_context
              it_fields       TYPE tt_custom_field
    CHANGING  cs_confirmation TYPE ty_confirmation
    RAISING   /cia/cprx_cx_error.

  "! Praxedo -> SAP: after a successful posting (is_context-confirmation filled,
  "! result already saved). Your own follow-up processing may itself
  "! trigger COMMIT WORK. Errors no longer prevent the posting, they are
  "! as a message at the event
  METHODS after_posting DEFAULT IGNORE
    IMPORTING is_context      TYPE ty_context
              it_fields       TYPE tt_custom_field
              is_confirmation TYPE ty_confirmation
    RAISING   /cia/cprx_cx_error.

ENDINTERFACE.
