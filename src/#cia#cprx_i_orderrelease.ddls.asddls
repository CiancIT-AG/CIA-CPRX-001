@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Praxedo Event – Release Warning'
define view entity /CIA/CPRX_I_OrderRelease
  as select from /cia/cprxord as o
    inner join   /cia/cprxsor as r on r.service_order = o.service_order
{
  key o.order_uuid  as OrderUUID,
      r.is_released as ServiceOrderIsReleased,
      cast( case when o.praxedo_id <> '' and r.is_released = '' and o.status <> 'PROCESSED' and o.status <> 'CANCELLED'
                 then 'Service order not released – posting possible only after release'
                 else ''
            end as abap.char(80) ) as ReleaseWarning,
      cast( case when o.praxedo_id <> '' and r.is_released = '' and o.status <> 'PROCESSED' and o.status <> 'CANCELLED'
                 then 2
                 else 0
            end as abap.int1 )      as ReleaseCriticality
}
