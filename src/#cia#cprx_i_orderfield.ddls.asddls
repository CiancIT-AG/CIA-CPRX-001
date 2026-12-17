@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Praxedo Event – Custom Fields'
@Metadata.allowExtensions: true
define view entity /CIA/CPRX_I_OrderField
  as select from /cia/cprxfld
{
  key order_uuid  as OrderUUID,
  key direction   as Direction,
  key field_key   as FieldKey,
      field_value as FieldValue,
      target      as Target,
      cast( case direction
              when 'O' then 'To Praxedo'
              when 'I' then 'From Praxedo'
              else ''
            end as abap.char(20) ) as DirectionText,
      changed_at  as ChangedAt
}
