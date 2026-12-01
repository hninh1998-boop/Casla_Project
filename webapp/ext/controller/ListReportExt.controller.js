sap.ui.define([
	"sap/ui/core/mvc/ControllerExtension",
	"sap/m/MessageToast",
	"sap/m/MessageBox",
	"sap/ui/core/Messaging",
	"sap/ui/core/message/Message",
	"sap/ui/core/message/MessageType",
	"sap/ui/core/Fragment"
], function (
	ControllerExtension,
	MessageToast,
	MessageBox,
	Messaging,
	Message,
	MessageType,
	Fragment
) {
	"use strict";

	return ControllerExtension.extend("zthungov4.ext.controller.ListReportExt", {

		_NS: "com.sap.gateway.srvd.zui_thung_mau.v0001.",

		override: {
			onInit: function () {
				// giữ nguyên hook mặc định
			},
			editFlow: {
				onAfterActionExecution: function (oEvent) {
					if (!oEvent) { return; }

					// Kiểm tra OD trước vì "downloadTemplateOD" cũng chứa chuỗi "downloadTemplate"
					if (oEvent.indexOf("downloadTemplateOD") !== -1) {
						this.downloadTemplateOD();
					} else if (oEvent.indexOf("downloadTemplate") !== -1) {
						this.downloadTemplate();
					} else if (["chuyenViTri", "doThung", "daXuat", "updateDelivery"].some((sAction) => oEvent.indexOf(sAction) !== -1)) {
						// Các action này chạy theo cả số thùng/pallet nên phải load lại list để thấy các dòng khác cùng thùng
						this._refreshListReport();
					}
				}
			}
		},

		// ===== Shortcuts ==========================================================
		_api() { return this.base.getExtensionAPI(); },
		_model() { return this._api().getModel(); },

		// ===== Shared helper: load ExcelJS 1 lần =================================
		async _ensureExcelJS() {
			if (!window.ExcelJS) {
				await new Promise((resolve, reject) => {
					const script = document.createElement("script");
					script.src = sap.ui.require.toUrl("zthungov4/libs/exceljs.min.js");
					script.onload = resolve;
					script.onerror = reject;
					document.head.appendChild(script);
				});
			}
		},

		_styleHeaderRow(row) {
			row.eachCell((cell) => {
				cell.fill = { type: "pattern", pattern: "solid", fgColor: { argb: "FF4472C4" } };
				cell.font = { name: "Calibri", size: 11, bold: true, color: { argb: "FFFFFFFF" } };
				cell.alignment = { vertical: "middle", horizontal: "center", wrapText: true };
				cell.border = {
					top: { style: "thin", color: { argb: "FF000000" } },
					left: { style: "thin", color: { argb: "FF000000" } },
					bottom: { style: "thin", color: { argb: "FF000000" } },
					right: { style: "thin", color: { argb: "FF000000" } }
				};
			});
			row.height = 24;
		},

		_styleHintRow(row) {
			row.eachCell((cell) => {
				cell.fill = { type: "pattern", pattern: "solid", fgColor: { argb: "FFFFF2CC" } };
				cell.font = { name: "Calibri", size: 10, italic: true, color: { argb: "FF7F6000" } };
				cell.alignment = { vertical: "middle", horizontal: "left", wrapText: true };
				cell.border = {
					top: { style: "thin", color: { argb: "FFBFBFBF" } },
					left: { style: "thin", color: { argb: "FFBFBFBF" } },
					bottom: { style: "thin", color: { argb: "FFBFBFBF" } },
					right: { style: "thin", color: { argb: "FFBFBFBF" } }
				};
			});
			row.height = 90;
		},

		async _downloadExcel(columns, hintRowData, fileName) {
			await this._ensureExcelJS();

			const workbook = new ExcelJS.Workbook();
			const sheet = workbook.addWorksheet("Sheet1");

			sheet.columns = columns;
			sheet.addRow(hintRowData);

			this._styleHeaderRow(sheet.getRow(1));

			this._styleHintRow(sheet.getRow(2));

			sheet.views = [{ state: "frozen", ySplit: 2 }];
			sheet.autoFilter = {
				from: { row: 1, column: 1 },
				to: { row: 1, column: sheet.columns.length }
			};

			try {
				const buffer = await workbook.xlsx.writeBuffer();
				const blob = new Blob([buffer], {
					type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
				});
				const url = URL.createObjectURL(blob);
				const a = document.createElement("a");
				a.href = url;
				a.download = fileName;
				document.body.appendChild(a);
				a.click();
				document.body.removeChild(a);
				URL.revokeObjectURL(url);

				MessageToast.show("Template downloaded successfully.");
			} catch (e) {
				MessageToast.show("Download failed: " + e);
			}
		},

		// ===== Template upload thùng mẫu ==========================================
		// Thứ tự cột phải khớp ty_file_upload ở backend (dòng 1 header, dòng 2 hướng dẫn, dữ liệu từ dòng 3)
		// FS v0.02: bỏ cột Batch, thêm Type D, Số KHSX -> Số SO/SO item, Vị trí -> Kho
		downloadTemplate: function () {
			const columns = [
				{ header: "Type", key: "Type", width: 16 },
				{ header: "Số SO/SO item", key: "SoKhsx", width: 20 },
				{ header: "Số thùng/Pallet", key: "SoThung", width: 24 },
				{ header: "Material (Mã hàng)", key: "Material", width: 22 },
				{ header: "Số lượng (Viên)", key: "Quantity", width: 18 },
				{ header: "Kho (Storage Location)", key: "StorageLocation", width: 24 },
				{ header: "Khách hàng", key: "Customer", width: 14 },
				{ header: "Ngày nhập kho", key: "NgayNhapKho", width: 18 },
				{ header: "Tem", key: "Tem", width: 18 },
				{ header: "Net weight", key: "KhoiLuong", width: 22 },
				{ header: "Gross weight", key: "GrossWeight", width: 22 }
			];

			const hintRow = {
				Type: "I = Thêm mới\nM = Chỉnh sửa (thay cả thùng)\nD = Xóa dòng",
				SoKhsx: "Số SO/SO item\nVD: 10001234/10\nĐể trống: hệ thống cảnh báo\nMã hàng phải khớp SO item",
				SoThung: "PALYYXXXX (tối đa 9 ký tự)\n3 ký tự đầu: loại thùng\nYY: năm đóng thùng\nXXXX: số thứ tự\nVD: PAL260001",
				Material: "Mã hàng",
				Quantity: "Số lượng (viên)\nVD: 100",
				StorageLocation: "Kho (Storage Location)\nVD: 3002",
				Customer: "Khách hàng\n2 ký tự, VD: CA",
				NgayNhapKho: "DD/MM/YYYY\nVD: 08/10/2026",
				Tem: "CÓ TEM / KHÔNG TEM",
				KhoiLuong: "Khối lượng thùng mẫu (không bao gồm thùng)\nVD: 10, 100",
				GrossWeight: "Khối lượng thùng mẫu (kg)\nVD: 15, 150"
			};

			return this._downloadExcel(columns, hintRow, "Template_Upload thung mau.xlsx");
		},

		// ===== Upload =============================================================
		// ===== Template cập nhật lệnh xuất hàng (OD) ===========================
		// Thứ tự cột phải khớp ty_file_upload của ZBP_I_M_OD (dòng 1 header, dòng 2 hướng dẫn, dữ liệu từ dòng 3)
		downloadTemplateOD: function () {
			const columns = [
				{ header: "Số thùng/Pallet", key: "SoThung", width: 24 },
				{ header: "Delivery", key: "Delivery", width: 26 }
			];

			const hintRow = {
				SoThung: "PALYYXXXX (tối đa 9 ký tự)\n3 ký tự đầu: loại thùng\nYY: năm đóng thùng\nXXXX: số thứ tự\nVD: PAL260001",
				Delivery: "Điền số lệnh xuất hàng\n1 thùng 1 lệnh xuất hàng\nĐể trống: xóa lệnh xuất hàng của thùng"
			};

			return this._downloadExcel(columns, hintRow, "Template_Upload delivery.xlsx");
		},

		uploadExcelDialogOD: async function () {
			this._sActiveEntitySet = "ManageFileOD";
			this._sActiveAction = "uploadExcelOD";
			await this._openUploadDialog();
		},

		uploadExcelDialog: async function () {
			this._sActiveEntitySet = "ManageFile";
			this._sActiveAction = "uploadExcel";
			await this._openUploadDialog();
		},

		// ===== Shared upload dialog logic =========================================
		async _openUploadDialog() {
			if (!this._dlg) {
				this._dlg = await this._api().loadFragment({
					id: "idFileUploadDialog",
					name: "zthungov4.ext.fragment.filedialog",
					controller: this
				});
			}
			this._dlg.open();
		},

		onFileChange: async function (oEvent) {
			const f = (oEvent.getParameter("files") || [])[0];
			if (!f) return;

			this._file = {
				type: f.type || "",
				name: f.name || "",
				ext: (f.name || "").split(".").pop() || ""
			};

			await this._secured(() =>
				this._readAsDataUrl(f).then((url) => {
					const m = String(url).match(/,(.*)$/);
					this._file.content = m && m[1] ? m[1] : "";
				})
			);
		},

		onUploadPress: async function () {
			if (!this._file?.content) {
				MessageToast.show("Vui lòng chọn tệp.");
				return;
			}

			await this._secured(async () => {
				// Xóa thông báo cũ để chỉ hiện kết quả kiểm tra của file vừa upload
				this._removeUploadMessages();

				await this._invokeCollectionAction(this._sActiveEntitySet, this._sActiveAction, {
					mimeType: this._file.type,
					fileName: this._file.name,
					fileContent: this._file.content,
					fileExtension: this._file.ext
				});

				await this._refreshListReport();
				this._resetDialog();

				// Backend kiểm tra file ngay lúc upload và trả về cảnh báo / lỗi từng dòng
				const aMsg = this._getUploadMessages();
				if (aMsg.length) {
					this._showUploadMessages(aMsg);
				} else {
					MessageToast.show("Tải lên thành công.");
				}
			});
		},

		// ===== Thông báo kiểm tra file lúc upload ===============================
		_messageModelData: function () {
			const oModel = Messaging?.getMessageModel ? Messaging.getMessageModel()
				: sap.ui.getCore().getMessageManager?.()?.getMessageModel?.();
			return oModel?.getData?.() || [];
		},

		// Thông báo không gắn với field nào (unbound) và không phải lỗi kỹ thuật
		_getUploadMessages: function () {
			return this._messageModelData().filter((m) => {
				const sType = m.getType?.();
				return !m.getTechnical?.()
					&& !(m.getTargets?.() || []).some((t) => t)
					&& (sType === MessageType.Warning || sType === MessageType.Error);
			});
		},

		_removeUploadMessages: function () {
			const aOld = this._getUploadMessages();
			if (aOld.length && Messaging?.removeMessages) {
				Messaging.removeMessages(aOld);
			}
		},

		_showUploadMessages: function (aMsg) {
			// Dòng tổng hợp ("File ...: x dòng lỗi, y dòng cảnh báo") lên đầu
			const aText = aMsg.map((m) => m.getMessage())
				.sort((a, b) => (b.startsWith("File ") ? 1 : 0) - (a.startsWith("File ") ? 1 : 0));
			const bError = aMsg.some((m) => m.getType() === MessageType.Error);
			const fnShow = bError ? MessageBox.error : MessageBox.warning;

			// Hiện thẳng tối đa 10 dòng chi tiết, phần còn lại nằm trong "View Details"
			const aRows = aText.slice(1).map((s) => "• " + s);
			const mOptions = {
				title: "Kết quả kiểm tra file upload",
				contentWidth: "40rem"
			};
			if (aRows.length > 10) {
				mOptions.details = aRows.slice(10).join("\n");
			}
			fnShow([aText[0], ""].concat(aRows.slice(0, 10)).join("\n"), mOptions);

			if (Messaging?.removeMessages) {
				Messaging.removeMessages(aMsg);
			}
		},

		onCancelUpload: function () {
			this._resetDialog();
		},

		// ===== OData V4 — Bound to Collection Action ==============================
		_invokeCollectionAction: async function (sEntitySet, sActionName, params) {
			const path = `/${sEntitySet}/${this._NS}${sActionName}(...)`;
			const op = this._model().bindContext(path);

			if (params) {
				Object.entries(params).forEach(([k, v]) => {
					if (v !== undefined && v !== null && v !== "") {
						op.setParameter(k, v);
					}
				});
			}

			try {
				await op.invoke();
			} catch (e) {
				this._pushODataErrors(e);
				this._openFEMessages();
				throw e;
			}

			const ctx = op.getBoundContext?.();
			return ctx?.getObject?.() || {};
		},

		_secured: function (fn) {
			return this._api().getEditFlow().securedExecution(fn, { busy: { set: true } });
		},

		_refreshListReport: async function () {
			const api = this._api();
			if (typeof api.refresh === "function") {
				await api.refresh();
				return;
			}
			if (this._model()?.refresh) {
				await this._model().refresh();
			}
		},

		_resetDialog: function () {
			try {
				const fu = Fragment.byId("idFileUploadDialog", "idFileUpload");
				fu?.clear?.();
			} catch (e) { /* no-op */ }
			this._file = null;
			if (this._dlg) {
				this._dlg.close?.();
				this._dlg.destroy?.();
				this._dlg = null;
			}
		},

		_openFEMessages: function () {
			const h = this._api().getEditFlow?.().getMessageHandler?.();
			h?.showMessages?.();
		},

		_pushODataErrors: function (err) {
			const root = err?.error || err?.cause?.error || {};
			const bag = [];
			const rootMsg = root?.message || err?.message;

			if (typeof rootMsg === "string" && rootMsg.trim()) {
				bag.push(new Message({
					message: rootMsg,
					type: MessageType.Error,
					persistent: true,
					code: root?.code
				}));
			}

			if (Array.isArray(root?.details)) {
				root.details.forEach((d) => {
					if (d?.message) {
						bag.push(new Message({
							message: d.message,
							type: MessageType.Error,
							persistent: true,
							code: d.code,
							target: d.target || ""
						}));
					}
				});
			}

			if (bag.length) {
				if (Messaging?.addMessages) {
					Messaging.addMessages(bag);
				} else {
					sap.ui.getCore().getMessageManager?.()?.addMessages?.(bag);
				}
			}
		},

		_readAsDataUrl: function (file) {
			return new Promise((resolve, reject) => {
				try {
					const r = new FileReader();
					r.onload = (e) => resolve(e?.target?.result || "");
					r.onerror = reject;
					r.readAsDataURL(file);
				} catch (e) { reject(e); }
			});
		}

	});
});