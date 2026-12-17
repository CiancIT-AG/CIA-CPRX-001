CLASS ltcl_text_msg DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS short_text_one_chunk     FOR TESTING.
    METHODS long_text_keeps_spaces   FOR TESTING.
    METHODS message_carries_severity FOR TESTING.
ENDCLASS.

CLASS ltcl_text_msg IMPLEMENTATION.
  METHOD short_text_one_chunk.
    DATA(lt_chunks) = /cia/cprx_cx_text_msg=>split( `Class is missing` ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( lt_chunks ) ).
  ENDMETHOD.

  METHOD long_text_keeps_spaces.
    DATA(lv_text) = `Class ZCPRX_CL_MAPPER does not implement ZCPRX_IF_EXTENSION. Save the entry as inactive or correct the class`.
    DATA(lt_chunks) = /cia/cprx_cx_text_msg=>split( lv_text ).
    " Assembled as when filling &1&2&3&4 (trailing spaces are dropped)
    DATA(lv_rebuilt) = REDUCE string( INIT r = `` FOR c IN lt_chunks NEXT r = r && replace( val = CONV string( c ) regex = `\s+$` with = `` ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_text act = lv_rebuilt ).
    cl_abap_unit_assert=>assert_true( xsdbool( lines( lt_chunks ) >= 3 ) ).
  ENDMETHOD.

  METHOD message_carries_severity.
    DATA(lo_msg) = /cia/cprx_cx_text_msg=>create( severity = if_abap_behv_message=>severity-error
                                                  text     = `Check failed` ).
    cl_abap_unit_assert=>assert_equals( exp = if_abap_behv_message=>severity-error act = lo_msg->m_severity ).
    cl_abap_unit_assert=>assert_char_cp( act = CAST cx_root( lo_msg )->get_text( ) exp = '*Check failed*' ).
  ENDMETHOD.
ENDCLASS.
