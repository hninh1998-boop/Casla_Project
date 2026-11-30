@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Int.View - Data Upload thùng mẫu'
@Metadata.ignorePropagatedAnnotations: true
define view entity zi_d_thung
  as select from ztb_d_thung
  association [0..1] to zi_msg_sta_mass_pr_vh as _OverallStatus on $projection.Messagetype = _OverallStatus.Status
  association        to parent zi_m_thung     as _ManageFile    on $projection.Uuidfile = _ManageFile.Uuid
{
  key uuid                  as Uuid,
  key uuidfile              as Uuidfile,
      messagetype           as Messagetype,

      // W = cảnh báo (vẫn ghi dữ liệu) - FS v0.02
      case messagetype
      when '' then 0
      when 'E' then 1
      when 'W' then 2
      when 'S' then 3
      else 0
      end                   as Criticality,

      message               as Message,

      type                  as Type,
      so_khsx               as SoKhsx,
      so_thung              as SoThung,
      material              as Material,
      // Batch: bỏ khỏi template từ FS v0.02, giữ cột để không đổi cấu trúc bảng đã transport
      batch                 as Batch,
      quantity              as Quantity,

      // Số lượng để hiển thị: bỏ số 0 thừa sau dấu thập phân (20.000 → 20, 20.100 → 20.1, 20.123 giữ nguyên)
      // Ép kiểu về CHAR(20) để khớp cột quantitytext của bảng draft ZTB_D_THUNGD
      cast( replace_regexpr( pcre          => '[.]?0+ *$',
                             value         => cast( quantity as abap.char( 20 ) ),
                             with          => '',
                             result_length => 20 ) as abap.char( 20 ) ) as QuantityText,
      storage_location      as StorageLocation,
      customer              as Customer,
      ngay_nhap_kho         as NgayNhapKho,
      tem                   as Tem,
      // KhoiLuong = Net weight (không gồm thùng), GrossWeight = Gross weight (gồm thùng)
      khoi_luong            as KhoiLuong,
      gross_weight          as GrossWeight,

      @Semantics.user.createdBy: true
      created_by            as CreatedBy,
      @Semantics.systemDateTime.createdAt: true
      created_at            as CreatedAt,
      @Semantics.user.lastChangedBy: true
      last_changed_by       as LastChangedBy,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at as LocalLastChangedAt,
      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at       as LastChangedAt,

      //Association
      _OverallStatus,
      _ManageFile
}
