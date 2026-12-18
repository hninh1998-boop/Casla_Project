sap.ui.define([
    "sap/ui/core/mvc/ControllerExtension",
    "sap/fe/templates/ListReport/ExtensionAPI",
    "sap/m/BusyDialog",
    "sap/ui/model/odata/v4/ODataContextBinding",
    "sap/m/MessageBox",
    "sap/m/PDFViewer",
    "sap/m/Dialog",
    "sap/m/Toolbar",
    "sap/m/ToolbarSpacer",
    "sap/m/Select",
    "sap/ui/core/Item",
    "sap/m/Button",
    "sap/m/Text",
    "sap/m/Label",
    "sap/m/DatePicker",
    "sap/m/HBox",
    "sap/ui/layout/form/SimpleForm"
], function (
    ControllerExtension, ExtensionAPI, BusyDialog, ODataContextBinding, MessageBox,
    PDFViewer, Dialog, Toolbar, ToolbarSpacer, Select, Item, Button, Text,
    Label, DatePicker, HBox, SimpleForm
) {
    'use strict';

    const NS = "com.sap.gateway.srvd.zui_in_container.v0001.";
    const ACTION_FQN = NS + "btnPrintPDF(...)";
    const groupId = "$auto";

    return ControllerExtension.extend("zincontainer.ext.controller.Container", {
        // (tuỳ chọn) metadata cho public method
        metadata: {
            methods: {
                onUploadConfig: { public: true }
            }
        },

        fixBase64: function (s) { return s.replace(/_/g, "/").replace(/-/g, "+"); },

        // === Helper: Base64 -> {blob, url, data} (có chuẩn hoá + padding)
        b64ToSources: function (b64, mime) {
            var s = (b64 || "").replace(/_/g, "/").replace(/-/g, "+");
            var pad = s.length % 4; if (pad) s += "=".repeat(4 - pad);
            var bin = atob(s), u8 = new Uint8Array(bin.length);
            for (var i = 0; i < bin.length; i++) u8[i] = bin.charCodeAt(i);
            var type = mime || "application/pdf";
            var blob = new Blob([u8], { type: type });
            return { blob, url: URL.createObjectURL(blob), data: "data:" + type + ";base64," + s };
        },

        buildPdfIframeHtml: function (src) {
            var fit = "#page=1&zoom=page-fit";
            var safeSrc = src + fit;
            return (
                "<iframe " +
                "style='border:0;width:100%;height:100%;' " +
                "referrerpolicy='no-referrer' loading='eager' " +
                "src='" + safeSrc + "'" +
                "></iframe>"
            );
        },

        waitPdfLoaded: function (viewer, timeoutMs) {
            return new Promise((resolve, reject) => {
                const done = () => {
                    viewer.detachLoaded(onLoaded);
                    viewer.detachError(onError);
                    if (tm) clearTimeout(tm);
                };
                const onLoaded = () => { done(); resolve(); };
                const onError = () => { done(); reject(new Error("viewer error")); };
                viewer.attachLoaded(onLoaded);
                viewer.attachError(onError);
                const tm = setTimeout(() => { done(); reject(new Error("viewer timeout")); }, timeoutMs || 900);
            });
        },

        presentFile: async function (file) {
            const src = (file.data || file.url) + "#page=1&zoom=page-fit";
            this._pdfViewer.setVisible(false);
            const busy = new sap.m.BusyDialog({ text: "Loading PDF..." });
            busy.open();

            try {
                this._usingHtml = false;
                this._stack.removeAllItems();
                this._stack.addItem(this._pdfViewer);

                this._pdfViewer.setTitle(file.name + (file.ext ? "." + file.ext : ""));
                this._pdfViewer.setSource(src);

                await this.waitPdfLoaded(this._pdfViewer, 900);
                this._pdfViewer.setVisible(true);
            } catch (e) {
                if (!this._html) this._html = new sap.ui.core.HTML();
                this._html.setContent(this.buildPdfIframeHtml(src));
                this._stack.removeAllItems();
                this._stack.addItem(this._html);
                this._usingHtml = true;
            } finally {
                busy.close();
            }
        },

        getSelectedFieldArraysUniqueFast: function () {
            const sel = this.base.getExtensionAPI().getSelectedContexts() || [];

            const plSet = new Set(), obSet = new Set(), obitSet = new Set(), maSet = new Set(), nmSet = new Set(), tkSet = new Set(), qlSet = new Set()
                , conSet = new Set(), thungSet = new Set(), chiSet = new Set(), sttSet = new Set();
            const PL = [], OB = [], OBIT = [], MA = [], NM = [], TK = [], THUNG = [], QL = [], CON = [], CHI = [], STT = [];

            const uniqPush = (set, arr, v) => {
                if (v === null || v === undefined) return;
                const s = String(v).trim();
                if (!s) return;
                if (!set.has(s)) { set.add(s); arr.push(s); }
            };

            for (let i = 0; i < sel.length; i++) {
                const o = sel[i].getObject?.() || {};

                uniqPush(plSet, PL, o.Plant);
                uniqPush(obSet, OB, o.OutboundDelivery);
                uniqPush(obitSet, OBIT, o.OutboundDeliveryItem);
                uniqPush(maSet, MA, o.Matnr);
                uniqPush(nmSet, NM, o.NhaMay);
                uniqPush(tkSet, TK, o.ThuKho);
                uniqPush(qlSet, QL, o.QuanLyKho);
                uniqPush(thungSet, THUNG, o.KtThung);
                uniqPush(conSet, CON, o.Container);
                uniqPush(chiSet, CHI, o.SoChi);
                uniqPush(sttSet, STT, o.Stt);

            }

            return {
                Plant: PL,
                OutboundDelivery: OB,
                OutboundDeliveryItem: OBIT,
                Matnr: MA,
                ThuKho: TK,
                QuanLyKho: QL,
                NhaMay: NM,
                KtThung: THUNG,
                Container: CON,
                SoChi: CHI,
                Stt: STT,

            };
        },


        // <== BÔI VÀNG: Handler nút In - mở popup chọn ngày trước khi in
        Container: function () {
            const api = this.base.getExtensionAPI();
            const sel = api.getSelectedContexts();
            if (!sel?.length) {
                sap.m.MessageToast.show("Vui lòng chọn ít nhất 1 dòng.");
                return;
            }

            const that = this;

            // Ngày hôm nay -> yyyyMMdd
            const today = new Date();
            const yyyy = today.getFullYear();
            const mm = String(today.getMonth() + 1).padStart(2, "0");
            const dd = String(today.getDate()).padStart(2, "0");
            const sTodayDats = yyyy + "-" + mm + "-" + dd;

            const oDatePicker = new sap.m.DatePicker({
                valueFormat: "yyyy-MM-dd",
                displayFormat: "dd/MM/yyyy",
                value: sTodayDats
            });

            const oDialog = new sap.m.Dialog({
                title: "Form biên bản đóng container",
                contentWidth: "24rem",
                horizontalScrolling: false,
                verticalScrolling: false,
                resizable: false,
                draggable: false,
                stretch: false,
                content: [
                    new sap.ui.layout.form.SimpleForm({
                        editable: true,
                        layout: "ResponsiveGridLayout",
                        labelSpanXL: 2,
                        labelSpanL: 2,
                        labelSpanM: 2,
                        labelSpanS: 2,
                        adjustLabelSpan: false,
                        emptySpanXL: 0,
                        emptySpanL: 0,
                        emptySpanM: 0,
                        emptySpanS: 0,
                        columnsXL: 1,
                        columnsL: 1,
                        columnsM: 1,
                        singleContainerFullSize: false,
                        content: [
                            new sap.m.Label({ text: "Date", labelFor: oDatePicker }),
                            oDatePicker
                        ]
                    })
                ],
                beginButton: new sap.m.Button({
                    text: "Print",
                    type: "Emphasized",
                    press: function () {
                        const sDate = oDatePicker.getValue();
                        if (!sDate) {
                            sap.m.MessageToast.show("Vui lòng chọn ngày.");
                            return;
                        }
                        oDialog.close();
                        that._doPrintContainer(sDate);
                    }
                }),
                endButton: new sap.m.Button({
                    text: "Cancel",
                    press: function () { oDialog.close(); }
                }),
                afterClose: function () { oDialog.destroy(); }
            });

            this.base.getView().addDependent(oDialog);
            oDialog.open();
        },

        // <== BÔI VÀNG: Logic in PDF cũ (đổi tên từ Container -> _doPrintContainer, thêm tham số sDate)
        _doPrintContainer: async function (sDate) {
            const api = this.base.getExtensionAPI();
            const model = api.getModel();
            const sel = api.getSelectedContexts();

            if (!sel?.length) {
                sap.m.MessageToast.show("Vui lòng chọn ít nhất 1 dòng.");
                return;
            }

            const busy = new sap.m.BusyDialog({ text: "Generating PDF..." });
            busy.open();

            try {
                const A = this.getSelectedFieldArraysUniqueFast(sel);

                var op = /** @type {sap.ui.model.odata.v4.ODataContextBinding} */
                    (model.bindContext("/ZC_IN_CONTAINER/" + ACTION_FQN, undefined, { $$groupId: "$auto" }));


                op.setParameter("Plant", A.Plant.join(","));
                op.setParameter("OutboundDelivery", A.OutboundDelivery.join(","));
                op.setParameter("OutboundDeliveryItem", A.OutboundDeliveryItem.join(","));
                op.setParameter("Matnr", A.Matnr.join(","));
                op.setParameter("ThuKho", A.ThuKho.join(","));
                op.setParameter("QuanLyKho", A.QuanLyKho.join(","));
                op.setParameter("NhaMay", A.NhaMay.join(","));
                op.setParameter("KtThung", A.KtThung.join(","));
                op.setParameter("Container", A.Container.join(","));
                op.setParameter("SoChi", A.SoChi.join(","));
                op.setParameter("Stt", A.Stt.join(","));
                op.setParameter("date1", sDate);                        // <== BÔI VÀNG

                await op.invoke();

                const r = op.getBoundContext().getObject();
                if (!r?.fileContent) throw new Error("No file content returned.");

                const conv = this.b64ToSources(r.fileContent, r.mimeType || "application/pdf");
                const file = {
                    name: r.fileName || "Document",
                    ext: r.fileExtension || ((r.mimeType === "application/pdf") ? "pdf" : ""),
                    mimeType: r.mimeType || "application/pdf",
                    blob: conv.blob, url: conv.url, data: conv.data
                };

                this.openMultiPdfPreview([file]);

            } catch (e) {
                console.error("[btnPreviewPDF one-shot]", e);
                sap.m.MessageBox.error(e?.message || "Print PDF failed.");
            } finally {
                busy.close();
            }
        },

        openMultiPdfPreview: function (files) {
            var that = this;

            if (!this._pdfDialog) {
                this._pdfViewer = new sap.m.PDFViewer({
                    width: "100%",
                    height: "100%"
                });

                this._pdfSelect = new sap.m.Select({
                    width: "350px",
                    change: function (oEvent) {
                        var idx = Number(oEvent.getParameter("selectedItem").getKey());
                        var f = that._pdfFiles[idx];
                        if (f) { that.presentFile(f); }
                    }
                });

                var btnDownload = new sap.m.Button({
                    text: "Download",
                    press: function () {
                        var idx = Number(that._pdfSelect.getSelectedKey());
                        var f = that._pdfFiles[idx];
                        if (f) {
                            sap.ui.core.util.File.save(
            /** @type {any} */(f.blob),
                                f.name,
                                f.ext || "pdf",
                                f.mimeType || "application/pdf",
                                "utf-8"
                            );
                        }
                    }
                });

                var btnPrint = new sap.m.Button({
                    text: "Print",
                    press: function () {
                        var idx = Number(that._pdfSelect.getSelectedKey());
                        var f = that._pdfFiles[idx];
                        if (!f) return;

                        try {
                            if (that._usingHtml && that._html) {
                                const iframeEl = that._html.getDomRef()?.querySelector("iframe");
                                if (iframeEl && iframeEl.contentWindow) {
                                    iframeEl.contentWindow.focus();
                                    iframeEl.contentWindow.print();
                                    return;
                                }
                            }

                            const blobUrl = f.url || URL.createObjectURL(f.blob);

                            const newTab = window.open(blobUrl, "_blank");

                            if (!newTab) {
                                sap.m.MessageBox.warning("Trình duyệt đang chặn cửa sổ bật lên. Vui lòng cho phép popup để in.");
                                return;
                            }

                            newTab.onload = function () {
                                try {
                                    newTab.focus();
                                    newTab.print();
                                } catch (err) {
                                    console.warn("print() trong tab mới bị chặn:", err);
                                }
                            };
                        } catch (e) {
                            console.error("Print error:", e);
                            sap.m.MessageBox.error("Không thể in file PDF.");
                        }
                    }
                });


                var btnClose = new sap.m.Button({
                    text: "Close",
                    type: "Transparent",
                    press: function () { that._pdfDialog.close(); }
                });

                var header = new sap.m.Toolbar({
                    content: [
                        new sap.m.Text({ text: "Preview PDFs" }),
                        new sap.m.ToolbarSpacer(),
                        new sap.m.Text({ text: "Chọn file:" }),
                        this._pdfSelect,
                        new sap.m.ToolbarSpacer(),
                        btnDownload,
                        btnPrint,
                        btnClose
                    ]
                });

                this._stack = new sap.m.VBox({
                    width: "100%",
                    height: "100%",
                    renderType: "Bare",
                    fitContainer: true
                }).addStyleClass("pdfFill");
                this._stack.addItem(this._pdfViewer);

                this._pdfDialog = new sap.m.Dialog({
                    contentWidth: "98vw",
                    contentHeight: "96vh",
                    stretch: true,
                    resizable: true,
                    draggable: true,
                    horizontalScrolling: false,
                    verticalScrolling: false,
                    customHeader: header,
                    content: [this._stack],
                    afterOpen: function () {
                        that._stack.setWidth("100%");
                        that._stack.setHeight("100%");
                        that._pdfViewer.setWidth("100%");
                        that._pdfViewer.setHeight("100%");
                    },
                    afterClose: () => this.cleanupPdfPreview()
                }).addStyleClass("pdfDialogFull");
            }

            this._usingHtml = false;
            this._pdfFiles = files;

            this._pdfSelect.destroyItems();
            files.forEach(function (f, i) {
                that._pdfSelect.addItem(new sap.ui.core.Item({
                    key: String(i),
                    text: f.name + (f.ext ? "." + f.ext : "")
                }));
            });

            this._pdfSelect.setSelectedKey("0");
            this.presentFile(files[0]);

            this._pdfDialog.open();
        },

        startPdfWatchdog: function () {
            var that = this;
            var TAG = "[PDFDBG:watchdog]";
            if (this._pdfWatchdog) { clearTimeout(this._pdfWatchdog); }
            this._pdfWatchdog = setTimeout(function () {
                if (!that._usingHtml) {
                    console.warn(TAG, "PDFViewer did not load on time -> fallback to HTML iFrame");
                    that.fallbackToHtmlIframe();
                }
            }, 700);
        },

        fallbackToHtmlIframe: function () {
            var TAG = "[PDFDBG:fallbackToHtmlIframe]";
            if (this._usingHtml) return;
            var idx = Number(this._pdfSelect.getSelectedKey());
            var f = this._pdfFiles[idx] || this._pdfFiles[0];
            console.log(TAG, "switching to HTML iFrame for", f && f.name);
            if (!this._html) {
                this._html = new sap.ui.core.HTML({ content: this.buildPdfIframeHtml(f.data || f.url) });
            } else {
                this._html.setContent(this.buildPdfIframeHtml(f.data || f.url));
            }
            this._stack.removeAllItems();
            this._stack.addItem(this._html);
            this._usingHtml = true;
            if (this._pdfWatchdog) { clearTimeout(this._pdfWatchdog); this._pdfWatchdog = null; }
        },

        cleanupPdfPreview: function () {
            var TAG = "[PDFDBG:cleanupPdfPreview]";
            if (this._pdfFiles && this._pdfFiles.length) {
                console.log(TAG, "revoke", this._pdfFiles.length, "blob URLs");
                this._pdfFiles.forEach(function (f, idx) {
                    try { if (f.url) { URL.revokeObjectURL(f.url); console.log(TAG, "revoked", idx, f.name); } }
                    catch (e) { console.warn(TAG, "revoke error:", e); }
                });
            }
            this._pdfFiles = [];
        },

        getSelectedContexts: function () {
            const api = this.base?.getExtensionAPI?.();
            if (api && api.getSelectedContexts) {
                const c = api.getSelectedContexts();
                if (c?.length) return c;
            }

            const view = this.base.getView();
            const candidateIds = [
                "zincontainer::ZC_IN_CONTAINERList--fe::table::ZC_IN_CONTAINER::LineItem"
            ];

            for (const id of candidateIds) {
                const table = view.byId(id);
                if (table && table.getSelectedContexts) {
                    const c = table.getSelectedContexts();
                    if (c?.length) return c;
                }
            }
            return [];
        }

    });
});