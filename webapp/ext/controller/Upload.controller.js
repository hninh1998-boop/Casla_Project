sap.ui.define(['sap/ui/core/mvc/ControllerExtension', 'sap/m/MessageToast', 'sap/ui/core/util/File', "zincontainer/thirdparty/exceljs"],
	function (ControllerExtension, MessageToast, File, ExcelJS) {
		'use strict';
		var fileName;
		var fileType;
		var fileContent;
		return ControllerExtension.extend('zincontainer.ext.controller.Upload', {

			// this section allows to extend lifecycle hooks or hooks provided by Fiori elements
			override: {
				/**
				 * Called when a controller is instantiated and its View controls (if available) are already created.
				 * Can be used to modify the View before it is displayed, to bind event handlers and do other one-time initialization.
				 * @memberOf zbctp.zbctpv4.ext.controller.UploadFile
				 */
				onInit: function () {
					// you can access the Fiori elements extensionAPI via this.base.getExtensionAPI
					var oModel = this.base.getExtensionAPI().getModel();
				}
			},
			Upload: function (oEvent) {
				var oView = this.getView();
				var that = this;

				// Nếu dialog đã load trước đó thì không load lại
				if (!this._oUploadDialog) {
					this.base.getExtensionAPI().loadFragment({
						name: "zincontainer.ext.fragment.uploadFileDialog",
						type: "XML",
						controller: this
					}).then(function (oDialogResult) {
						that._oUploadDialog = oDialogResult;
						oView.addDependent(that._oUploadDialog);
						that._oUploadDialog.open();
					});
				} else {
					this._oUploadDialog.open();
				}
			},

			onCancelPress: function () {
				if (this._oUploadDialog) {
					this._oUploadDialog.close();
				}
			}
			,
			onFileChange: function (oEvent) {
				// Read file
				var file = oEvent.getParameter("files")[0];
				if (file === undefined) {
					return;
				}
				fileType = file.type;  //mimetype or file type
				fileName = file.name;
				//Instantiate JavaScript FileReader API
				var fileReader = new FileReader();
				//Read file content using JavaScript FileReader API
				var readFile = function (file) {
					return new Promise(function (resolve, reject) {

						fileReader.onload = function (loadEvent) {
							var result = loadEvent.target && loadEvent.target.result;
							if (result) {
								var match = result.match(/,(.*)$/);
								if (match && match[1]) {
									fileContent = match[1];   // Lấy base64
								}
							}
							resolve();   // Báo là đọc xong
						};

						fileReader.onerror = function () {
							reject("Cannot read file");
						};

						fileReader.readAsDataURL(file);
					});
				};

				// Dùng securedExecution để xử lý bất đồng bộ
				this.base.getExtensionAPI().getEditFlow().securedExecution(
					function () {
						return readFile(file);   // Trả về Promise
					},
					{
						busy: { set: true },     // Hiện busy indicator
						dataloss: { popup: false }
					}
				);
			},
			onUploadPress: function (oEvent) {

				if (fileContent === undefined || fileContent === "") {
					MessageToast.show("uploadFileErrMsg");
					return;
				}

				var oModel = this.base.getExtensionAPI().getModel();

				var oOperation = oModel.bindContext("/ZC_IN_CONTAINER/" + "com.sap.gateway.srvd.zui_in_container.v0001." + "ExcelUpload(...)");

				var fnSuccess = function () {

					//lỗi
					const result = oOperation.getBoundContext().getObject();
					if (result.fileContent) {

						sap.m.MessageBox.error(
							result.fileContent,
							{
								title: "Message",
								actions: [sap.m.MessageBox.Action.OK],
								emphasizedAction: sap.m.MessageBox.Action.OK
							}
						);

						this._oUploadDialog.close();
						sap.ui.getCore().byId("idFileUpload").clear();
						fileContent = undefined;

						return;
					}

					//thành công
					this._oUploadDialog.close();
					MessageToast.show('Cập nhập dữ liệu thành công')
					//Clear the file name from file uploader
					sap.ui.getCore().byId("idFileUpload").clear();
					fileContent = undefined;
					oModel.refresh();
				}.bind(this);

				var fnError = function (oError) {
					this.base.editFlow.securedExecution(
						function () {
							Messaging.addMessages(
								new sap.ui.core.message.Message({
									message: oError.message,
									target: "",
									persistent: true,
									type: sap.ui.core.MessageType.Error,
									code: oError.error.code
								})
							);
							var aErrorDetail = oError.error.details;
							aErrorDetail.forEach((error) => {
								Messaging.addMessages(
									new sap.ui.core.message.Message({
										message: error.message,
										target: "",
										persistent: true,
										type: sap.ui.core.MessageType.Error,
										code: error.code
									})
								);
							})
						}
					);
					this._oUploadDialog.close();
					//Clear the file name from file uploader
					sap.ui.getCore().byId("idFileUpload").clear();
					fileContent = undefined;
				}.bind(this);

				oOperation.setParameter("mimeType", fileType);
				oOperation.setParameter("fileName", fileName);
				oOperation.setParameter("fileContent", fileContent);
				oOperation.setParameter("fileExtension", fileName.split(".")[1]);
				oOperation.execute().then(fnSuccess, fnError);
			},

			onTempDownload: function (oEvent) {
				// var oModel = this.base.getExtensionAPI().getModel();

				// var oModel = this.base.getExtensionAPI().getModel();

				// var oOperation = oModel.bindContext("/ZC_IN_CONTAINER/" + "com.sap.gateway.srvd.zui_in_container.v0001." + "DownloadTemplate(...)");

				// const api = this.base.getExtensionAPI();
				// const sel = api.getSelectedContexts();

				// if (!sel?.length) {
				// 	MessageToast.show("Vui lòng chọn ít nhất 1 dòng.");
				// 	return;
				// }

				// // Truyền dạng JSON
				// const selectedData = [];






				// for (let i = 0; i < sel.length; i++) {
				// 	const o = sel[i].getObject?.() || {};
				// 	selectedData.push({
				// 		OutboundDelivery: o.OutboundDelivery || "",
				// 		OutboundDeliveryItem: o.OutboundDeliveryItem || "",
				// 		Plant: o.Plant || "",
				// 		Matnr: o.Matnr || "",
				// 		KtThung: o.KtThung || "",
				// 		Container: o.Container || "",
				// 		SoChi: o.SoChi || "",
				// 	});
				// }

				// // Truyền JSON string
				// oOperation.setParameter("json_string", JSON.stringify(selectedData));

				// // Truyền mảng tham số
				// //oOp.setParameter("HdrID", hdrIds.join(","));

				// //Success function to display success messages from OData Operation
				// var fnSuccess = function () {

				// 	var oResults = oOperation.getBoundContext().getObject();
				// 	let base64 = oResults.fileContent;

				// 	console.log("RAW:", base64);

				// 	// Nếu là object kiểu { $value: "..." }
				// 	if (base64 && typeof base64 === "object" && base64.$value) {
				// 		base64 = base64.$value;
				// 	}

				// 	// Xóa xuống dòng, khoảng trắng
				// 	base64 = base64.replace(/(\r\n|\n|\r)/gm, "");

				// 	// Xóa dấu " nếu bị trả dưới dạng string double-quoted
				// 	base64 = base64.replace(/^"|"$/g, "");

				// 	var convertBase64 = function (urlSafeBase64) {
				// 		// Convert từ URL-safe thành Base64 chuẩn
				// 		var standardBase64 = urlSafeBase64
				// 			.replace(/_/g, "/")     // "_" → "/"
				// 			.replace(/-/g, "+");    // "-" → "+"

				// 		// Thêm padding nếu thiếu
				// 		while (standardBase64.length % 4 !== 0) {
				// 			standardBase64 += "=";
				// 		}

				// 		return standardBase64;
				// 	};

				// 	// Convert từ URL-safe về Base64 chuẩn
				// 	base64 = convertBase64(base64);


				// 	console.log("BASE64 AFTER CONVERT:", base64);

				// 	// Giải mã
				// 	const byteArr = Uint8Array.from(atob(base64), c => c.charCodeAt(0));
				// 	const blob = new Blob([byteArr], { type: oResults.mimeType });

				// 	File.save(blob, oResults.fileName, oResults.fileExtension, oResults.mimeType, 'utf-8');

				// 	MessageToast.show("Tải xuống template thành công");
				// };

				// //Error function to display error messages from OData Operation
				// var fnError = function () {
				// 	this.base.editFlow.securedExecution(
				// 		function () {
				// 			Messaging.addMessages(
				// 				new sap.ui.core.message.Message({
				// 					message: oError.message,
				// 					target: "",
				// 					persistent: true,
				// 					type: sap.ui.core.MessageType.Error,
				// 					code: oError.error.code
				// 				})
				// 			);
				// 			var aErrorDetail = oError.error.details;
				// 			aErrorDetail.forEach((error) => {
				// 				Messaging.addMessages(
				// 					new sap.ui.core.message.Message({
				// 						message: error.message,
				// 						target: "",
				// 						persistent: true,
				// 						type: sap.ui.core.MessageType.Error,
				// 						code: error.code
				// 					})
				// 				);
				// 			})
				// 		}
				// 	);
				// }.bind(this);

				// // Execute OData V4 operation i.e a static function 'downloadFile' to download the excel template
				// oOperation.execute().then(fnSuccess, fnError)
				// this._oUploadDialog.close();



				var api = this.base.getExtensionAPI();
				var aSelectedContexts = api.getSelectedContexts();

				if (!aSelectedContexts || aSelectedContexts.length === 0) {
					MessageToast.show("Vui lòng chọn dữ liệu");
					return;
				}

				var aData = aSelectedContexts.map(function (oCtx) {
					return oCtx.getObject();
				});

				var GROUPS = 10; // số nhóm Đóng phối 1..10

				var workbook = new ExcelJS.Workbook();
				var ws = workbook.addWorksheet("Template");

				// ===== Header cố định A..Q =====
				var aBaseHeaders = [
					"Container", "Số chì", "Outbound Delivery", "Outbound Delivery item",
					"Mã thành phẩm", "Tên thành phẩm", "Số lượng", "Plant", "Ghi chú Container", "Số cái/Thùng",
					"Số Thùng", "Kích thước thùng", "Số KG", "Phân loại Cont",
					"Ngày, giờ Cont vào nhà máy", "Ngày, giờ Cont đóng xong",
					"Packing list", "Ghi chú hàng", "Đóng phối"
				];
				var aHeaders = aBaseHeaders.slice();

				// ===== Header các nhóm Đóng phối 1..10 (4 cột/nhóm) =====
				for (var g = 1; g <= GROUPS; g++) {
					aHeaders.push(
						"SL đóng phối " + g,
						"Số cái/thùng " + g,
						"Số thùng " + g,
						"Kích thước thùng " + g,
						"Số KG " + g
					);
				}

				// Ghi header vào dòng 1
				ws.getRow(1).values = aHeaders;

				// ===== Style header =====
				var fnFill = function (argb) {
					return { type: "pattern", pattern: "solid", fgColor: { argb: argb } };
				};
				var oBorder = {
					top: { style: "thin" }, bottom: { style: "thin" },
					left: { style: "thin" }, right: { style: "thin" }
				};

				var totalCols = aHeaders.length;          // 17 + 40 = 57
				var dpStartCol = aBaseHeaders.length + 1; // cột R = 18

				for (var c = 1; c <= totalCols; c++) {
					var cell = ws.getRow(1).getCell(c);
					cell.font = { bold: true };
					cell.alignment = { horizontal: "center", vertical: "middle", wrapText: true };
					cell.border = oBorder;

					var argb;
					if (c >= 1 && c <= 8) {
						argb = "FFFFC0CB";                          // A..F - hồng
					} else if (c === 19) {
						argb = "FFFFC000";                          // Q "Đóng phối" - cam
					} else if (c >= dpStartCol && (c - dpStartCol) % 5 === 0) {
						argb = "FF00B050";                          // cột đầu mỗi nhóm (R,W,AB,...) - xanh lá cây
					} else if (c >= dpStartCol) {
						argb = "FF9DC3E6";                          // 3 cột còn lại của nhóm - xanh dương
					} else {
						argb = "FFA9D08E";                          // G..P - xanh lá nhạt (như cũ)
					}
					cell.fill = fnFill(argb);
				}
				ws.getRow(1).height = 40;

				// ===== Đổ data các dòng đã chọn (chỉ cột có sẵn từ màn hình) =====
				var row = 2;
				aData.forEach(function (item) {
					ws.getCell("A" + row).value = item.Container || "";              // A
					ws.getCell("B" + row).value = item.SoChi || "";                 // B
					ws.getCell("C" + row).value = item.OutboundDelivery || "";      // C
					ws.getCell("D" + row).value = item.OutboundDeliveryItem || "";  // D
					ws.getCell("E" + row).value = item.Matnr || "";
					ws.getCell("F" + row).value = item.Maktx || "";                  // F
					ws.getCell("G" + row).value = item.Quantity || "";
					ws.getCell("H" + row).value = item.Plant || "";
					ws.getCell("I" + row).value = item.Ghichu || "";
					ws.getCell("J" + row).value = item.SoCai || "";
					ws.getCell("K" + row).value = item.SoThung || "";
					ws.getCell("L" + row).value = item.KtThung || "";
					ws.getCell("M" + row).value = item.SoKg || "";              // F Số lượng
					ws.getCell("N" + row).value = item.KichThuocCout || "";
					ws.getCell("O" + row).value = item.DateOpen || "";
					ws.getCell("P" + row).value = item.DateClose || "";
					ws.getCell("Q" + row).value = item.PackingList || "";
					ws.getCell("R" + row).value = item.Note || "";

					ws.getCell("S" + row).value = item.Dongphoi || "";
					ws.getCell("T" + row).value = item.Sldongphoi1 || "";
					ws.getCell("U" + row).value = item.Socaithung1 || "";
					ws.getCell("V" + row).value = item.Sothung1 || "";
					ws.getCell("W" + row).value = item.Kichthuocthung1 || "";
					ws.getCell("X" + row).value = item.Sokg1 || "";
					ws.getCell("Y" + row).value = item.Sldongphoi2 || "";
					ws.getCell("Z" + row).value = item.Socaithung2 || "";
					ws.getCell("AA" + row).value = item.Sothung2 || "";
					ws.getCell("AB" + row).value = item.Kichthuocthung2 || "";
					ws.getCell("AC" + row).value = item.Sokg2 || "";
					ws.getCell("AD" + row).value = item.Sldongphoi3 || "";
					ws.getCell("AE" + row).value = item.Socaithung3 || "";
					ws.getCell("AF" + row).value = item.Sothung3 || "";
					ws.getCell("AG" + row).value = item.Kichthuocthung3 || "";
					ws.getCell("AH" + row).value = item.Sokg3 || "";
					ws.getCell("AI" + row).value = item.Sldongphoi4 || "";
					ws.getCell("AJ" + row).value = item.Socaithung4 || "";
					ws.getCell("AK" + row).value = item.Sothung4 || "";
					ws.getCell("AL" + row).value = item.Kichthuocthung4 || "";
					ws.getCell("AM" + row).value = item.Sokg4 || "";
					ws.getCell("AN" + row).value = item.Sldongphoi5 || "";
					ws.getCell("AO" + row).value = item.Socaithung5 || "";
					ws.getCell("AP" + row).value = item.Sothung5 || "";
					ws.getCell("AQ" + row).value = item.Kichthuocthung5 || "";
					ws.getCell("AR" + row).value = item.Sokg5 || "";
					ws.getCell("AS" + row).value = item.Sldongphoi6 || "";
					ws.getCell("AT" + row).value = item.Socaithung6 || "";
					ws.getCell("AU" + row).value = item.Sothung6 || "";
					ws.getCell("AV" + row).value = item.Kichthuocthung6 || "";
					ws.getCell("AW" + row).value = item.Sokg6 || "";
					ws.getCell("AX" + row).value = item.Sldongphoi7 || "";
					ws.getCell("AY" + row).value = item.Socaithung7 || "";
					ws.getCell("AZ" + row).value = item.Sothung7 || "";
					ws.getCell("BA" + row).value = item.Kichthuocthung7 || "";
					ws.getCell("BB" + row).value = item.Sokg7 || "";
					ws.getCell("BC" + row).value = item.Sldongphoi8 || "";
					ws.getCell("BD" + row).value = item.Socaithung8 || "";
					ws.getCell("BE" + row).value = item.Sothung8 || "";
					ws.getCell("BF" + row).value = item.Kichthuocthung8 || "";
					ws.getCell("BG" + row).value = item.Sokg8 || "";
					ws.getCell("BH" + row).value = item.Sldongphoi9 || "";
					ws.getCell("BI" + row).value = item.Socaithung9 || "";
					ws.getCell("BJ" + row).value = item.Sothung9 || "";
					ws.getCell("BK" + row).value = item.Kichthuocthung9 || "";
					ws.getCell("BL" + row).value = item.Sokg9 || "";
					ws.getCell("BM" + row).value = item.Sldongphoi10 || "";
					ws.getCell("BN" + row).value = item.Socaithung10 || "";
					ws.getCell("BO" + row).value = item.Sothung10 || "";
					ws.getCell("BP" + row).value = item.Kichthuocthung10 || "";
					ws.getCell("BQ" + row).value = item.Sokg10 || "";

					row++;
				});

				// ===== Độ rộng cột =====
				ws.getColumn(1).width = 14;  // Container
				ws.getColumn(2).width = 10;  // Số chì
				ws.getColumn(3).width = 18;  // Outbound Delivery
				ws.getColumn(4).width = 18;  // Item
				ws.getColumn(5).width = 16;  // Mã thành phẩm
				ws.getColumn(6).width = 20;  // Số lượng
				for (var w = 7; w <= 17; w++) { ws.getColumn(w).width = 16; }       // G..Q
				for (var w2 = dpStartCol; w2 <= totalCols; w2++) { ws.getColumn(w2).width = 14; } // nhóm

				// ---- Bỏ trống ô = 0; Số KG giữ number + 3 số thập phân (10 nhóm) ----
				for (var k = 0; k < GROUPS; k++) {
					var base = dpStartCol + k * 5;
					// offset trong mỗi nhóm: 0=SL đóng phối, 1=Số cái/thùng, 2=Số thùng, 4=Số KG
					[base + 0, base + 1, base + 2, base + 4].forEach(function (colIndex) {
						var isKg = ((colIndex - dpStartCol) % 5) === 4;
						var col = ws.getColumn(colIndex);
						col.numFmt = isKg ? "0.000" : "0";   // Số KG -> 0.000 ; còn lại -> số nguyên
						for (var r = 2; r < row; r++) {
							var cell = ws.getCell(r, colIndex);
							var num = Number(cell.value);
							if (cell.value === "" || cell.value === null || cell.value === undefined || isNaN(num) || num === 0) {
								cell.value = null;          // = 0 hoặc không có dữ liệu -> bỏ trống
							} else {
								cell.value = num;           // có giá trị -> number; Số KG hiển thị x.000
							}
						}
					});
					[10, 11, 13].forEach(function (colIndex) {
						ws.getColumn(colIndex).numFmt = "0";
						for (var r = 2; r < row; r++) {
							var cell = ws.getCell(r, colIndex);
							var num = Number(cell.value);
							if (cell.value === "" || cell.value === null || cell.value === undefined || isNaN(num) || num === 0) {
								cell.value = null;   // rỗng / 0 -> bỏ trống
							} else {
								cell.value = num;    // có giá trị -> number, hiển thị x.000
							}
						}
					});
				}

				// ===== Xuất file =====
				workbook.xlsx.writeBuffer().then(function (buffer) {
					var blob = new Blob([buffer], {
						type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
					});
					var sFileName = "Template_Dong_Phoi.xlsx";

					if (File && File.save) {
						// dùng sap/ui/core/util/File như mẫu cũ của bạn
						File.save(blob, "Template_Dong_Phoi", "xlsx",
							"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", "utf-8");
					} else {
						var link = document.createElement("a");
						link.href = window.URL.createObjectURL(blob);
						link.download = sFileName;
						link.click();
						window.URL.revokeObjectURL(link.href);
					}
					MessageToast.show("Tải xuống template thành công");
				}).catch(function (err) {
					MessageToast.show("Lỗi tạo file: " + err.message);
				});

				if (this._oUploadDialog) {
					this._oUploadDialog.close();
				}
			}


		});
	});



