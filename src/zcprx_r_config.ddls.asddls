@EndUserText.label: 'Praxedo: Parameter'
@AccessControl.authorizationCheck: #MANDATORY
@Metadata.allowExtensions: true
define view entity ZCPRX_R_Config
  as select from zcprxcfg
  association to parent ZCPRX_R_ConfigAll as _ConfigAll on $projection.SingletonID = _ConfigAll.SingletonID
{
  key param           as Param,
      value           as Value,
      description     as Description,
      category        as Category,
      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at as LastChangedAt,
      @Consumption.hidden: true
      1               as SingletonID,
      _ConfigAll
}
