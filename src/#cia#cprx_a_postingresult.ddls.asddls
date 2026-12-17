@EndUserText.label: 'Praxedo: Posting Result'
define abstract entity /CIA/CPRX_A_PostingResult
{
  ServiceConfirmation : abap.char(10);
  Status              : abap.char(12);
  MessageText         : abap.char(220);
}
