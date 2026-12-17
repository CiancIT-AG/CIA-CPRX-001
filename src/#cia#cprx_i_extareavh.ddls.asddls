@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Praxedo Extension Area'
@ObjectModel.resultSet.sizeCategory: #XS
@ObjectModel.dataCategory: #VALUE_HELP
define view entity /CIA/CPRX_I_ExtAreaVH
  as select from DDCDS_CUSTOMER_DOMAIN_VALUE_T( p_domain_name: '/CIA/CPRX_EXT_AREA' )
{
      @ObjectModel.text.element: [ 'AreaText' ]
  key cast( value_low as abap.char(20) ) as Area,
      @Semantics.text: true
      text                               as AreaText
}
where
  language = $session.system_language
