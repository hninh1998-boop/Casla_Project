/*
 * NINHNH - update ngày 18/12/2026 - controller MỚI cho nút "Upload File - v2"
 * Lý do: BA đổi template đóng phối sang dạng dọc (FS "Template_Dong_Phoi (Chot).xlsx"):
 *   - Dòng 1 = tiêu đề, dòng 2 = mô tả, dữ liệu từ dòng 3, cột B..U (cột A để trống).
 *   - 1 dòng = 1 OD item trong 1 lần đóng. Cột J = Lần đóng phối 1, 2, 3... (trống = đóng thường).
 * Không sửa controller Upload.controller.js (nút "Upload File" của FPT).
 * Gọi action MỚI ExcelUploadV2 (BE: ZBP_I_IN_CONTAINER -> lhc_upload_v2 -> ZCL_IN_CONT_UPL_V2).
 * Kết quả BE trả về: fileContent = thông báo, fileExtension = 'S' (thành công) / 'E' (lỗi, chưa ghi gì).
 * Dialog: ext/fragment/uploadFileDialogV2.fragment.xml (ID riêng hậu tố V2, không trùng dialog FPT).
 */
sap.ui.define([
	"sap/ui/core/mvc/ControllerExtension",
	"sap/m/MessageToast",
	"sap/m/MessageBox",
	"sap/ui/core/util/File",
	"zincontainer/thirdparty/exceljs"
], function (ControllerExtension, MessageToast, MessageBox, File, ExcelJS) {
	"use strict";

	// Số bộ cột đóng phối của bảng ZTB_IN_CONTAINER (FPT) = số lần tối đa
	var MAX_LAN = 10;

	// Tiêu đề + mô tả cột B..U, theo đúng file BA "Template_Dong_Phoi (Chot).xlsx".
	// BE kiểm tra dòng 1: cột D = "Outbound Delivery", cột J = "Lần đóng phối" (để chặn chọn nhầm file).
	// NINHNH - update ngày 19/12/2026 - BA: cột text P..U chỉ cần nhập ở dòng đầu tiên của mỗi Container
	// NINHNH - update ngày 19/12/2026 - BA kéo dài cột ZTB_IN_CONTAINER: mô tả P..U ghi độ dài tối đa (P 50, Q/R 100, S/T/U 1000)
	// (mô tả dòng 2 + file template chỉ điền P..U ở dòng đầu; BE ZCL_IN_CONT_UPL_V2 bước 5b lấy dòng đầu cho cả Container)
	var COLS = [
		{ col: "B", head: "Container", desc: "Cột thông tin link từ số OD", width: 16 },
		{ col: "C", head: "Số chì", desc: "Cột thông tin link từ số OD", width: 14 },
		{ col: "D", head: "Outbound Delivery", desc: "Cột thông tin link từ số OD", width: 14 },
		{ col: "E", head: "Outbound Delivery item", desc: "Cột thông tin link từ số OD", width: 12 },
		{ col: "F", head: "Mã thành phẩm", desc: "Cột thông tin link từ số OD", width: 14 },
		{ col: "G", head: "Tên thành phẩm", desc: "Cột thông tin link từ số OD", width: 22 },
		{ col: "H", head: "Số lượng", desc: "Cột thông tin link từ số OD", width: 12 },
		{ col: "I", head: "Plant", desc: "Cột thông tin link từ số OD", width: 8 },
		{ col: "J", head: "Lần đóng phối", desc: "Đóng phối: nhập lần đóng phối 1, 2, 3… (đánh số theo từng Container, tối đa " + MAX_LAN + ")\nKhông đóng phối: để trống\nĐịnh dạng: Number", width: 18 },
		{ col: "K", head: "SL đóng phối", desc: "Số lượng của dòng hàng trong lần đóng phối này\nKhông đóng phối: để trống (lấy đủ Số lượng)\nĐịnh dạng: Number", width: 18 },
		{ col: "L", head: "Số cái/Thùng", desc: "Nhập số cái/thùng của dòng hàng trong lần đóng này\nĐịnh dạng: Number (số nguyên)", width: 18 },
		{ col: "M", head: "Số Thùng", desc: "Nhập số thùng\nĐóng phối: các dòng cùng Container + cùng Lần đóng phối điền GIỐNG NHAU\nĐịnh dạng: Number", width: 20 },
		{ col: "N", head: "Số KG", desc: "Nhập số cân 1 thùng\nĐóng phối: điền giống nhau trong cùng lần\nĐịnh dạng: Number", width: 18 },
		{ col: "O", head: "Kích thước thùng", desc: "Kích thước thùng\nĐóng phối: điền giống nhau trong cùng lần\nĐịnh dạng: A*B*C\nVD: 123*456*789", width: 18 },
		{ col: "P", head: "Phân loại Cont", desc: "Nhập thông tin phân loại cont\nChỉ nhập ở DÒNG ĐẦU TIÊN của mỗi Container (các dòng sau để trống)\nĐịnh dạng: Text, tối đa 50 ký tự", width: 14 },
		{ col: "Q", head: "Ngày, giờ Cont vào nhà máy", desc: "Nhập thông tin ngày giờ\nChỉ nhập ở DÒNG ĐẦU TIÊN của mỗi Container (các dòng sau để trống)\nĐịnh dạng: Text, tối đa 100 ký tự", width: 16 },
		{ col: "R", head: "Ngày, giờ Cont đóng xong", desc: "Nhập thông tin ngày giờ\nChỉ nhập ở DÒNG ĐẦU TIÊN của mỗi Container (các dòng sau để trống)\nĐịnh dạng: Text, tối đa 100 ký tự", width: 16 },
		{ col: "S", head: "Packing list", desc: "Nhập thông tin Packing list\nChỉ nhập ở DÒNG ĐẦU TIÊN của mỗi Container (các dòng sau để trống)\nĐịnh dạng: Text, tối đa 1000 ký tự", width: 16 },
		{ col: "T", head: "Ghi chú hàng", desc: "Nhập ghi chú hàng\nChỉ nhập ở DÒNG ĐẦU TIÊN của mỗi Container (các dòng sau để trống)\nĐịnh dạng: Text, tối đa 1000 ký tự", width: 16 },
		{ col: "U", head: "Ghi chú Container", desc: "Nhập ghi chú container\nChỉ nhập ở DÒNG ĐẦU TIÊN của mỗi Container (các dòng sau để trống)\nĐịnh dạng: Text, tối đa 1000 ký tự", width: 16 }
	];

	// Biến lưu file đã chọn (riêng cho v2, không dùng chung biến của controller FPT)
	var sFileNameV2;
	var sFileTypeV2;
	var sFileContentV2;

	// Số -> number (bỏ trống nếu rỗng hoặc 0), dùng khi đổ dữ liệu có sẵn ra template
	function toNum(v) {
		if (v === null || v === undefined || v === "") {
			return null;
		}
		var n = Number(v);
		return (isNaN(n) || n === 0) ? null : n;
	}

	return ControllerExtension.extend("zincontainer.ext.controller.UploadV2", {

		// Nút "Upload File - v2" trên thanh công cụ của bảng (khai báo trong manifest.json)
		UploadV2: function () {
			var oView = this.getView();
			var that = this;
			if (!this._oUploadDialogV2) {
				this.base.getExtensionAPI().loadFragment({
					name: "zincontainer.ext.fragment.uploadFileDialogV2",
					type: "XML",
					controller: this
				}).then(function (oDialog) {
					that._oUploadDialogV2 = oDialog;
					oView.addDependent(oDialog);
					oDialog.open();
				});
			} else {
				this._oUploadDialogV2.open();
			}
		},

		onCancelPressV2: function () {
			this._closeDialogV2();
		},

		// Đóng dialog + xoá file đã chọn
		_closeDialogV2: function () {
			if (this._oUploadDialogV2) {
				this._oUploadDialogV2.close();
			}
			var oUploader = sap.ui.getCore().byId("idFileUploadV2");
			if (oUploader) {
				oUploader.clear();
			}
			sFileContentV2 = undefined;
		},

		// Đọc file đã chọn -> base64 (giống cách nút Upload File của FPT gửi file lên)
		onFileChangeV2: function (oEvent) {
			var oFile = oEvent.getParameter("files") && oEvent.getParameter("files")[0];
			if (!oFile) {
				return;
			}
			sFileTypeV2 = oFile.type;
			sFileNameV2 = oFile.name;
			var readFile = function (file) {
				return new Promise(function (resolve, reject) {
					var oReader = new FileReader();
					oReader.onload = function (e) {
						var sResult = e.target && e.target.result;
						var aMatch = sResult && sResult.match(/,(.*)$/);
						sFileContentV2 = aMatch && aMatch[1];
						resolve();
					};
					oReader.onerror = function () {
						reject("Không đọc được file");
					};
					oReader.readAsDataURL(file);
				});
			};
			this.base.getExtensionAPI().getEditFlow().securedExecution(
				function () { return readFile(oFile); },
				{ busy: { set: true }, dataloss: { popup: false } }
			);
		},

		// Gửi file lên action ExcelUploadV2
		onUploadPressV2: function () {
			if (!sFileContentV2) {
				MessageToast.show("Vui lòng chọn file Excel");
				return;
			}
			var that = this;
			var oModel = this.base.getExtensionAPI().getModel();
			var oOperation = oModel.bindContext("/ZC_IN_CONTAINER/com.sap.gateway.srvd.zui_in_container.v0001.ExcelUploadV2(...)");
			oOperation.setParameter("mimeType", sFileTypeV2 || "");
			oOperation.setParameter("fileName", sFileNameV2 || "");
			oOperation.setParameter("fileContent", sFileContentV2);
			oOperation.setParameter("fileExtension", (sFileNameV2 || "").split(".").pop());

			var oDialog = this._oUploadDialogV2;
			if (oDialog) {
				oDialog.setBusy(true);
			}
			oOperation.execute().then(function () {
				if (oDialog) {
					oDialog.setBusy(false);
				}
				var oRes = oOperation.getBoundContext().getObject() || {};
				if (oRes.fileExtension === "S") {
					// Thành công: đóng dialog, báo số dòng đã ghi, tải lại danh sách
					that._closeDialogV2();
					MessageBox.success(oRes.fileContent || "Upload thành công");
					oModel.refresh();
				} else {
					// Có lỗi: BE chưa ghi gì -> giữ dialog để người dùng sửa file rồi upload lại
					MessageBox.error(oRes.fileContent || "Upload không thành công", { title: "Lỗi upload file - v2" });
				}
			}, function (oError) {
				if (oDialog) {
					oDialog.setBusy(false);
				}
				MessageBox.error((oError && oError.message) || "Lỗi khi gọi upload", { title: "Lỗi upload file - v2" });
			});
		},

		// Tải template dọc, có sẵn dữ liệu của các dòng đang chọn trên danh sách
		// - Item đóng phối (Dongphoi = 'X'): mỗi lần đã có (SL đóng phối n > 0) ra 1 dòng, J = n
		// - Item đóng thường: 1 dòng, J/K để trống, L..O lấy Số cái / Số thùng / Số KG / KT thùng
		onTempDownloadV2: function () {
			var aCtx = this.base.getExtensionAPI().getSelectedContexts() || [];
			if (aCtx.length === 0) {
				MessageToast.show("Vui lòng chọn dữ liệu trên danh sách trước khi tải template");
				return;
			}

			var aRows = [];
			aCtx.forEach(function (oCtx) {
				var it = oCtx.getObject();
				var oBase = {
					B: it.Container || "", C: it.SoChi || "", D: it.OutboundDelivery || "",
					E: it.OutboundDeliveryItem || "", F: it.Matnr || "", G: it.Maktx || "",
					H: toNum(it.Quantity), I: it.Plant || "",
					P: it.KichThuocCout || "", Q: it.DateOpen || "", R: it.DateClose || "",
					S: it.PackingList || "", T: it.Note || "", U: it.Ghichu || ""
				};
				var bHasLan = false;
				if (it.Dongphoi === "X") {
					for (var n = 1; n <= MAX_LAN; n++) {
						var sl = toNum(it["Sldongphoi" + n]);
						if (sl) {
							bHasLan = true;
							aRows.push(Object.assign({}, oBase, {
								J: n, K: sl,
								L: toNum(it["Socaithung" + n]), M: toNum(it["Sothung" + n]),
								N: toNum(it["Sokg" + n]), O: it["Kichthuocthung" + n] || ""
							}));
						}
					}
				}
				if (!bHasLan) {
					aRows.push(Object.assign({}, oBase, {
						J: null, K: null,
						L: toNum(it.SoCai), M: toNum(it.SoThung), N: toNum(it.SoKg), O: it.KtThung || ""
					}));
				}
			});

			// Sắp xếp: Container, Số chì, Lần (đóng thường trước), OD, item
			aRows.sort(function (a, b) {
				return String(a.B).localeCompare(String(b.B)) || String(a.C).localeCompare(String(b.C)) ||
					((a.J || 0) - (b.J || 0)) || String(a.D).localeCompare(String(b.D)) ||
					String(a.E).localeCompare(String(b.E));
			});

			// NINHNH - update ngày 19/12/2026 - BA: P..U chỉ ở dòng đầu tiên của mỗi Container (Container + Số chì, trống thì theo OD)
			// -> các dòng sau để trống (BE lấy theo dòng đầu).
			var oSeenCont = {};
			aRows.forEach(function (r) {
				var sCont = (r.B || r.C) ? (r.B + "/" + r.C) : ("OD " + r.D);
				if (oSeenCont[sCont]) {
					["P", "Q", "R", "S", "T", "U"].forEach(function (c) { r[c] = ""; });
				}
				oSeenCont[sCont] = true;
			});

			var wb = new ExcelJS.Workbook();
			var ws = wb.addWorksheet("Template");
			var oBorder = { top: { style: "thin" }, bottom: { style: "thin" }, left: { style: "thin" }, right: { style: "thin" } };
			var fill = function (argb) { return { type: "pattern", pattern: "solid", fgColor: { argb: argb } }; };

			// Dòng 1: tiêu đề; dòng 2: mô tả (cột A ghi "Mô tả:" như file BA)
			ws.getCell("A2").value = "Mô tả:";
			ws.getColumn("A").width = 8;
			COLS.forEach(function (c) {
				var h = ws.getCell(c.col + "1");
				h.value = c.head;
				h.font = { bold: true };
				h.alignment = { horizontal: "center", vertical: "middle", wrapText: true };
				h.border = oBorder;
				// B..I: khoá (hồng); J, K: đóng phối (cam); L..O: thùng (xanh dương); P..U: thông tin chung (xanh lá)
				h.fill = fill("BCDEFGHI".indexOf(c.col) >= 0 ? "FFFFC0CB" :
					("JK".indexOf(c.col) >= 0 ? "FFFFC000" : ("LMNO".indexOf(c.col) >= 0 ? "FF9DC3E6" : "FFA9D08E")));
				var d = ws.getCell(c.col + "2");
				d.value = c.desc;
				d.font = { italic: true, size: 9 };
				d.alignment = { vertical: "top", wrapText: true };
				d.border = oBorder;
				ws.getColumn(c.col).width = c.width;
			});
			ws.getRow(1).height = 32;
			ws.getRow(2).height = 75;
			// OD, item, mã TP, plant để dạng Text -> Excel không làm mất số 0 đầu
			["D", "E", "F", "I"].forEach(function (c) { ws.getColumn(c).numFmt = "@"; });

			// Dữ liệu từ dòng 3
			aRows.forEach(function (r, i) {
				var iRow = 3 + i;
				COLS.forEach(function (c) {
					var v = r[c.col];
					var cell = ws.getCell(c.col + iRow);
					cell.value = (v === null || v === undefined) ? null : v;
					cell.border = oBorder;
				});
			});

			wb.xlsx.writeBuffer().then(function (buffer) {
				var sMime = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
				File.save(new Blob([buffer], { type: sMime }), "Template_Dong_Phoi_v2", "xlsx", sMime);
				MessageToast.show("Tải xuống template v2 thành công");
			}).catch(function (err) {
				MessageToast.show("Lỗi tạo file: " + err.message);
			});
		}
	});
});
