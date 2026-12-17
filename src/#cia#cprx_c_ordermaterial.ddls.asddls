@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Praxedo Event – Materials (Admin)'
@Metadata.allowExtensions: true
define view entity /CIA/CPRX_C_OrderMaterial
  as projection on /CIA/CPRX_R_OrderMaterial
{
  key MaterialUUID,
      OrderUUID,
      PraxedoLineId,
      Product,
      Quantity,
      QuantityUnit,
      Plant,
      StorageLocation,
      IsPosted,
      LocalLastChangedAt,

      _Order : redirected to parent /CIA/CPRX_C_Order
}
