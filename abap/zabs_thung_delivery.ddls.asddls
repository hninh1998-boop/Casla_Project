@EndUserText.label: 'Abs.Ent. - Update Delivery thùng mẫu'
define abstract entity zabs_thung_delivery
{
  @EndUserText.label: 'Lệnh xuất hàng (OD) - để trống để xóa'
  @Consumption.valueHelpDefinition: [{ entity: { name: 'I_OutboundDelivery', element: 'OutboundDelivery' } }]
  Delivery : vbeln_vl;

}
