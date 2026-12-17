@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Praxedo Extension Classes (Admin)'
@Metadata.allowExtensions: true
@Search.searchable: true
define root view entity /CIA/CPRX_C_Extension
  provider contract transactional_query
  as projection on /CIA/CPRX_R_Extension
{
  key ExtensionUUID,
      @ObjectModel.text.element: [ 'AreaText' ]
      Area,
      _AreaText.AreaText as AreaText,
      @Search.defaultSearchElement: true
      ClassName,
      Sequence,
      IsActive,
      @Search.defaultSearchElement: true
      Description,
      CheckStatus,
      CheckMessage,
      CheckCriticality,
      CreatedBy,
      CreatedAt,
      LastChangedBy,
      LastChangedAt,
      LocalLastChangedAt
}
