@EndUserText.label: 'Praxedo: Report Result'
define abstract entity /CIA/CPRX_A_ReportResult
{
  ReportStatus  : abap.char(12);
  ReportMessage : abap.char(220);
  PraxedoUUID   : abap.char(40);
}
