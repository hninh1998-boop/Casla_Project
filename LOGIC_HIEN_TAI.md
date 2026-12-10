# In TTS (Thẻ tài sản cố định) — logic FE hiện tại

Ghi lại ngày 10/12/2026, trước khi cập nhật logic mới. Code trong branch này đã được so với app đang deploy trên DEV (BSP `ZTTS`, client 080): controller, Component, annotation, i18n giống hệt; manifest/index.html chỉ khác phần do build tự thêm.

BE và logic dữ liệu: repo Casla_BE, branch `ZPK_TTS`, file `LOGIC_HIEN_TAI.md`.

## App

- ID `ztts`, List Report (Fiori elements V2, `@sap/generator-fiori:lrop`), UIAD `ZTTS_UI5R`.
- Service `/sap/opu/odata/sap/ZUI_CE_TTS_OV2/`, annotation `ZUI_CE_TTS_OV2_VAN` + `annotations/annotation.xml`.
- `ui5-deploy.yaml`: BSP `ZTTS`, package `ZPK_TTS`, TR `AK3K905577` (TR cũ, phải đổi khi deploy lần sau).

## Nút In PDF (`ext/controller/ListReportExt.controller.js`)

1. Lấy các dòng đã chọn trong SmartTable (GridTable: dùng `getSelectedContexts` của MultiSelectionPlugin nếu có, không thì `getSelectedIndices`; ResponsiveTable: `getSelectedContexts`). Không chọn dòng nào → "Vui lòng chọn ít nhất 1 dòng."
2. Gọi function import `btnPrintPDF` (POST) với `companyCode`, `masterFixedAsset`, `fixedAsset` là chuỗi cách nhau bởi dấu phẩy, theo thứ tự dòng chọn.
3. Nhận `fileContent` base64 (PDF đã gộp, mỗi tài sản một trang), đổi sang Blob và hiện xem trước trong dialog.

## Branch khác

`zce_tts_chk`: bản thử trỏ service `ZUI_CE_TTS_CHK_OV2`, không phải app đang chạy.
