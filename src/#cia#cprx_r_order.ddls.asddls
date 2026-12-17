@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Praxedo Order / Event'
define root view entity /CIA/CPRX_R_Order
  as select from /cia/cprxord
  composition [0..*] of /CIA/CPRX_R_OrderTime     as _Time
  composition [0..*] of /CIA/CPRX_R_OrderMaterial as _Material
  association [0..1] to I_Customer                as _SoldToParty on $projection.SoldToParty = _SoldToParty.Customer
  association [0..1] to I_Customer                as _ShipToParty on $projection.ShipToParty = _ShipToParty.Customer
  association [0..1] to I_Equipment               as _Equipment   on $projection.Equipment = _Equipment.Equipment
  association [0..1] to /CIA/CPRX_I_OrderStatusVH as _StatusText  on $projection.Status = _StatusText.Status
  association [0..1] to /CIA/CPRX_I_OrderRelease  as _Release     on $projection.OrderUUID = _Release.OrderUUID
  association [0..*] to /CIA/CPRX_I_OrderField    as _Field       on $projection.OrderUUID = _Field.OrderUUID
{
  key order_uuid            as OrderUUID,
      praxedo_id            as PraxedoId,
      service_order         as ServiceOrder,
      service_order_item    as ServiceOrderItem,
      description           as Description,
      sold_to_party         as SoldToParty,
      ship_to_party         as ShipToParty,
      equipment             as Equipment,
      technician            as Technician,
      planned_start         as PlannedStart,
      planned_end           as PlannedEnd,
      status                as Status,
      praxedo_status        as PraxedoStatus,
      praxedo_uuid          as PraxedoUUID,
      report_status         as ReportStatus,
      report_attached_at    as ReportAttachedAt,
      report_message        as ReportMessage,
      service_confirmation  as ServiceConfirmation,
      sync_required         as SyncRequired,
      last_sync_at          as LastSyncAt,
      last_fetch_at         as LastFetchAt,
      posted_at             as PostedAt,
      message_text          as MessageText,
      // UI criticality: 1 red, 2 yellow, 3 green, 0 neutral (not persisted)
      cast( case status
              when 'ERROR'      then 1
              when 'IN_PROCESS' then 2
              when 'RECEIVED'   then 2
              when 'PROCESSED'  then 3
              when 'SENT'       then 3
              else 0
            end as abap.int1 )  as StatusCriticality,
      cast( case report_status
              when 'ERROR'    then 1
              when 'OPEN'     then 2
              when 'ATTACHED' then 3
              else 0
            end as abap.int1 )  as ReportCriticality,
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

      _Release,
      _Field,
      _Time,
      _Material,
      _SoldToParty,
      _ShipToParty,
      _Equipment,
      _StatusText
}
