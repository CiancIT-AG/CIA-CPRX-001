CLASS lhc_configall DEFINITION FINAL INHERITING FROM cl_abap_behavior_handler.
  PUBLIC SECTION.
    CONSTANTS:
      co_entity               TYPE abp_entity_name VALUE `ZCPRX_R_CONFIGALL`,
      co_transport_object     TYPE mbc_cp_api=>indiv_transaction_obj_name VALUE `ZCPRX_CFG`,
      co_authorization_entity TYPE abp_entity_name VALUE `ZCPRX_R_CONFIG`.

  PRIVATE SECTION.
    METHODS:
      get_instance_features FOR INSTANCE FEATURES
        IMPORTING
                  keys   REQUEST requested_features FOR ConfigAll
        RESULT    result,
      get_global_authorizations FOR GLOBAL AUTHORIZATION
        IMPORTING
        REQUEST requested_authorizations FOR ConfigAll
        RESULT result.
ENDCLASS.

CLASS lhc_configall IMPLEMENTATION.
  METHOD get_instance_features.
    mbc_cp_api=>rap_bc_api( )->get_instance_features(
      transport_object   = co_transport_object
      entity             = co_entity
      keys               = REF #( keys )
      requested_features = REF #( requested_features )
      result             = REF #( result )
      failed             = REF #( failed )
      reported           = REF #( reported ) ).
  ENDMETHOD.
  METHOD get_global_authorizations.
    mbc_cp_api=>rap_bc_api( )->get_global_authorizations(
      entity                   = co_authorization_entity
      requested_authorizations = REF #( requested_authorizations )
      result                   = REF #( result )
      reported                 = REF #( reported ) ).
  ENDMETHOD.
ENDCLASS.
CLASS lsc_configall DEFINITION FINAL INHERITING FROM cl_abap_behavior_saver.
  PROTECTED SECTION.
    METHODS:
      save_modified REDEFINITION.
ENDCLASS.

CLASS lsc_configall IMPLEMENTATION.
  METHOD save_modified ##NEEDED.
  ENDMETHOD.
ENDCLASS.
CLASS lhc_config DEFINITION FINAL INHERITING FROM cl_abap_behavior_handler.
  PUBLIC SECTION.
    CONSTANTS:
      co_entity TYPE abp_entity_name VALUE `ZCPRX_R_CONFIG`.

  PRIVATE SECTION.
    METHODS:
      validatedataconsistency FOR VALIDATE ON SAVE
        IMPORTING
          keys FOR Config~ValidateDataConsistency,
      get_global_features FOR GLOBAL FEATURES
        IMPORTING
        REQUEST requested_features FOR Config
        RESULT result.
ENDCLASS.

CLASS lhc_config IMPLEMENTATION.
  METHOD validatedataconsistency.
    mbc_cp_api=>rap_bc_api( )->check_consistency(
      entity   = co_entity
      fields_not_initial = VALUE #( ( CONV #( 'Param' ) ) )
      keys     = REF #( keys )
      failed   = REF #( failed )
      reported = REF #( reported ) ).
  ENDMETHOD.
  METHOD get_global_features.
    mbc_cp_api=>rap_bc_api( )->get_global_features(
      transport_object   = lhc_ConfigAll=>co_transport_object
      entity             = co_entity
      requested_features = REF #( requested_features )
      result             = REF #( result )
      reported           = REF #( reported ) ).
  ENDMETHOD.
ENDCLASS.

CLASS lhc_config_features DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR Config RESULT result.
ENDCLASS.

CLASS lhc_config_features IMPLEMENTATION.
  METHOD get_instance_features.
    " Technische Parameter verwaltet der Adapter: Wert nicht änderbar, Zeile nicht löschbar
    READ ENTITIES OF zcprx_r_configall IN LOCAL MODE
      ENTITY Config
        FIELDS ( Category ) WITH CORRESPONDING #( keys )
      RESULT DATA(lt_config).

    result = VALUE #( FOR ls_config IN lt_config
      ( %tky         = ls_config-%tky
        %field-Value = COND #( WHEN ls_config-Category = 'TECHNICAL'
                               THEN if_abap_behv=>fc-f-read_only
                               ELSE if_abap_behv=>fc-f-unrestricted )
        %delete      = COND #( WHEN ls_config-Category = 'TECHNICAL'
                               THEN if_abap_behv=>fc-o-disabled
                               ELSE if_abap_behv=>fc-o-enabled ) ) ).
  ENDMETHOD.
ENDCLASS.

