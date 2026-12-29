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
3. **Kéo dài cột text** (BA chốt 19/12): bảng FPT `ZTB_IN_CONTAINER` P `kich_thuoc_cout` 20→50, Q/R `date_open`/`date_close` 40→100, S/T/U `packing_list`/`note`/`ghichu` 255→1000. Upload v2 kiểm tra theo độ dài mới; mô tả dòng 2 của template ghi "tối đa N ký tự".
   Test 19/12 client 100: 51 ký tự ở P → lỗi "tối đa 50"; file dài đúng giới hạn → List lưu đủ 50/100/100/1000/1000/1000.
   PDF (form FPT): Packing list + Ghi chú hàng in đủ; Ghi chú Container (cột hẹp trang 1) bị cắt khi tràn trang; P/Q/R 1 dòng bị cắt khi dài → cần sửa form XDP nếu muốn in đủ.

## Update 29/12/2026 (NINHNH) – deploy lại nút "Upload File - v2"
- Lý do: ngày 23/12 FPT deploy app từ source cũ (TR AK3K909619, AK3K909628) nên nút v2 bị mất. Code v2 không đổi, chỉ deploy lại.
- TR **AK3K909692** của FPT (FPT đồng ý cho lưu chung), task AK3K909709. FPT chỉ nên release khi BA test xong.
- Trước khi deploy đã so bản đang chạy với `bsp_goc_18-12`: giống hệt, không mất thay đổi nào của FPT.
- Test DEV client 100 (OD 0006000102 item 20 + 30): nút hiện, file lỗi báo đủ 8 lỗi và không ghi, file đúng upload thành công, dialog "Upload File" và Print PDF của FPT chạy bình thường. ✔
- Giới hạn 10 lần đóng phối: đã bỏ cùng ngày, xem mục dưới.
- Deploy app này từ source khác nhánh `z_in_container` sẽ làm mất nút v2.

### 29/12/2026 (tiếp) – BA: bỏ giới hạn 10 lần đóng phối, cùng TR AK3K909692
- `UploadV2.controller.js`: `MAX_LAN` → `SLOT_LAN` (10 bộ cột trên danh sách); thêm `_readLanTu11` đọc lần ≥ 11 từ `/ZI_IN_CONT_DP_ALL`; tách `_createTemplateV2`. Đọc lỗi thì không tạo file (file thiếu lần mà up lại sẽ mất dữ liệu).
- `uploadFileDialogV2.fragment.xml` + mô tả cột J: "không giới hạn số lần".
- BE: `ZCL_IN_CONT_UPL_V2` ghi lần ≥ 11 vào `ZTB_IN_CONT_DP`; service `ZUI_IN_CONTAINER` thêm `expose ZI_IN_CONT_DP_ALL`.
- Test DEV client 100 (OD 0006000102 item 20 + 30), file ở `casla\BE_IN_CONTAINER_UPL_V2\test_29-12\`:
  - 15 lần (17 dòng): ghi đủ 17/17, List hiện "5 lần (11-15)" / "2 lần (11-15)", PDF 2 trang đủ 15 lần, tổng 17 cái / 30 thùng / 555 kg. ✔
  - Tải template (17 dòng) rồi up lại: dữ liệu không đổi. ✔
  - Up lại ít lần hơn: lần 11–15 cũ được xoá. Up thành đóng thường: hết đóng phối. ✔
  - File lỗi (lần 1000, trùng lần 12, tổng SL vượt): báo đủ, không ghi. ✔
