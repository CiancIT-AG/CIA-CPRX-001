@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Praxedo Einsatz – Freigabewarnung'
define view entity ZCPRX_I_OrderRelease
  as select from zcprxord as o
    inner join   zcprxsor as r on r.service_order = o.service_order
{
  key o.order_uuid  as OrderUUID,
      r.is_released as ServiceOrderIsReleased,
      cast( case when o.praxedo_id <> '' and r.is_released = '' and o.status <> 'PROCESSED' and o.status <> 'CANCELLED'
                 then 'Serviceauftrag nicht freigegeben – Verbuchen erst nach Freigabe möglich'
                 else ''
            end as abap.char(80) ) as ReleaseWarning,
      cast( case when o.praxedo_id <> '' and r.is_released = '' and o.status <> 'PROCESSED' and o.status <> 'CANCELLED'
                 then 2
                 else 0
            end as abap.int1 )      as ReleaseCriticality
}
