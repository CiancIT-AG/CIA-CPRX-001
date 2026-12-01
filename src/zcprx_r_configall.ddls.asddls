@EndUserText.label: 'Praxedo: Konfiguration'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Semantics.valueRange.maximum: '1'
@ObjectModel.semanticKey: [ 'SingletonID' ]
@UI: {
  headerInfo: {
    typeName: 'ConfigAll'
  }
}
define root view entity ZCPRX_R_ConfigAll
  as select from I_Language
    left outer join ZCPRXCFG on 0 = 0
  composition [0..*] of ZCPRX_R_Config as _Config
{
  @UI.facet: [ {
    id: 'Config', 
    purpose: #STANDARD, 
    type: #LINEITEM_REFERENCE, 
    label: 'Praxedo: Parameter', 
    position: 1 , 
    targetElement: '_Config'
  } ]
  @UI.lineItem: [ {
    position: 1 
  } ]
  key 1 as SingletonID,
  _Config,
  @UI.hidden: true
  max( ZCPRXCFG.LAST_CHANGED_AT ) as LastChangedAtMax
}
where I_Language.Language = $session.system_language
