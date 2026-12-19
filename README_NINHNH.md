# App Biên bản đóng Container (FPT) – BSP `Z_IN_CONTAINER`

NINHNH - update ngày 18/12/2026 - thêm nút **"Upload File - v2"** (template đóng phối dạng dọc theo FS `Template_Dong_Phoi (Chot).xlsx`). TR **AK3K909522**.

## Nguồn của project này
- FPT không bàn giao project FE. Project này được dựng lại ngày 18/12 từ các file nguồn trên BSP `Z_IN_CONTAINER` (DEV):
  `*-dbg.controller.js` → `webapp/ext/controller/*.controller.js`, `Component-dbg.js` → `webapp/Component.js`,
  `thirdparty/exceljs-dbg.js` → `webapp/thirdparty/exceljs.js`; manifest, i18n, annotation, fragment, index.html giữ nguyên.
- Bản gốc tải về để đối chiếu: `casla\BE_IN_CONTAINER_UPL_V2\bsp_goc_18-12\`.
- **Deploy lại = ghi đè toàn bộ app FPT.** Các file của FPT giữ nguyên từng dòng (đã so sánh), chỉ thêm file mới.

## Thay đổi (chỉ THÊM, không sửa logic của FPT)
| File | Thay đổi |
|---|---|
| `webapp/ext/controller/UploadV2.controller.js` | **mới** – mở dialog v2, tải template dọc, gọi action `ExcelUploadV2` |
| `webapp/ext/fragment/uploadFileDialogV2.fragment.xml` | **mới** – dialog riêng, mọi ID có hậu tố `V2` (FPT dùng ID toàn cục `idFileUpload`…) |
| `webapp/manifest.json` | thêm action `UploadV2` ("Upload File - v2") vào thanh công cụ bảng + thêm `zincontainer.ext.controller.UploadV2` vào `controllerNames` (JSON không cho comment nên ghi ở đây) |
| `ui5-deploy-local.yaml` | cấu hình deploy BSP `Z_IN_CONTAINER`, package `ZPK_IN_CONTAINER`, TR AK3K909522 |

Không đổi: `Upload.controller.js` (nút "Upload File" FPT), `Container.controller.js` (Print PDF), `ListReportExt.controller.js` (Save – đang ẩn), fragment FPT, i18n, annotation.

## BE liên quan (TR AK3K909522) – Casla_BE nhánh `ZPK_IN_CONTAINER`
- `ZCL_IN_CONT_UPL_V2` (class mới): đọc file, kiểm tra cả file, ghi vào 10 bộ cột đóng phối có sẵn của `ZTB_IN_CONTAINER` (lần n → bộ cột n, `DONG_PHOI = 'X'`).
- `ZI_IN_CONTAINER` / `ZC_IN_CONTAINER` (BDEF): thêm `static action ExcelUploadV2` / `use action ExcelUploadV2`.
- `ZBP_I_IN_CONTAINER` (include implementations): thêm local handler class `lhc_upload_v2` (30 dòng), không sửa dòng nào của FPT.

## Build / deploy
```
npx ui5 build --config=ui5.yaml --clean-dest --dest dist
npx fiori deploy --config ui5-deploy-local.yaml -y
```

## Test trên DEV client 100 (18/12/2026, OD 0006000102 item 20 + 30, plant 6711)
File test + ảnh PDF: `casla\BE_IN_CONTAINER_UPL_V2\test_18-12\` (dữ liệu trước test: `snapshot_truoc_test.json`).
- Download template v2: đúng tiêu đề/mô tả của BA; item đã có lần 1 ra 1 dòng J=1, item chưa có lần ra dòng đóng thường. ✔
- File lỗi (`test_v2_loi_excel.xlsx`): báo đủ 8 lỗi (KT thùng sai dạng, lần 12 > 10, item không có trong SAP, tổng SL phối > SL, trùng lần, Số thùng/KG/KT lệch trong cùng lần), không ghi gì. ✔
- File đúng (`test_v2_dung_excel.xlsx`, 2 lần × 2 item): "Upload thành công 2 dòng hàng (2 đóng phối, 0 đóng thường)"; list có lần 1/2 + P..U; Print PDF (form đóng phối FPT) đúng: 17 cái, 3 thùng, 33 kg. ✔
- Nút FPT: Print PDF chạy; dialog "Upload File" vẫn mở được cùng lúc với dialog v2, không lỗi console. ✔
- Lỗi phát hiện khi test và đã sửa (class ZCL_IN_CONT_UPL_V2): XCO chọn vùng từ cột B trả về đủ dòng nhưng mọi ô rỗng → đọc từ cột A như FPT (thêm `col_a`). Thông báo sai template in kèm giá trị D1/J1/B1 đọc được.
- Lưu ý: cột **Số Container / Số chì trên List lấy từ text header OD (Z006/Z029)**, không lấy từ bảng Z → giá trị B/C trong file chỉ lưu vào bảng Z, không đổi được Container hiển thị (giống FPT).

## Update 19/12/2026 (BA, NINHNH)
1. **Cột text P..U chỉ nhập ở dòng đầu tiên của mỗi Container** (Phân loại Cont, Ngày giờ vào / đóng xong, Packing list, Ghi chú hàng, Ghi chú Container).
   - FE `UploadV2.controller.js`: template chỉ điền P..U ở dòng đầu của mỗi Container (Container + Số chì; trống thì theo OD), mô tả dòng 2 ghi rõ; dialog v2 thêm hướng dẫn.
   - BE `ZCL_IN_CONT_UPL_V2` bước **5b**: dòng sau để trống → lấy theo dòng đầu; dòng sau nhập khác dòng đầu → báo lỗi. Bỏ kiểm tra cũ "P..U giống nhau trong cùng item" ở 6a.
2. **Nút "Upload File - v2" chìm khi chưa chọn dòng**: `manifest.json` action `UploadV2` đổi `"requiresSelection": true` (giống Print PDF / Upload File của FPT).
3. Độ dài cột text (bảng FPT `ZTB_IN_CONTAINER`, chưa sửa – chờ BA chốt độ dài): P `kich_thuoc_cout` 20, Q `date_open` 40, R `date_close` 40, S `packing_list` 255, T `note` 255, U `ghichu` 255.
   Kéo dài được: dữ liệu cũ không mất; ECUS/CO không đọc các cột này; CDS ZI/ZC lấy theo bảng, popup Change dùng `string`. Rủi ro: ô in trên form PDF của FPT có kích thước cố định → cần test in.
