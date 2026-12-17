CLASS /cia/cprx_cl_ext_class_vh DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_rap_query_provider.

    TYPES:
      BEGIN OF ty_class,
        classname   TYPE c LENGTH 30,
        description TYPE c LENGTH 60,
      END OF ty_class,
      tt_class TYPE STANDARD TABLE OF ty_class WITH EMPTY KEY,
      tt_name  TYPE STANDARD TABLE OF string WITH EMPTY KEY.

    "! All classes that implement the extension interface (sorted by name)
    CLASS-METHODS implementing_classes
      RETURNING VALUE(rt_classes) TYPE tt_class.

  PRIVATE SECTION.
    CLASS-METHODS candidates
      RETURNING VALUE(rt_names) TYPE tt_name.
ENDCLASS.

CLASS /cia/cprx_cl_ext_class_vh IMPLEMENTATION.

  METHOD if_rap_query_provider~select.
    DATA lt_result TYPE STANDARD TABLE OF /cia/cprx_i_extclassvh WITH EMPTY KEY.
    DATA(lt_classes) = implementing_classes( ).

    " Search (search field of the value help) and filter on ClassName
    DATA(lv_search) = to_upper( condense( io_request->get_search_expression( ) ) ).
    REPLACE ALL OCCURRENCES OF `"` IN lv_search WITH ``.
    DATA lt_range TYPE RANGE OF /cia/cprx_i_extclassvh-ClassName.
    TRY.
        DATA(lt_filter) = io_request->get_filter( )->get_as_ranges( ).
        LOOP AT lt_filter INTO DATA(ls_filter) WHERE name = `CLASSNAME`.
          lt_range = CORRESPONDING #( ls_filter-range ).
        ENDLOOP.
      CATCH cx_rap_query_filter_no_range.
        CLEAR lt_range.
    ENDTRY.

    LOOP AT lt_classes INTO DATA(ls_class).
      CHECK ls_class-classname IN lt_range.
      IF lv_search IS NOT INITIAL.
        CHECK ls_class-classname CS lv_search OR to_upper( ls_class-description ) CS lv_search.
      ENDIF.
      APPEND VALUE #( ClassName = ls_class-classname Description = ls_class-description ) TO lt_result.
    ENDLOOP.

    IF io_request->is_total_numb_of_rec_requested( ).
      io_response->set_total_number_of_records( lines( lt_result ) ).
    ENDIF.
    IF io_request->is_data_requested( ).
      DATA(lv_offset)    = io_request->get_paging( )->get_offset( ).
      DATA(lv_page_size) = io_request->get_paging( )->get_page_size( ).
      DATA lt_page LIKE lt_result.
      DATA(lv_from) = CONV i( lv_offset + 1 ).
      LOOP AT lt_result INTO DATA(ls_row) FROM lv_from.
        IF lv_page_size <> if_rap_query_paging=>page_size_unlimited AND lines( lt_page ) >= lv_page_size.
          EXIT.
        ENDIF.
        APPEND ls_row TO lt_page.
      ENDLOOP.
      io_response->set_data( lt_page ).
    ENDIF.
  ENDMETHOD.

  METHOD implementing_classes.
    DATA lo_interface TYPE REF TO cl_abap_intfdescr.
    cl_abap_typedescr=>describe_by_name( EXPORTING  p_name         = /cia/cprx_cl_extension=>c_interface
                                         RECEIVING  p_descr_ref    = DATA(lo_type)
                                         EXCEPTIONS type_not_found = 1
                                                    OTHERS         = 2 ).
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    lo_interface ?= lo_type.

    LOOP AT candidates( ) INTO DATA(lv_name).
      TRY.
          CHECK lo_interface->applies_to_class( CONV #( lv_name ) ) = abap_true.
          DATA(lv_description) = ``.
          TRY.
              lv_description = xco_cp_abap_repository=>object->clas->for( CONV #( lv_name ) )->content( )->get_short_description( ).
            CATCH cx_root.
              CLEAR lv_description.
          ENDTRY.
          APPEND VALUE #( classname = lv_name description = lv_description ) TO rt_classes.
        CATCH cx_root.
          CONTINUE.
      ENDTRY.
    ENDLOOP.
    SORT rt_classes BY classname.
    DELETE ADJACENT DUPLICATES FROM rt_classes COMPARING classname.
  ENDMETHOD.

  METHOD candidates.
    " 1) Object directory of customer objects (dynamic, so that it does not fail without this view)
    TYPES ty_object TYPE c LENGTH 40.
    DATA lt_objects TYPE STANDARD TABLE OF ty_object WITH EMPTY KEY.
    TRY.
        SELECT (`ABAPOBJECT`) FROM (`I_CUSTABAPOBJDIRECTORYENTRY`)
          WHERE (`ABAPOBJECTTYPE = 'CLAS' AND ( ABAPOBJECT LIKE 'Z%' OR ABAPOBJECT LIKE 'Y%' OR ABAPOBJECT LIKE '/CIA/%' )`)
          INTO TABLE @lt_objects.
        LOOP AT lt_objects INTO DATA(lv_object).
          APPEND CONV string( lv_object ) TO rt_names.
        ENDLOOP.
      CATCH cx_sy_dynamic_osql_error cx_sy_open_sql_db.
        CLEAR lt_objects.
    ENDTRY.

    " 2) XCO repository (in the development client)
    DATA(lt_patterns) = VALUE tt_name( ( `Z%` ) ( `Y%` ) ( `/CIA/%` ) ).
    LOOP AT lt_patterns INTO DATA(lv_pattern).
      TRY.
          DATA(lo_filter) = xco_cp_abap_repository=>object_name->get_filter(
                              xco_cp_abap_sql=>constraint->contains_pattern( lv_pattern ) ).
          DATA(lt_xco) = xco_cp_abap_repository=>objects->clas->where( VALUE #( ( lo_filter ) )
                           )->in( xco_cp_abap=>repository )->get( ).
          LOOP AT lt_xco INTO DATA(lo_object).
            APPEND CONV string( lo_object->name ) TO rt_names.
          ENDLOOP.
        CATCH cx_root.
          CONTINUE.
      ENDTRY.
    ENDLOOP.

    " 3) already registered classes
    SELECT DISTINCT class_name FROM /cia/cprxenh INTO TABLE @DATA(lt_registered).
    LOOP AT lt_registered INTO DATA(ls_registered).
      APPEND to_upper( condense( CONV string( ls_registered-class_name ) ) ) TO rt_names.
    ENDLOOP.

    SORT rt_names.
    DELETE ADJACENT DUPLICATES FROM rt_names.
  ENDMETHOD.

ENDCLASS.
