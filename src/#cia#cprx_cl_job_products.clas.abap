CLASS /cia/cprx_cl_job_products DEFINITION PUBLIC FINAL CREATE PUBLIC
  INHERITING FROM /cia/cprx_cl_job_base.
  PROTECTED SECTION.
    METHODS get_subobject REDEFINITION.
    METHODS run           REDEFINITION.
ENDCLASS.

CLASS /cia/cprx_cl_job_products IMPLEMENTATION.
  METHOD get_subobject.
    rv_subobject = /cia/cprx_if_constants=>log-sub_product.
  ENDMETHOD.

  METHOD run.
    DATA(lv_count) = NEW /cia/cprx_cl_masterdata( )->send_products( io_log = mo_log ).
    mo_log->success( |{ lv_count } products transferred to Praxedo| ).
  ENDMETHOD.
ENDCLASS.
