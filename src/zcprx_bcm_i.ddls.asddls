@EndUserText.label: 'Praxedo: Konfiguration Singleton'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Semantics.valueRange.maximum: '1'
@ObjectModel.semanticKey: [ 'SingletonID' ]
define root view entity ZCPRX_BCM_I
  as select from zcprxcfg{
  key param as SingletonID
}
