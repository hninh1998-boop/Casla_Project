sap.ui.define([
    "sap/m/MessageToast",
    "sap/m/MessageBox",
    "sap/m/BusyDialog",
    "sap/ui/model/Filter",
    "sap/ui/model/FilterOperator",
    "sap/m/Label",
    "sap/m/Link",
    "sap/m/Text",
    "sap/ui/model/type/Currency",
    "sap/ui/table/RowSettings",
    "sap/m/HBox",
    "sap/m/ActionSheet",
    "sap/m/Button",
    "sap/ui/core/format/NumberFormat"
], function (MessageToast, MessageBox, BusyDialog, Filter, FilterOperator, Label, Link, Text, CurrencyType,
    RowSettings, HBox, ActionSheet, Button, NumberFormat) {
    'use strict';

    // 2 tab của List Report (manifest quickVariantSelectionX)
    var SUM_ENTITY_SET = "SoFlowSum";       // Tổng hợp: 1 dòng = SO item / OB item gốc
    var BATCH_ENTITY_SET = "SoFlowBatch";   // Chi tiết batch: 1 dòng = batch thực xuất
    var BATCH_TAB_KEY = "tabBatch";

    // Static action sinh file excel 2 sheet ở backend (bdef ZCE_SOFLOW_DA_SUM → ExportExcel → zcl_ce_soflow_da_xlsx)
    var EXPORT_ACTION = "ExportExcel";

    // Tên file mặc định khi backend không trả tên
    var DEFAULT_FILE_NAME = "BaoCaoQuanLyDonHangBanDa";

    // Nhóm cột theo mockup (Key | Sale Order | OB | Mat. Doc | Proforma | Billing & JE), cả 2 tab.
    // Hàng tiêu đề nhóm + màu: decorateTable, màu trong css/style.css (soflowBand-<key>, soflowCol-<key>).
    // Test 21/12: Planned GI Date thuộc nhóm Outbound Delivery.
    var SUM_GROUPS = [
        { key: "key", label: "Key", columns: ["RowKey"] },
        { key: "so", label: "Sale Order", columns: ["SalesOrganization", "DistributionChannel", "Division",
            "SoldToPartyDisp", "ShipToPartyDisp", "NotifyParty1", "NotifyParty2", "Consignee", "SalesPerson",
            "Payer", "PayerName", "PayerAddress",
            "DocumentDate", "CustomerReference", "SalesOrder", "SalesOrderItem", "SOMaterial", "SOMaterialName",
            "SOMaterialLongText", "OrderQuantity", "SOUnitPrice", "SONetValue", "SOCurrency", "SalesUnit",
            "OverallStatusDisp", "RejectionReasonDisp"] },
        // Sales Unit của SO nằm sau Currency (FS); nhóm OD có thêm Sales Unit của dòng giao hàng (mockup 2)
        { key: "ob", label: "Outbound Delivery", columns: ["PlannedGIDate", "OutboundDelivery", "OutboundDeliveryItem",
            "OBMaterial", "OBMaterialName", "OBMaterialLongText", "NumberOfBatches", "DeliveryQuantity", "OBSalesUnit"] },
        { key: "md", label: "Material Document", columns: ["GoodsIssueDate", "MaterialDocument",
            "MaterialDocumentItem", "Plant", "StorageLocation", "SignedQuantity"] },
        { key: "proforma", label: "Pro Forma Invoice for Delivery", columns: ["ProformaDate", "ProformaInvoice",
            "ProformaMaterial", "ProformaQuantity", "ProformaUnitPrice", "ProformaNetValue", "ProformaCurrency",
            "ProformaExchRate"] },
        { key: "billing", label: "Billing Document and Journal Entry", columns: ["BillingDate", "BillingDocument",
            "InvoicedQuantity", "BillingUnitPrice", "BillingNetValue", "BillingCurrency", "BillingExchRate",
            "JournalEntry", "AmountInCoCode", "Reference", "CommercialInvoice", "SoToKhaiXK", "SoHopDongUyThacXK"] }
    ];
    var BATCH_GROUPS = [
        { key: "key", label: "Key", columns: ["RowKey", "SalesOrder", "SalesOrderItem", "OutboundDelivery",
            "OutboundDeliveryItem", "OBItemBatch", "BatchSplit"] },
        { key: "ob", label: "Outbound Delivery", columns: ["Material", "MaterialName", "Batch", "DeliveryQuantity",
            "SalesUnit"] },
        { key: "md", label: "Material Document", columns: ["GoodsIssueDate", "MaterialDocument",
            "MaterialDocumentItem", "Plant", "StorageLocation", "SignedQuantity"] }
    ];

    // Test 21/12 (2): cột tiền tab Tổng hợp chỉ hiện số, không kèm mã tiền phía sau (đã có cột Currency riêng).
    // Cột số tiền → cột loại tiền dùng để lấy đúng số lẻ (VND 0 số lẻ, USD 2 số lẻ).
    var AMOUNT_COLUMNS = {
        SOUnitPrice: "SOCurrency",
        SONetValue: "SOCurrency",
        ProformaUnitPrice: "ProformaCurrency",
        ProformaNetValue: "ProformaCurrency",
        BillingUnitPrice: "BillingCurrency",
        BillingNetValue: "BillingCurrency",
        AmountInCoCode: "CompanyCodeCurrency"
    };

    // Cảnh báo đỏ (giống app Quản lý đơn hàng bán - Túi): backend trả Criticality = 1 cho dòng đã có
    // Outbound Delivery nhưng chưa đủ Material Document / Billing / Journal Entry → tô đỏ đầu dòng.
    var CRITICALITY_FIELD = "Criticality";

    // BA 21/12: Key chỉ là link sang tab Chi tiết batch khi dòng đó có batch (Number of batches > 0)
    var BATCH_COUNT_FIELD = "NumberOfBatches";

    // BA 21/12: bấm số chứng từ → mở app chuẩn ở chế độ xem (tab mới), cả 2 tab.
    // Intent đã thử trên client 100: SalesOrder-display = VA03, OutboundDelivery-displayInWebGUI = VL03N,
    // Material-postGoodsMovementInWebGUI = MIGO (mở A04 Display qua 2 bước, xem openMigoDisplay),
    // BillingDocument-displayBillingDocument = VF03 (dùng cho cả Pro forma F8 và Billing F2),
    // AccountingDocument-displayV2 = Display Journal Entries.
    var MD_DATE_FIELD = "GoodsIssueDate";   // năm chứng từ vật tư = năm của ngày hạch toán xuất kho
    var DOC_LINKS = {
        SalesOrder: { semanticObject: "SalesOrder", action: "display", param: "SalesOrder" },
        OutboundDelivery: { semanticObject: "OutboundDelivery", action: "displayInWebGUI", param: "OutboundDelivery" },
        // BA 22/12: Material Document → MIGO ở A04 Display (không dùng Material Documents Overview nữa)
        MaterialDocument: { semanticObject: "Material", action: "postGoodsMovementInWebGUI", param: "MaterialDocument", withYear: true, migoDisplay: true },
        ProformaInvoice: { semanticObject: "BillingDocument", action: "displayBillingDocument", param: "BillingDocument" },
        BillingDocument: { semanticObject: "BillingDocument", action: "displayBillingDocument", param: "BillingDocument" },
        // Display Journal Entries cần thêm Company Code + Fiscal Year (2 field ẩn JECompanyCode / JEFiscalYear)
        JournalEntry: { semanticObject: "AccountingDocument", action: "displayV2", param: "AccountingDocument", withJeKey: true }
    };
    var JE_KEY_FIELDS = ["JECompanyCode", "JEFiscalYear"];

    // Operator của sap.ui.model.Filter → sign / option của select-option
    var FILTER_OPERATORS = {
        EQ: { sign: "I", option: "EQ" },
        NE: { sign: "E", option: "EQ" },
        BT: { sign: "I", option: "BT" },
        NB: { sign: "E", option: "BT" },
        LT: { sign: "I", option: "LT" },
        LE: { sign: "I", option: "LE" },
        GT: { sign: "I", option: "GT" },
        GE: { sign: "I", option: "GE" },
        Contains: { sign: "I", option: "CP", prefix: "*", suffix: "*" },
        NotContains: { sign: "E", option: "CP", prefix: "*", suffix: "*" },
        StartsWith: { sign: "I", option: "CP", suffix: "*" },
        NotStartsWith: { sign: "E", option: "CP", suffix: "*" },
        EndsWith: { sign: "I", option: "CP", prefix: "*" },
        NotEndsWith: { sign: "E", option: "CP", prefix: "*" }
    };

    return {
        onInit: function () {
            // Key đang lọc trên tab Chi tiết batch (từ link Key ở tab Tổng hợp)
            this._aBatchKeys = [];
        },

        onAfterRendering: function () {
            var oView = this.getView();
            // Các nút trên toolbar và cột của bảng được Fiori tạo sau lần render đầu → thử lại vài lần
            var that = this;
            [0, 500, 1500, 3000].forEach(function (iDelay) {
                setTimeout(function () {
                    findButtons(oView, "exportExcelButton").forEach(function (oButton) {
                        oButton.setIcon("sap-icon://excel-attachment");
                    });
                    attachTableDecoration(that, SUM_ENTITY_SET, SUM_GROUPS);
                    attachTableDecoration(that, BATCH_ENTITY_SET, BATCH_GROUPS);
                }, iDelay);
            });

            // Quay về tab Tổng hợp → bỏ lọc theo Key. Fiori đếm số dòng trên các tab bằng filter của lần tải
            // bảng gần nhất (đã kèm điều kiện Key) → tải lại bảng batch để số trên tab về đúng.
            var oTabBar = findTabBar(oView);
            if (oTabBar && !this._bTabAttached) {
                this._bTabAttached = true;
                oTabBar.attachSelect(function (oTabEvent) {
                    if (oTabEvent.getParameter("key") !== BATCH_TAB_KEY && this._aBatchKeys.length) {
                        this._aBatchKeys = [];
                        rebindBatchTable(oView);
                    }
                }, this);
            }

            // Nhấn "Go" trên thanh lọc → bỏ lọc theo Key, tab batch hiện lại toàn bộ
            var oFilterBar = findFilterBar(oView);
            if (oFilterBar && !this._bSearchAttached) {
                this._bSearchAttached = true;
                oFilterBar.attachSearch(function () {
                    if (this._aBatchKeys.length) {
                        this._aBatchKeys = [];
                        rebindBatchTable(oView);
                    }
                }, this);
            }
        },

        // FS: Document Date mặc định từ ngày đầu tháng hiện tại đến ngày hiện tại.
        // Filter ngày (Edm.DateTime, display-format=Date) hiểu giá trị theo UTC → tạo ngày bằng Date.UTC,
        // nếu dùng 00:00 giờ local (UTC+7) sẽ bị lùi 1 ngày.
        onInitSmartFilterBarExtension: function (oEvent) {
            var oFilterBar = oEvent.getSource();
            var oToday = new Date();
            var oFrom = new Date(Date.UTC(oToday.getFullYear(), oToday.getMonth(), 1));
            var oTo = new Date(Date.UTC(oToday.getFullYear(), oToday.getMonth(), oToday.getDate()));
            var oData = oFilterBar.getFilterData() || {};
            oData.DocumentDate = {
                conditionTypeInfo: {
                    name: "sap.ui.comp.config.condition.DateRangeType",
                    data: { operation: "DATERANGE", value1: oFrom, value2: oTo, key: "DocumentDate" }
                },
                ranges: [{ operation: "BT", value1: oFrom, value2: oTo, exclude: false, keyField: "DocumentDate" }],
                items: []
            };
            oFilterBar.setFilterData(oData);
        },

        // Tab Chi tiết batch: thêm điều kiện RowKey của các dòng đã chọn ở tab Tổng hợp
        onBeforeRebindTableExtension: function (oEvent) {
            var oSmartTable = oEvent.getSource();
            var oBindingParams = oEvent.getParameter("bindingParams");
            var bSum = getEntitySet(oSmartTable) === SUM_ENTITY_SET;
            // Field không có cột (hoặc user ẩn cột) nhưng cần cho logic → tự thêm vào $select:
            // Criticality = tô đỏ dòng; NumberOfBatches = Key có link sang tab batch không;
            // GoodsIssueDate = năm chứng từ cho link Material Document → MIGO
            var oParams = oBindingParams.parameters = oBindingParams.parameters || {};
            var aSelect = oParams.select ? oParams.select.split(",") : [];
            if (aSelect.length) {
                (bSum ? [CRITICALITY_FIELD, BATCH_COUNT_FIELD, MD_DATE_FIELD].concat(JE_KEY_FIELDS) : [MD_DATE_FIELD]).forEach(function (sField) {
                    if (aSelect.indexOf(sField) < 0) { aSelect.push(sField); }
                });
                oParams.select = aSelect.join(",");
            }
            if (bSum) {
                return;
            }
            if (getEntitySet(oSmartTable) !== BATCH_ENTITY_SET) {
                return;
            }
            if (!this._aBatchKeys.length) {
                return;
            }
            oBindingParams.filters.push(new Filter({
                filters: this._aBatchKeys.map(function (sKey) {
                    return new Filter("RowKey", FilterOperator.EQ, sKey);
                }),
                and: false
            }));
        },

        // BA 21/12: bỏ nút "Xem chi tiết batch" — xem batch bằng link ở cột Key (setKeyLink → openBatches)

        // BA 21/12: bỏ nút "Bỏ lọc theo Key" — tab batch tự bỏ lọc Key khi quay về tab Tổng hợp hoặc bấm Go

        exportExcel: function () {
            mainExport(this.getView());
        }
    };

    // Mở tab Chi tiết batch chỉ với các Key đã cho (bấm link Key ở tab Tổng hợp).
    // Key không có batch (SO item chưa giao) → tab batch trống.
    function openBatches(oController, aKeys) {
        oController._aBatchKeys = aKeys;

        var oView = oController.getView();
        var oTabBar = findTabBar(oView);
        if (oTabBar && oTabBar.getSelectedKey() !== BATCH_TAB_KEY) {
            var oItem = oTabBar.getItems().filter(function (oTab) {
                return oTab.getKey && oTab.getKey() === BATCH_TAB_KEY;
            })[0];
            oTabBar.setSelectedKey(BATCH_TAB_KEY);
            oTabBar.fireSelect({ key: BATCH_TAB_KEY, selectedKey: BATCH_TAB_KEY, item: oItem, selectedItem: oItem });
        }
        rebindBatchTable(oView);
    }


    //////////////////////////////////////////////////////////////////////////
    // Main Logic Export Excel
    //
    // File xlsx 2 sheet (1_TongHop_DongDonHang + 2_ChiTiet_Batch) sinh hoàn toàn ở backend
    // (static action ExportExcel → zcl_ce_soflow_da_xlsx, layout theo file mẫu trong FS).
    // FE chỉ gửi filter + sort đang áp trên bảng Tổng hợp rồi nhận file về.
    function mainExport(oView) {
        var oRaw = getRaw(oView);

        if (!oRaw) {
            MessageBox.warning("Vui lòng nhấn \"Go\" để tải dữ liệu trước khi Export");
            return;
        }
        if (oRaw.totalLength === 0) {
            MessageBox.warning("Không có dữ liệu để Export");
            return;
        }

        var oParam;
        try {
            oParam = buildExportParam(oRaw);
        } catch (oError) {
            MessageBox.error("Không đọc được filter trên màn hình.");
            return;
        }

        var oBusy = new BusyDialog({
            title: "Đang xuất Excel",
            text: "Đang tạo file Excel..."
        });
        oBusy.open();

        function closeBusy() {
            oBusy.close();
            oBusy.destroy();
        }

        oRaw.model.callFunction("/" + EXPORT_ACTION, {
            method: "POST",
            urlParameters: { JsonString: JSON.stringify(oParam) },
            success: function (oData) {
                closeBusy();
                var oFile = getExportFile(oData);
                if (!oFile || !oFile.FileContent) {
                    MessageBox.warning("Không có dữ liệu để Export");
                    return;
                }
                downloadFile(oFile);
                MessageToast.show("Export thành công!");
            },
            error: function (oError) {
                closeBusy();
                MessageBox.error("Lỗi export: " + getErrorMessage(oError));
            }
        });
    }


    //////////////////////////////////////////////////////////////////////////
    // Tìm control trong view
    //
    // CHÚ Ý: view List Report còn chứa các value-help dialog (F4) của field filter; các
    // dialog này cũng có SmartTable riêng → phải lọc đúng SmartTable bind vào entity set cần tìm.
    function findSmartTable(oView, sEntitySet) {
        var aAll = oView.findAggregatedObjects(true);
        var oFound = null;

        for (var i = 0; i < aAll.length; i++) {
            if (aAll[i].getMetadata().getName() !== "sap.ui.comp.smarttable.SmartTable") {
                continue;
            }
            var oST = aAll[i];
            if (getEntitySet(oST) !== sEntitySet) {
                continue;
            }
            oFound = oST;
            var oInner = oST.getTable && oST.getTable();
            if (oInner && (oInner.getBinding("rows") || oInner.getBinding("items"))) {
                break;   // ưu tiên cái đã có binding
            }
        }
        return oFound;
    }

    function getEntitySet(oSmartTable) {
        var sES = (oSmartTable.getEntitySet && oSmartTable.getEntitySet()) || "";
        if (sES) { return sES; }
        var sPath = (oSmartTable.getTableBindingPath && oSmartTable.getTableBindingPath()) || "";
        return sPath.replace(/^\//, "");
    }

    function findByType(oView, sType) {
        var aAll = oView.findAggregatedObjects(true);
        for (var i = 0; i < aAll.length; i++) {
            if (aAll[i].getMetadata().getName() === sType) {
                return aAll[i];
            }
        }
        return null;
    }

    function findFilterBar(oView) {
        // SmartFilterBar của trang (không phải của các dialog F4: những cái đó nằm trong ValueHelpDialog)
        var aAll = oView.findAggregatedObjects(true);
        for (var i = 0; i < aAll.length; i++) {
            if (aAll[i].getMetadata().getName() === "sap.ui.comp.smartfilterbar.SmartFilterBar"
                && aAll[i].getEntitySet && aAll[i].getEntitySet() === SUM_ENTITY_SET) {
                return aAll[i];
            }
        }
        return null;
    }

    function findTabBar(oView) {
        return oView.byId("template::IconTabBar") || findByType(oView, "sap.m.IconTabBar");
    }

    // Có nhiều tab, Fiori Elements nhân bản các nút của entity set đầu tiên (SoFlowSum) cho mọi tab,
    // id có đuôi "-<key của tab>": exportExcelButton-tabSum, exportExcelButton-tabBatch, ...
    // → trả về map { tabSum: nút, tabBatch: nút }.
    function findButtonsByTab(oView, sId) {
        var oResult = {};
        oView.findAggregatedObjects(true, function (oControl) {
            var sLocal = oControl.getId ? oControl.getId().split(/--|::/).pop() : "";
            return sLocal === sId || sLocal.indexOf(sId + "-") === 0;
        }).forEach(function (oButton) {
            var sLocal = oButton.getId().split(/--|::/).pop();
            oResult[sLocal === sId ? "" : sLocal.substring(sId.length + 1)] = oButton;
        });
        return oResult;
    }

    function findButtons(oView, sId) {
        var oMap = findButtonsByTab(oView, sId);
        return Object.keys(oMap).map(function (sKey) { return oMap[sKey]; });
    }

    //////////////////////////////////////////////////////////////////////////
    // Màu nhóm cột 2 tab (giống mockup) + Key ở tab Tổng hợp là link sang tab Chi tiết batch
    //
    // GridTable hỗ trợ header nhiều tầng: column.multiLabels + column.headerSpan.
    // Tầng 1 = tên nhóm, gộp các cột liền nhau cùng nhóm; tầng 2 = tên cột.
    // User có thể ẩn / đổi thứ tự cột (personalization, variant) → mỗi lần bảng render lại thì
    // tính lại theo thứ tự cột đang hiện; chỉ sửa khi thứ tự đổi để không render lặp.
    function attachTableDecoration(oController, sEntitySet, aGroups) {
        var oSmartTable = findSmartTable(oController.getView(), sEntitySet);
        var oTable = oSmartTable && oSmartTable.getTable();
        if (!oTable || !oTable.getColumns || oTable._soflowDecorated) { return; }
        oTable._soflowDecorated = true;
        var fnDecorate = function () {
            // BA 21/12: cố định cột Key khi cuộn ngang (như freeze trong Excel), cả 2 tab.
            // Đặt trước decorateTable vì dải nhóm cột phải cắt tại ranh giới cột cố định.
            if (oTable.setFixedColumnCount && oTable.getFixedColumnCount() !== 1) {
                oTable.setFixedColumnCount(1);
                oTable._soflowSignature = null;
            }
            decorateTable(oTable, aGroups);
            setDocLinks(oTable);
            if (sEntitySet === SUM_ENTITY_SET) {
                setKeyLink(oController, oTable);
                setAmountWithoutCurrency(oTable);
                setRowHighlight(oTable);
                setAddressWidth(oTable);
            }
            // BA 21/12: ô số = 0 → để trống (giống Excel), cả 2 tab; chạy sau setAmountWithoutCurrency
            setZeroBlank(oTable);
        };
        oTable.addEventDelegate({
            onAfterRendering: function () {
                setTimeout(fnDecorate, 0);
            }
        });
        fnDecorate();
    }

    // BA 29/12: địa chỉ dài → nới cột Payer Address. SmartTable tự tính lại bề rộng (rem, tối đa ~20) sau khi
    // có dữ liệu nên phải đặt lại sau mỗi lần bảng render; user tự kéo cột thì bề rộng là px → giữ nguyên.
    function setAddressWidth(oTable) {
        oTable.getColumns().forEach(function (oColumn) {
            var sWidth = oColumn.getWidth() || "";
            if (getColumnKey(oColumn) === "PayerAddress" && /rem$/.test(sWidth) && parseFloat(sWidth) <= 21) {
                oColumn.setWidth("34rem");
            }
        });
    }

    // Test 21/12: bấm Key ở tab Tổng hợp → mở tab Chi tiết batch của Key đó
    function setKeyLink(oController, oTable) {
        oTable.getColumns().forEach(function (oColumn) {
            if (getColumnKey(oColumn) !== "RowKey" || oColumn._soflowLink) { return; }
            oColumn._soflowLink = true;
            // Có batch → link mở tab Chi tiết batch; không có batch → chữ thường
            var oLink = new Link({
                text: "{RowKey}",
                wrapping: false,
                visible: "{= ${" + BATCH_COUNT_FIELD + "} > 0 }",
                press: function (oEvent) {
                    var oContext = oEvent.getSource().getBindingContext();
                    var sKey = oContext && oContext.getProperty("RowKey");
                    if (sKey) {
                        openBatches(oController, [sKey]);
                    }
                }
            }).addStyleClass("soflowKeyLink");
            var oText = new Text({
                text: "{RowKey}",
                wrapping: false,
                visible: "{= !(${" + BATCH_COUNT_FIELD + "} > 0) }"
            }).addStyleClass("soflowKeyText");
            oColumn.setTemplate(new HBox({ items: [oLink, oText] }));
        });
    }

    // Cột số chứng từ (DOC_LINKS) → link mở app chuẩn ở tab mới, giữ nguyên báo cáo đang xem
    function setDocLinks(oTable) {
        oTable.getColumns().forEach(function (oColumn) {
            var sKey = getColumnKey(oColumn);
            var oTarget = DOC_LINKS[sKey];
            if (!oTarget || oColumn._soflowDocLink) { return; }
            oColumn._soflowDocLink = true;
            oColumn.setTemplate(new Link({
                text: "{" + sKey + "}",
                wrapping: false,
                press: function (oEvent) {
                    var oLink = oEvent.getSource();
                    var oContext = oLink.getBindingContext();
                    var sValue = oContext && oContext.getProperty(sKey);
                    // Một ô có thể có nhiều chứng từ nối bằng ";" (backend join_text) → cho chọn
                    var aDocs = String(sValue || "").split(";").map(function (s) { return s.trim(); })
                        .filter(Boolean);
                    if (!aDocs.length) { return; }
                    var fnOpen = function (sDoc) {
                        openStandardApp(oTarget, buildDocParams(oTarget, oContext, sDoc));
                    };
                    if (aDocs.length === 1) {
                        fnOpen(aDocs[0]);
                        return;
                    }
                    new ActionSheet({
                        placement: "Bottom",
                        buttons: aDocs.map(function (sDoc) {
                            return new Button({ text: sDoc, press: function () { fnOpen(sDoc); } });
                        }),
                        afterClose: function (oCloseEvent) { oCloseEvent.getSource().destroy(); }
                    }).openBy(oLink);
                }
            }).addStyleClass("soflowDocLink"));
        });
    }

    function buildDocParams(oTarget, oContext, sDoc) {
        var oParams = {};
        oParams[oTarget.param] = sDoc;
        if (oTarget.withYear) {
            var oDate = oContext.getProperty(MD_DATE_FIELD);
            if (oDate instanceof Date) {
                oParams.MaterialDocumentYear = String(oDate.getUTCFullYear());
            }
        }
        if (oTarget.withJeKey) {
            oParams.CompanyCode = oContext.getProperty("JECompanyCode");
            oParams.FiscalYear = oContext.getProperty("JEFiscalYear");
        }
        return oParams;
    }

    function openStandardApp(oTarget, oParams) {
        if (!sap.ushell || !sap.ushell.Container) {
            MessageToast.show("Chỉ mở được app chuẩn khi chạy trong Fiori Launchpad");
            return;
        }
        sap.ushell.Container.getServiceAsync("Navigation").then(function (oNav) {
            var oIntent = {
                target: { semanticObject: oTarget.semanticObject, action: oTarget.action },
                params: oParams
            };
            return oNav.isNavigationSupported([oIntent]).then(function (aResult) {
                if (!aResult[0] || !aResult[0].supported) {
                    MessageBox.warning("Bạn chưa được phân quyền app chuẩn để xem chứng từ này ("
                        + oTarget.semanticObject + "-" + oTarget.action + ").");
                    return;
                }
                if (oTarget.migoDisplay) {
                    return openMigoDisplay(oNav, oTarget, oParams);
                }
                return oNav.getHref(oIntent).then(function (sHash) {
                    window.open(window.location.href.split("#")[0] + sHash, "_blank", "noopener");
                });
            });
        }).catch(function () {
            MessageToast.show("Không mở được app chuẩn");
        });
    }

    // MIGO nhớ thao tác lần trước của từng user (vd A03 Cancellation) và bỏ qua GODYNPRO-ACTION khi chạy OK_GO,
    // nên muốn luôn vào A04 Display phải đi 2 bước (đã thử trên client 100, 22/12):
    //   Bước 1: mở MIGO với mã lệnh MIGO_OK_ACTION + A04 + R02 → MIGO chuyển sang A04 nhưng chưa nạp chứng từ
    //           (số chứng từ chỉ điền sẵn nếu thao tác trước cũng dùng R02; từ A01/R01 PO… thì ô này trống).
    //   Bước 2: khi ô thao tác của MIGO đã là A04 → gọi lại chỉ với số + năm chứng từ → MIGO nạp chứng từ ở A04.
    // Tab mới cùng origin với báo cáo nên đọc được nội dung để biết bước 1 xong. Không đọc được / quá thời gian
    // → dừng ở bước 1 (A04, user tự nhập số / nhấn Enter) — không bao giờ rơi về thao tác cũ.
    function openMigoDisplay(oNav, oTarget, oParams) {
        var oTargetDef = { semanticObject: oTarget.semanticObject, action: oTarget.action };
        var oStep1 = Object.assign({}, oParams, {
            "GODYNPRO-ACTION": "A04",
            "GODYNPRO-REFDOC": "R02",
            "DYNP_OKCODE": "MIGO_OK_ACTION"
        });
        return Promise.all([
            oNav.getHref({ target: oTargetDef, params: oStep1 }),
            oNav.getHref({ target: oTargetDef, params: oParams })
        ]).then(function (aHash) {
            var oWindow = window.open(window.location.href.split("#")[0] + aHash[0], "_blank");
            if (!oWindow) { return; }
            var iTries = 0;
            var iTimer = setInterval(function () {
                iTries++;
                try {
                    if (oWindow.closed || iTries > 400) {
                        clearInterval(iTimer);
                        return;
                    }
                    if (isMigoInDisplay(oWindow.document)) {
                        clearInterval(iTimer);
                        oWindow.location.hash = aHash[1];
                    }
                } catch (e) {
                    clearInterval(iTimer);
                }
            }, 300);
        });
    }

    // Màn hình MIGO (WebGUI chạy trong iframe của launchpad) đã hiện và ô thao tác GODYNPRO-ACTION đang là A04.
    // Đọc khoá kỹ thuật trong lsdata, không đọc chữ hiển thị → không phụ thuộc ngôn ngữ đăng nhập.
    function isMigoInDisplay(oDocument) {
        var aFrames = oDocument.querySelectorAll("iframe");
        for (var i = 0; i < aFrames.length; i++) {
            var oFrameDoc = aFrames[i].contentDocument;
            var oAction = oFrameDoc && oFrameDoc.querySelector("input[lsdata*='GODYNPRO-ACTION']");
            if (oAction && oAction.getAttribute("lsdata").indexOf("\"A04\"") >= 0) { return true; }
        }
        return false;
    }

    // Cột số (Edm.Decimal / Int...) có giá trị 0 → ô trống. Giữ nguyên type + formatter của template,
    // chỉ bọc thêm 1 formatter: chuỗi đã định dạng không có chữ số 1-9 (0, 0.000, 0,00) → "".
    function setZeroBlank(oTable) {
        var oModel = oTable.getModel();
        var oMeta = oModel && oModel.getServiceMetadata && oModel.getServiceMetadata();
        var oBinding = oTable.getBinding("rows");
        if (!oMeta || !oBinding) { return; }
        var sEntitySet = oBinding.getPath().replace("/", "");
        var oTypes = {};
        oMeta.dataServices.schema.forEach(function (oSchema) {
            (oSchema.entityType || []).forEach(function (oType) {
                if (oType.name !== sEntitySet + "Type") { return; }
                (oType.property || []).forEach(function (oProp) { oTypes[oProp.name] = oProp.type; });
            });
        });
        oTable.getColumns().forEach(function (oColumn) {
            var sKey = getColumnKey(oColumn);
            if (oColumn._soflowZero || !/Decimal|Double|Single|Int|Byte/.test(oTypes[sKey] || "")) { return; }
            var oTemplate = oColumn.getTemplate();
            var oInfo = oTemplate && oTemplate.getBindingInfo && oTemplate.getBindingInfo("text");
            if (!oInfo || !oInfo.parts) { return; }
            oColumn._soflowZero = true;
            var fnOriginal = oInfo.formatter;
            // Cột tiền = binding ghép (số tiền + loại tiền): có formatter thì UI5 bỏ qua type của binding ghép
            // (mất dấu phân cách hàng nghìn) → tự định dạng bằng type đó trong formatter.
            var oCompositeType = oInfo.parts.length > 1 && !fnOriginal ? oInfo.type : null;
            // Số lượng (BA 29/12): số chẵn không hiện ".000", số lẻ chỉ hiện phần lẻ thực có (tối đa 3 số lẻ).
            // Định dạng từ giá trị gốc, không cắt chuỗi đã định dạng (dấu phân cách tùy theo user).
            var oQuantityFormat = /Quantity$/.test(sKey) && oInfo.parts.length === 1
                ? NumberFormat.getFloatInstance({ minFractionDigits: 0, maxFractionDigits: 3, groupingEnabled: true })
                : null;
            var oNew = oTemplate.clone();
            oNew.bindProperty("text", {
                parts: oInfo.parts.map(function (oPart) {
                    return { path: oPart.path, type: oQuantityFormat ? undefined : oPart.type };
                }),
                type: oCompositeType || oQuantityFormat ? undefined : oInfo.type,
                formatter: function () {
                    var vText;
                    if (oCompositeType) {
                        vText = oCompositeType.formatValue(Array.prototype.slice.call(arguments), "string");
                    } else if (oQuantityFormat) {
                        vText = oQuantityFormat.format(arguments[0]);
                    } else {
                        vText = fnOriginal ? fnOriginal.apply(this, arguments) : arguments[0];
                    }
                    return vText === null || vText === undefined || !/[1-9]/.test(String(vText)) ? "" : vText;
                }
            });
            oColumn.setTemplate(oNew);
        });
    }

    // Cột tiền: chỉ hiện số (định dạng theo số lẻ của loại tiền), bỏ mã tiền phía sau
    function setAmountWithoutCurrency(oTable) {
        oTable.getColumns().forEach(function (oColumn) {
            var sKey = getColumnKey(oColumn);
            var sCurrency = AMOUNT_COLUMNS[sKey];
            if (!sCurrency || oColumn._soflowAmount) { return; }
            oColumn._soflowAmount = true;
            oColumn.setTemplate(new Text({
                wrapping: false,
                textAlign: "End",
                text: {
                    parts: [{ path: sKey }, { path: sCurrency }],
                    type: new CurrencyType({ showMeasure: false }),
                    formatOptions: { showMeasure: false }
                }
            }));
        });
    }

    // Dòng có Criticality = 1 → thanh đỏ đầu dòng (row highlight "Error")
    function setRowHighlight(oTable) {
        if (!oTable.setRowSettingsTemplate || oTable._soflowHighlight) { return; }
        oTable._soflowHighlight = true;
        oTable.setRowSettingsTemplate(new RowSettings({
            highlight: {
                path: CRITICALITY_FIELD,
                formatter: function (vValue) {
                    return Number(vValue) === 1 ? "Error" : "None";
                }
            }
        }));
    }

    function getColumnKey(oColumn) {
        var oP13n = oColumn.data("p13nData");
        if (oP13n && (oP13n.columnKey || oP13n.leadingProperty)) {
            return oP13n.columnKey || oP13n.leadingProperty;
        }
        return oColumn.getId().split("-").pop();
    }

    function getGroup(aGroups, sColumnKey) {
        for (var i = 0; i < aGroups.length; i++) {
            if (aGroups[i].columns.indexOf(sColumnKey) >= 0) { return aGroups[i]; }
        }
        return null;
    }

    function getColumnText(oColumn) {
        var oLabel = oColumn.getLabel && oColumn.getLabel();
        if (oLabel && oLabel.getText) { return oLabel.getText(); }
        var aMulti = oColumn.getMultiLabels();
        return aMulti.length ? aMulti[aMulti.length - 1].getText() : "";
    }

    function decorateTable(oTable, aGroups) {
        if (oTable.bIsDestroyed) { return; }
        var aColumns = oTable.getColumns().filter(function (oColumn) { return oColumn.getVisible(); });
        if (!aColumns.length) { return; }

        // Dải nhóm không được vắt qua ranh giới cột cố định (tab batch: Key cố định, dải "Key" phủ 7 cột)
        // → cắt dải tại đó, phần sau lặp lại tên nhóm.
        var iFixed = oTable.getFixedColumnCount ? oTable.getFixedColumnCount() : 0;
        var sSignature = iFixed + ":" + aColumns.map(function (oColumn) { return oColumn.getId(); }).join("|");
        if (oTable._soflowSignature === sSignature) { return; }
        oTable._soflowSignature = sSignature;

        var i = 0;
        while (i < aColumns.length) {
            var oGroup = getGroup(aGroups, getColumnKey(aColumns[i]));
            var j = i + 1;
            while (j < aColumns.length && j !== iFixed && oGroup
                && getGroup(aGroups, getColumnKey(aColumns[j])) === oGroup) { j++; }

            for (var k = i; k < j; k++) {
                setColumnHeader(aColumns[k], oGroup, k === i ? j - i : 1, k === i);
            }
            i = j;
        }
    }

    function setColumnHeader(oColumn, oGroup, iSpan, bFirst) {
        var sText = getColumnText(oColumn);
        var sKey = oGroup ? oGroup.key : "";
        var oBand = new Label({ text: bFirst && oGroup ? oGroup.label : "", wrapping: false });
        var oLabel = new Label({ text: sText, tooltip: sText, wrapping: true });
        if (sKey) {
            oBand.addStyleClass("soflowBand soflowBand-" + sKey);
            oLabel.addStyleClass("soflowCol soflowCol-" + sKey);
        }
        oColumn.destroyMultiLabels();
        oColumn.addMultiLabel(oBand);
        oColumn.addMultiLabel(oLabel);
        oColumn.setHeaderSpan([iSpan, 1]);
    }

    function rebindBatchTable(oView) {
        var oSmartTable = findSmartTable(oView, BATCH_ENTITY_SET);
        if (oSmartTable) {
            oSmartTable.rebindTable();
        }
    }

    // Filter + sort để export: lấy từ bảng Tổng hợp nếu đã tải (gồm cả filter trên cột),
    // nếu chưa (user chỉ mở tab batch) thì lấy filter trên thanh lọc.
    function getRaw(oView) {
        var oSmartTable = findSmartTable(oView, SUM_ENTITY_SET);
        var oTable = oSmartTable && oSmartTable.getTable();
        var oBinding = oTable && (oTable.getBinding("rows") || oTable.getBinding("items"));
        if (oBinding) {
            return {
                model: oBinding.getModel(),
                filters: [].concat(oBinding.aApplicationFilters || []).concat(oBinding.aFilters || []),
                sorters: oBinding.aSorters || [],
                totalLength: oBinding.getLength()
            };
        }

        var oBatchTable = findSmartTable(oView, BATCH_ENTITY_SET);
        var oBatchInner = oBatchTable && oBatchTable.getTable();
        var oBatchBinding = oBatchInner && (oBatchInner.getBinding("rows") || oBatchInner.getBinding("items"));
        var oFilterBar = findFilterBar(oView);
        if (!oBatchBinding || !oFilterBar) { return null; }
        return {
            model: oBatchBinding.getModel(),
            filters: oFilterBar.getFilters() || [],
            sorters: [],
            totalLength: undefined   // chưa biết số dòng Tổng hợp → để backend báo nếu không có dữ liệu
        };
    }


    //////////////////////////////////////////////////////////////////////////
    // Filter + sort của bảng → tham số JsonString của action ExportExcel
    // (ty_export_param trong zbp_ce_soflow_da_sum):
    // { filters: [{ name: "SALESORGANIZATION", range: [{ sign, option, low, high }] }],
    //   sort:    [{ name: "SALESORDER", descending: false }] }
    function buildExportParam(oRaw) {
        var oRanges = {};
        var aNames = [];
        oRaw.filters.forEach(function (oFilter) {
            collectFilter(oFilter, oRanges, aNames);
        });

        return {
            filters: aNames.map(function (sName) {
                return { name: sName, range: oRanges[sName] };
            }),
            sort: oRaw.sorters.map(function (oSorter) {
                return {
                    name: (oSorter.sPath || "").toUpperCase(),
                    descending: !!oSorter.bDescending
                };
            }).filter(function (oSort) {
                return !!oSort.name;
            })
        };
    }

    // Filter của bảng là cây lồng nhau (AND giữa các field, OR giữa các giá trị) → gom về
    // từng field, giống cách backend nhận filter khi query màn hình (get_as_ranges)
    function collectFilter(oFilter, oRanges, aNames) {
        if (!oFilter) { return; }
        var aSubFilters = oFilter.aFilters || (oFilter.getFilters && oFilter.getFilters());
        if (aSubFilters && aSubFilters.length) {
            aSubFilters.forEach(function (oSubFilter) {
                collectFilter(oSubFilter, oRanges, aNames);
            });
            return;
        }
        if (!oFilter.sPath) { return; }

        var oRange = toRange(oFilter);
        if (!oRange) { return; }

        var sName = oFilter.sPath.toUpperCase();
        if (!oRanges[sName]) {
            oRanges[sName] = [];
            aNames.push(sName);
        }
        oRanges[sName].push(oRange);
    }

    function toRange(oFilter) {
        var oOperator = FILTER_OPERATORS[oFilter.sOperator];
        if (!oOperator) { return null; }

        var sLow = toFilterValue(oFilter.oValue1);
        // Chỉ EQ / NE được phép để trống (điều kiện "<trống>" trên filter bar)
        if (!sLow && oOperator.option !== "EQ") { return null; }

        return {
            sign: oOperator.sign,
            option: oOperator.option,
            low: (oOperator.prefix || "") + sLow + (oOperator.suffix || ""),
            high: oOperator.option === "BT" ? toFilterValue(oFilter.oValue2) : ""
        };
    }

    // Ngày → YYYYMMDD. OData V2 có thể trả ngày dạng 00:00 UTC hoặc 00:00 giờ local
    // → cộng 12 tiếng rồi lấy theo UTC thì luôn ra đúng ngày user đã chọn.
    function toFilterValue(vValue) {
        if (vValue === null || vValue === undefined) { return ""; }
        if (vValue instanceof Date) {
            var oDate = new Date(vValue.getTime() + 12 * 3600 * 1000);
            return String(oDate.getUTCFullYear())
                + String(oDate.getUTCMonth() + 1).padStart(2, "0")
                + String(oDate.getUTCDate()).padStart(2, "0");
        }
        return String(vValue);
    }


    //////////////////////////////////////////////////////////////////////////
    // Kết quả action (complex type) → { MimeType, FileName, FileContent, FileExtension }
    function getExportFile(oData) {
        if (!oData) { return null; }
        if (oData[EXPORT_ACTION]) { return oData[EXPORT_ACTION]; }
        if (oData.results && oData.results.length) { return oData.results[0]; }
        return oData;
    }

    function decodeBase64(sBase64) {
        var sValue = (sBase64 || "").replace(/_/g, "/").replace(/-/g, "+");
        var iPad = sValue.length % 4;
        if (iPad) {
            sValue += "=".repeat(4 - iPad);
        }
        var sBinary = atob(sValue);
        var aBytes = new Uint8Array(sBinary.length);
        for (var i = 0; i < sBinary.length; i++) {
            aBytes[i] = sBinary.charCodeAt(i);
        }
        return aBytes;
    }

    function downloadFile(oFile) {
        var sMimeType = oFile.MimeType || "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
        var oBlob = new Blob([decodeBase64(oFile.FileContent)], { type: sMimeType });
        var sUrl = URL.createObjectURL(oBlob);
        var oLink = document.createElement("a");
        oLink.href = sUrl;
        oLink.download = (oFile.FileName || DEFAULT_FILE_NAME) + "." + (oFile.FileExtension || "xlsx");
        document.body.appendChild(oLink);
        oLink.click();
        document.body.removeChild(oLink);
        setTimeout(function () { URL.revokeObjectURL(sUrl); }, 1000);
    }

    // Lỗi trả về từ backend (failed / reported của action) → message hiển thị cho user
    function getErrorMessage(oError) {
        var sText = oError && oError.responseText;
        if (sText) {
            try {
                var oParsed = JSON.parse(sText);
                var oErr = oParsed.error || {};
                var aDetails = (oErr.innererror && oErr.innererror.errordetails) || [];
                if (aDetails.length && aDetails[0].message) {
                    return aDetails[0].message;
                }
                if (oErr.message && oErr.message.value) {
                    return oErr.message.value;
                }
            } catch (e) { /* responseText không phải JSON */ }
        }
        return (oError && oError.message) || "Có lỗi xảy ra";
    }
});
