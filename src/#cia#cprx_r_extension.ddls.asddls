@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Praxedo Extension Classes'
define root view entity /CIA/CPRX_R_Extension
  as select from /cia/cprxenh
  association [0..1] to /CIA/CPRX_I_ExtAreaVH as _AreaText on $projection.Area = _AreaText.Area
{
  key extension_uuid        as ExtensionUUID,
      area                  as Area,
      class_name            as ClassName,
      sequence              as Sequence,
      is_active             as IsActive,
      description           as Description,
      check_status          as CheckStatus,
      check_message         as CheckMessage,
      // UI criticality of the check: 1 red, 3 green, 0 unchecked (not persisted)
      cast( case check_status
              when 'E' then 1
              when 'S' then 3
              else 0
            end as abap.int1 )  as CheckCriticality,
      @Semantics.user.createdBy: true
      created_by            as CreatedBy,
      @Semantics.systemDateTime.createdAt: true
      created_at            as CreatedAt,
      @Semantics.user.localInstanceLastChangedBy: true
      last_changed_by       as LastChangedBy,
      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at       as LastChangedAt,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at as LocalLastChangedAt,

      _AreaText
}
