@EndUserText.label: 'Praxedo: Transfer Result'
define abstract entity /CIA/CPRX_A_SyncResult
{
  PraxedoId   : abap.char(40);
  Status      : abap.char(12);
  MessageText : abap.char(220);
}
