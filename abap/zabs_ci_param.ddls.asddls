@EndUserText.label: 'Abstract Entity - CI Print Parameter'
define abstract entity zabs_ci_param
{
  // Giá trị user tích chọn ở popup "Thông tin in" trước khi in (chọn nhiều → FE ghép bằng ", ")
  // FS v9 (16/12/2026): 10.HTS CODE lấy theo app Khai báo mô tả hàng hóa, HTSCode không còn dùng (giữ để FE cũ không lỗi)
  HTSCode     : abap.string(0);
  QuartzSlabs : abap.string(0);
  // FS v9: ngân hàng in ở khung thông tin thanh toán - BIDV / VIETTIN / MB / VIETCOMBANK / AGRIBANK (trống = BIDV)
  Bank        : abap.char(20);
}
