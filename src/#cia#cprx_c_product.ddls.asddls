@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Praxedo Products (Admin)'
@Metadata.allowExtensions: true
@Search.searchable: true
define root view entity /CIA/CPRX_C_Product
  provider contract transactional_query
  as projection on /CIA/CPRX_R_Product
{
      @Search.defaultSearchElement: true
  @ObjectModel.text.element: [ 'ProductDescription' ]
  key Product,
      @Search.defaultSearchElement: true
      ProductDescription,
      ProductGroup,
      ProductType,
      PraxedoId,
      @ObjectModel.text.element: [ 'StatusText' ]
      Status,
      _StatusText.StatusText as StatusText,
      LastSentAt,
      MessageText,
      LastChangedAt,
      LocalLastChangedAt
}
