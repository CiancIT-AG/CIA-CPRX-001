@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Praxedo Event – Times (Admin)'
@Metadata.allowExtensions: true
define view entity /CIA/CPRX_C_OrderTime
  as projection on /CIA/CPRX_R_OrderTime
{
  key TimeUUID,
      OrderUUID,
      PraxedoLineId,
      Technician,
      ServiceProduct,
      StartAt,
      EndAt,
      Duration,
      DurationUnit,
      IsPosted,
      LocalLastChangedAt,

      _Order : redirected to parent /CIA/CPRX_C_Order
}
