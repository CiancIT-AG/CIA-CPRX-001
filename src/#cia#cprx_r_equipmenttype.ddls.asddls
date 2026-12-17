@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Praxedo Equipment Types'
define root view entity /CIA/CPRX_R_EquipmentType
  as select from /cia/cprxeqt
  association [0..*] to I_TechnicalObjectTypeText as _Text       on $projection.EquipmentType = _Text.TechnicalObjectType
  association [0..1] to /CIA/CPRX_I_SyncStatusVH  as _StatusText on $projection.Status = _StatusText.Status
{
  key equipment_type                                                           as EquipmentType,
      cast( _Text[1: Language = $session.system_language].TechnicalObjectTypeDesc as abap.char(40) ) as EquipmentTypeName, // Built-in type: the draft table must not use an unreleased data element
      is_active                                                                as IsActive,
      praxedo_id                                                               as PraxedoId,
      status                                                                   as Status,
      last_sent_at                                                             as LastSentAt,
      message_text                                                             as MessageText,
      @Semantics.user.createdBy: true
      created_by                                                               as CreatedBy,
      @Semantics.systemDateTime.createdAt: true
      created_at                                                               as CreatedAt,
      @Semantics.user.localInstanceLastChangedBy: true
      last_changed_by                                                          as LastChangedBy,
      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at                                                          as LastChangedAt,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at                                                    as LocalLastChangedAt,

      _StatusText
}
