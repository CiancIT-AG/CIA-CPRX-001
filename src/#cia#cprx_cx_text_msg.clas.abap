CLASS /cia/cprx_cx_text_msg DEFINITION PUBLIC INHERITING FROM cx_no_check FINAL CREATE PRIVATE.
  PUBLIC SECTION.
    INTERFACES if_abap_behv_message.

    CONSTANTS c_msgid TYPE symsgid VALUE '/CIA/CPRX'.
    CONSTANTS c_msgno TYPE symsgno VALUE '001'.

    TYPES ty_chunk TYPE c LENGTH 50.
    TYPES tt_chunk TYPE STANDARD TABLE OF ty_chunk WITH EMPTY KEY.

    CLASS-METHODS create
      IMPORTING severity      TYPE if_abap_behv_message=>t_severity
                text          TYPE csequence
      RETURNING VALUE(ro_msg) TYPE REF TO if_abap_behv_message.

    "! Text in at most four parts of 50 characters each. A part never ends with
    "! a space (it would get lost when filling in)
    CLASS-METHODS split
      IMPORTING iv_text          TYPE csequence
      RETURNING VALUE(rt_chunks) TYPE tt_chunk.

    METHODS constructor
      IMPORTING severity TYPE if_abap_behv_message=>t_severity
                text     TYPE csequence.
ENDCLASS.

CLASS /cia/cprx_cx_text_msg IMPLEMENTATION.

  METHOD create.
    ro_msg = NEW /cia/cprx_cx_text_msg( severity = severity text = text ).
  ENDMETHOD.

  METHOD split.
    DATA(lv_rest) = CONV string( iv_text ).
    WHILE lv_rest IS NOT INITIAL AND lines( rt_chunks ) < 4.
      DATA(lv_len) = nmin( val1 = strlen( lv_rest ) val2 = 50 ).
      IF lines( rt_chunks ) < 3.
        WHILE lv_len > 1 AND substring( val = lv_rest off = lv_len - 1 len = 1 ) = ` `.
          lv_len -= 1.
        ENDWHILE.
      ENDIF.
      APPEND CONV ty_chunk( substring( val = lv_rest len = lv_len ) ) TO rt_chunks.
      lv_rest = substring( val = lv_rest off = lv_len ).
    ENDWHILE.
  ENDMETHOD.

  METHOD constructor.
    super->constructor( ).
    DATA(lt_chunks) = split( text ).
    if_t100_message~t100key = VALUE #( msgid = c_msgid
                                       msgno = c_msgno
                                       attr1 = 'IF_T100_DYN_MSG~MSGV1'
                                       attr2 = 'IF_T100_DYN_MSG~MSGV2'
                                       attr3 = 'IF_T100_DYN_MSG~MSGV3'
                                       attr4 = 'IF_T100_DYN_MSG~MSGV4' ).
    if_t100_dyn_msg~msgty = SWITCH #( severity
                                      WHEN if_abap_behv_message=>severity-error       THEN 'E'
                                      WHEN if_abap_behv_message=>severity-warning     THEN 'W'
                                      WHEN if_abap_behv_message=>severity-success     THEN 'S'
                                      ELSE 'I' ).
    if_t100_dyn_msg~msgv1 = VALUE #( lt_chunks[ 1 ] OPTIONAL ).
    if_t100_dyn_msg~msgv2 = VALUE #( lt_chunks[ 2 ] OPTIONAL ).
    if_t100_dyn_msg~msgv3 = VALUE #( lt_chunks[ 3 ] OPTIONAL ).
    if_t100_dyn_msg~msgv4 = VALUE #( lt_chunks[ 4 ] OPTIONAL ).
    if_abap_behv_message~m_severity = severity.
  ENDMETHOD.

ENDCLASS.
