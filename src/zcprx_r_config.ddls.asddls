@EndUserText.label: 'Praxedo: Parameter'
@AccessControl.authorizationCheck: #MANDATORY
@Metadata.allowExtensions: true
define view entity ZCPRX_R_Config
  as select from ZCPRXCFG
  association to parent ZCPRX_R_ConfigAll as _ConfigAll on $projection.SingletonID = _ConfigAll.SingletonID
{
  key PARAM as Param,
  VALUE as Value,
  @Semantics.systemDateTime.lastChangedAt: true
  LAST_CHANGED_AT as LastChangedAt,
  @Consumption.hidden: true
  1 as SingletonID,
  _ConfigAll
}
