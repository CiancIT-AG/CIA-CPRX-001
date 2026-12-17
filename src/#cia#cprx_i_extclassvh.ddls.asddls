@EndUserText.label: 'Praxedo Extension Classes (Value Help)'
@ObjectModel.query.implementedBy: 'ABAP:/CIA/CPRX_CL_EXT_CLASS_VH'
@ObjectModel.dataCategory: #VALUE_HELP
@Search.searchable: true
define custom entity /CIA/CPRX_I_ExtClassVH
{
      @EndUserText.label: 'Class'
      @ObjectModel.text.element: [ 'Description' ]
      @Search.defaultSearchElement: true
  key ClassName   : abap.char(30);
      @EndUserText.label: 'Description'
      @Semantics.text: true
      @Search.defaultSearchElement: true
      Description : abap.char(60);
}
