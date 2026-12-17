# Commercial Invoice + Packing List (khách AT): logic hiện tại

Đọc từ DEV (AK3 080, package ZPK_CI) ngày 16/12/2026. Mục 1–5 mô tả code theo FS v8 (trước khi sửa); các thay đổi theo FS v9 ghi ở mục 6.

## 1. Object và nơi lưu
| Phần | Object |
|---|---|
| App FE | BSP `ZCI_OV4` (Casla_Project nhánh `zci_ov4`, LR V4 + Object Page) = bản deploy trên DEV |
| Service | `ZUI_CI` / binding `ZUI_CI_OV4` (OData V4), chỉ expose `zce_ci_h` + `zce_ci_i` |
| Entity | `zce_ci_h` (màn hình ngoài, 1 dòng / Pro-forma), `zce_ci_i` (màn hình chi tiết, 1 dòng / billing item + batch) |
| Query | `ZCL_CE_CI_Q` → `ZCL_CE_CI_F01=>main` (toàn bộ logic lấy dữ liệu) |
| Behavior | `ZBP_CE_CI_H` (in PDF CI/PL, Excel, Change header, sửa N.W/G.W) |
| Excel | `ZCL_CE_CI_XLSX` (tự sinh xlsx, logo lấy từ ảnh trong template `zci_pdf`) |
| Bảng Z | `ZTB_CI_TEXT` (Invoice#, MB/L, HB/L, Vessel, ETD, ETA theo Pro-forma, item = 000000), `ZTB_CI_ITEM` (N.W/G.W điền tay theo Pro-forma + billing item + batch) |
| Template PDF | `zcore_tb_temppdf` id `zci_pdf` (CI), `zpl_pdf` (PL). Đây là dữ liệu: client 080 không có, nằm ở client 100. Bản thiết kế = 2 file XDP trong thư mục FS |
| Bỏ không dùng | `zce_ci` + `zbp_ce_ci` (entity phẳng cũ, không có trong service), `zce_ci_vh_hts`, `zce_ci_vh_slabs`, `zcl_ce_ci_vh` (dropdown nay nằm cứng trong FE) |

Git và DEV: từ 16/12/2026 thư mục `abap/` của nhánh `zci_ov4` và nhánh `ZPK_CI` của Casla_BE (định dạng abapGit, sinh bằng `tools/ci_abapgit.py`) đều = DEV sau khi làm FS v9, gồm cả 3 object VH.

## 2. Chọn dữ liệu (F01=>main)
- Khách: lấy BP có `SearchTerm1 LIKE 'AT%'` và `CustomerAccountGroup = 'CUST'` → range Payer.
- Billing: `F8`, chưa hủy (`BillingDocumentIsCancelled` và `CancelledBillingDocument` đều trống), Payer nằm trong range trên, lọc thêm theo Sales org / Date / Pro-forma / Customer.
  - Danh sách: item TAN có qty ≠ 0, cộng thêm CB99/CBLN.
  - In / Excel / màn hình chi tiết: chỉ lấy item TAN.
- **To**: BP category 2 → Name2 + Name3 + Name4 (nối liền, không có dấu cách); category 1 → FullName.
- **Add**: Street, Street2–4, City, tên nước (ngôn ngữ đăng nhập). Chỉ bỏ phần trống rồi nối bằng ", ". Phần xử lý dấu phẩy cuối như FS mô tả chưa làm. **Tel** = số điện thoại địa chỉ mặc định, có số máy lẻ thì thêm "-ext".
- **Date** = BillingDocumentDate (in dd-MMM-yy). **PO** = PurchaseOrderByCustomer của SO.
- **AZT ID** = `I_SalesOrderItem.MaterialByCustomer`. **Vendor ID** = cố định 223637.
- **Quantity** = BillingQuantity. **Amount** = ConditionAmount ZPR0 (không có thì ZPR2). **Unit price** = Amount / Quantity.
- **LOT** = `D_(Z_SHADE_1 của batch)_(mmddyyyy từ 6 số đầu của batch)(Z_CHE_DO_MAI của material)`. Batch lấy từ delivery item TAN; nếu item đã tách batch thì lấy các item con (`HigherLvlItmOfBatSpltItm`). Thiếu 1 trong 3 phần thì không có lot. Lot trên header = gộp các lot, không lặp lại.
- **Vessel** = long text Z038 của billing. **ETD** = long text Z010 của **delivery** (FS ghi lấy từ header text của Pro-forma). **Container No** = long text Z006 của delivery. Có giá trị điền tay ở `ZTB_CI_TEXT` thì Vessel và ETD lấy giá trị điền tay.
- **Port of loading / destination** = IncotermsLocation1 / 2. **Price term** = IncotermsClassification + " " + TransferLocation. **Country of origin** = "VIETNAM".
- **Size L/W/H**: lấy từ `I_ProductUnitsOfMeasure` (ưu tiên đơn vị bán); không có thì lấy classification MARA `Z_CHIEU_DAI` / `Z_CHIEU_RONG` / `Z_DO_DAY_2`.
- **SQM**: UoM có M2 → Qty × Denominator / Numerator; base unit là M2 → Qty × Numerator / Denominator; làm tròn 2 số lẻ.
- **N.W / G.W** (Packing List, theo từng batch):
  - Product group 320001: N.W = tổng `Z_KHOI_LUONG_2` (MCH1); G.W = N.W + trọng lượng phương tiện. Trọng lượng phương tiện: lấy `YY1_PTDHHEADER_DLH` trên delivery → tra `ZR_TLPTDH` (so mã sau khi bỏ số 0 đầu).
  - Product group khác: user điền tay bằng nút Edit trên màn hình chi tiết, lưu `ZTB_CI_ITEM`.
- Chưa có Product hierarchy, bảng tra mô tả hàng hóa hay thùng mẫu.

## 3. Màn hình (FE)
- **List**: 1 dòng / Pro-forma, gồm To, Invoice#, Date, PO, MB/L, HB/L, Vessel, ETD, ETA, Container, các Port, Price term, Origin.
  - Nút **Change header** (chọn nhiều dòng): nhập Invoice#, MB/L, HB/L, Vessel, ETD, ETA. Để trống = giữ nguyên, nhập "D" = xóa.
  - Menu **Export PDF** (Commercial Invoice / Packing List) và **Export Excel** (CI / PL). Trước khi in luôn hiện popup "Thông tin in" gồm 10. HTS CODE và 12., cả hai là MultiComboBox với danh sách **cố định trong FE**: HTS = 6810990020 / 6810990040 / 70200060; mục 12 = 7 lựa chọn QUARTZ/GLASS. Giá trị chọn được ghép bằng ", ". Nhiều Pro-forma → 1 file PDF gộp, hoặc 1 file xlsx với mỗi Pro-forma 1 sheet.
- **Object Page**: sửa được các trường header bằng Edit/Save chuẩn. Bảng Items là các dòng batch; nút Edit chỉ mở N.W/G.W cho dòng có product group khác 320001.
  - Cột hiện có: PO, Material, AZT, Vendor, Qty, N.W, G.W, L/W/H, LOT, Unit price, Amount.

## 4. Form in
- **CI** (`zci_pdf`): bảng 1 dòng / billing item TAN (PO, AZT, 223637, Qty, Unit price, Amount).
  - Các dòng tổng: SUB TOTAL, DISCOUNT (ZC03), CLAIM/CREDIT (ZC01+ZC02), TOTAL = cộng cả 3. Dòng DISCOUNT và CLAIM luôn in, kể cả khi bằng 0.
  - In word theo TOTAL (USD).
  - Remarks 1–11; mục 12 chỉ in khi user có chọn.
- **PL** (`zpl_pdf`): 1 dòng / batch, Package # chạy từ 1.
  - Cột: AZT, L, W, H, SQM, PCS (= ActualDeliveryQuantity), N.W, G.W, LOT.
  - Dòng TOTAL: "n PACKAGES", tổng SQM / PCS / N.W / G.W.
- **Text cố định** (trong XDP và trong `ZCL_CE_CI_XLSX`): tên công ty "CASABLANCA VIETNAM JSC" ở đầu form, "CASABLANCA VIET NAM JSC" ở dòng ký tên; thông tin ngân hàng cố định BIDV (chỉ ở CI).
- Lỗi khi render ADS hoặc khi gộp PDF bị bỏ qua, không báo cho user.

## 5. Điểm lệch / lỗi nhỏ đã thấy
1. Cột Sales Organization trên danh sách luôn trống (main không đổ giá trị). Filter vẫn đúng.
2. ETD lấy Z010 của delivery, còn FS ghi lấy header text của Pro-forma.
3. PO và Container chỉ lấy theo dòng đầu (1 PO / 1 delivery cho mỗi Pro-forma).
4. To nối Name2–4 không có dấu cách. Địa chỉ chưa xử lý dấu phẩy cuối như FS.
5. DISCOUNT / CLAIM bằng 0 vẫn in ra.
6. Template là dữ liệu từng client (080 không có) → mỗi hệ thống phải upload lại qua app Template PDF.

## 6. Thay đổi theo FS v9 (16/12/2026, TR AK3K909475)
**Backend (ZPK_CI)**
- `ZABS_CI_PARAM` / `ZCE_CI`: thêm tham số `Bank` (char 20). `HTSCode` vẫn còn để không đổi chữ ký action, FE gửi rỗng.
- `ZCL_CE_CI_F01`:
  - Tên công ty dùng hằng `gc_company_name` = "CASABLANCA VIET NAM ONE MEMBER CO., LTD" (đầu form và dòng ký tên, cả CI và PL).
  - **AZT ID** và **10. HTS CODE** lấy từ app "Khai báo mô tả hàng hóa" (`ZRAP_R_DESC_GOODS`, package ZPK_DESCRIPTION_GOOD), tìm theo SoldToParty + CompanyCode hiệu lực, thứ tự FS: khách+material → material → khách+PH → PH. Từ 17/12/2026: ô PH khai báo khớp khi bằng node của material hoặc bất kỳ node cấp trên nào (VD material thuộc 2010101 → khớp 2010101, 20101, 201, 2; ưu tiên node gần nhất); mức khách+material và material còn khớp cả dòng để trống PH. Trước đó phải khớp đúng node cha trực tiếp, nên các dòng BA khai PH cấp trên (20101, 20301) không bao giờ lên. Dòng khai báo để trống Company code không được dùng. Không tìm thấy thì AZT = MaterialByCustomer như cũ, HTS để trống; nhiều HTS thì nối ", ".
  - **Ngân hàng**: `get_bank_lines( bank )` trả về các dòng của sheet "Ngân hàng" trong FS (BIDV / VIETTIN / MB / VIETCOMBANK / AGRIBANK). Riêng dòng Beneficiary Name dùng tên công ty mới (`gc_company_name`) thay cho "Casablanca Vietnam Joint Stock Company" trong FS (user xác nhận 16/12/2026).
  - **Price Adjustment Credit** (chỉ CI) = ZC05 + ZC06.
  - **Product hierarchy** (cột mới của PL) = PARENTNODE trong `I_ProdUnivHierarchyNodeBasic`, hierarchy PH_SALES_6730, hiệu lực theo ngày billing (chỉ tra, không tạo).
  - **N.W / G.W** với product group khác 320001: lấy từ app Quản lý thùng mẫu (`ZTB_CUSTOM_HU`) theo delivery + material; nếu user đã nhập tay ở `ZTB_CI_ITEM` thì giữ giá trị nhập tay.
  - Đọc `zi_ci_text` bằng range thay cho FOR ALL ENTRIES.
  - 17/12/2026: nhánh in PDF/Excel và màn hình chi tiết (keys từ `get_invoice_keys`) bỏ dòng TAN có `BillingQuantity` = 0, giống danh sách (trước chỉ lọc TAN nên dòng số lượng 0 vẫn in, VD 90000970 item 1).
- `ZBP_CE_CI_H`:
  - Không lấy HTS từ popup nữa.
  - Các dòng DISCOUNT / CLAIM / Price Adjustment chỉ gửi khi khác 0. Tên subform là `RowDisc` / `RowClaim` / `RowAdj` (không dùng `Row4` / `Row5`).
  - Lý do: nếu bỏ một subform tùy chọn trùng tên với subform ở cấp cao hơn (Table2/Row4 và Table1/Row4), ADS ghép dữ liệu nhầm và REMARKS, khung ngân hàng in ra trống.
  - Khung ngân hàng `DataBank` (Table1/Row5/Sub4.3) gửi cho cả CI và PL.
- `ZCL_CE_CI_XLSX`: thêm method `bank_rows` (khung ngân hàng có cả ở PL), tên công ty mới, dòng Price Adjustment, ẩn dòng bằng 0.
  - 17/12/2026: method `item_height` tính chiều cao dòng hàng theo AZT ID (ô gộp B:C, ~36 ký tự/dòng, 15.75pt/dòng, tối thiểu 33 ở CI / 31.5 ở PL) vì Excel không tự giãn dòng có ô gộp.
  - 17/12/2026: Excel CI cột A (PO#) giữ 15.29, ô wrapText; `item_height` thêm `iv_po` → dòng cao thêm khi PO dài (~14 đơn vị chữ số/dòng, ước lượng Arial 12).

**Template (2 file XDP trong repo này)**
- Đổi tên công ty.
- Thêm field `DataBank` ở Table1/Row5/Sub4.3 cho CI và PL.
- Bảng tổng của CI: `RowDisc`, `RowClaim`, `RowAdj` là các dòng tùy chọn (`occur min=0 max=1`).
- Ô chữ ký (Table4) của CI và PL: `columnWidths` 127mm 63.5mm → 105mm 85.5mm để tên công ty mới in trên 1 dòng.
- CI Table2 (17/12/2026): cột PO# giữ cố định 19.05mm, ô PO (Row2/Cell1) `multiLine` → số PO dài tự xuống dòng (BA không muốn cột tự nới rộng). Đã thử script `initialize` đặt lại `columnWidths` rồi bỏ. Lưu ý nếu viết script XFA: không đặt tên biến trùng thuộc tính subform (`w`, `h`, `x`, `y`), tránh `String()` → lỗi "Argument mismatch".
- Dòng hàng (Table2/Row2) của CI và PL (17/12/2026): ô AZT ID (Cell2) bật `multiLine`, các ô trong dòng đổi `h` → `minH` để AZT ID dài tự xuống dòng và dòng giãn cao theo nội dung.
- Đã upload lên client 100 (`zci_pdf`, `zpl_pdf`). Template là dữ liệu từng client: hệ thống khác phải upload lại qua app Template PDF.

**FE (`webapp/ext/controller/PDF.controller.js`)**
- Popup "Thông tin in": bỏ ô 10. HTS CODE, thêm ô chọn **Ngân hàng** (bắt buộc, mặc định BIDV, lần sau giữ lựa chọn trước); ô 12. giữ nguyên.
- Tham số `Bank` gửi cho cả 4 action (PDF CI / PDF PL / Excel CI / Excel PL).
- Đã deploy BSP `ZCI_OV4` vào TR AK3K909475.

**Đã test trên client 100**
- 79 Pro-forma × (Excel CI, PDF CI, PDF PL) và 52 × Excel PL, đổi lần lượt các ngân hàng: không lỗi; SWIFT đúng từng ngân hàng; TOTAL = SUB TOTAL + các dòng đang hiện; không in dòng bằng 0.
- Thử qua app: CI chọn Vietcombank, PL chọn MB bank (đơn 90000955).
- Chưa test được Price Adjustment: client 100 chưa có dữ liệu ZC05/ZC06.

**Còn mở**
