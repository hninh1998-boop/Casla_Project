@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'zi_ci_text'
@Metadata.ignorePropagatedAnnotations: true
define view entity zi_ci_text
  as select from ztb_ci_text
{
  key proforma    as ProFormaInvoice,
  key item        as Item,
      invoice_no  as InvoiceNo,
      mbl         as MBL,
      hbl         as HBL,
      eta         as ETA,
      vessel_name as VesselName,
      etd         as ETD,
      container_no as ContainerNo,
      port_dest   as PortOfDestination,
      changed_by  as ChangedBy,
      changed_at  as ChangedAt
}
