sap.ui.define([
    "sap/ui/core/mvc/ControllerExtension",
    "sap/fe/templates/ListReport/ExtensionAPI",
    "sap/m/MessageToast",
    "sap/m/BusyDialog"
], function (ControllerExtension, ExtensionAPI, MessageToast, BusyDialog) {
    "use strict";

    const NS = "com.sap.gateway.srvd.zui_in_container.v0001.";
    const ACTION_FQN = NS + "Save(...)"; // Action ABAP bạn đang debug

    return ControllerExtension.extend("zincontainer.ext.controller.ListReportExt", {

        // === Helper: lấy dữ liệu các dòng được chọn ===
        getSelectedFieldArraysUniqueFast: function () {
            const sel = this.base.getExtensionAPI().getSelectedContexts() || [];

            // Set để loại trùng theo từng cột
            const plSet = new Set(), obSet = new Set(), obitSet = new Set(), maSet = new Set(), nmSet = new Set(), tkSet = new Set(),
                qlSet = new Set(), thungSet = new Set(), conSet = new Set(), chiSet = new Set(), sttSet = new Set();
            const PL = [], OB = [], OBIT = [], MA = [], NM = [], TK = [], QL = [], THUNG = [], CON = [], CHI = [], STT = [];

            // hằng số (gán 1 lần; nếu rỗng -> null)
            // let ThuKho = undefined;
            // let QuanLyKho = undefined;
            // let NhaMay = undefined;

            const uniqPush = (set, arr, v) => {
                if (v === null || v === undefined) return;
                const s = String(v).trim();
                if (!s) return;
                if (!set.has(s)) { set.add(s); arr.push(s); }
            };

            for (let i = 0; i < sel.length; i++) {
                const o = sel[i].getObject?.() || {};
                //  if (ThuKho === undefined) {
                //     ThuKho = (o.ThuKho != null && String(o.ThuKho).trim() !== "") ? String(o.ThuKho) : null;
                // }
                // if (QuanLyKho === undefined) {
                //     QuanLyKho = (o.QuanLyKho != null && String(o.QuanLyKho).trim() !== "") ? String(o.QuanLyKho) : null;
                // }
                // if (NhaMay === undefined) {
                //     NhaMay = (o.NhaMay != null && String(o.NhaMay).trim() !== "") ? String(o.NhaMay) : null;
                // }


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
                Plant: PL,       // distinct theo cột
                OutboundDelivery: OB,          // distinct theo cột
                OutboundDeliveryItem: OBIT,
                Matnr: MA,
                ThuKho: TK,   // scalar
                QuanLyKho: QL,
                NhaMay: NM,
                KtThung: THUNG,
                Container: CON,
                SoChi: CHI,
                Stt: STT,
            };
        },

        // === Khi bấm nút CreatePI ===
        ListReportExt: async function () {
            const api = this.base.getExtensionAPI();
            const model = api.getModel();
            const sel = api.getSelectedContexts();

            if (!sel?.length) {
                MessageToast.show("Vui lòng chọn ít nhất 1 dòng.");
                return;
            }

            const busy = new BusyDialog({ text: "Đang lưu dữ liệu" });
            busy.open();

            try {
                // Lấy các key cần gửi
                const A = this.getSelectedFieldArraysUniqueFast(sel);

                // Bind unbound action
                const op = model.bindContext("/ZC_IN_CONTAINER/" + ACTION_FQN);

                // Gửi các parameter tương tự backend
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

                // Gọi action (invoke)
                await op.invoke();

                // Gọi action và lấy kết quả
                // const result = await op.execute();
                // const dataArray = result?.getObject?.() || [];
                // const docnum = dataArray.length ? dataArray[0].docnum : null;

                // if (docnum) {
                //     MessageToast.show(`Đã tạo thành công chứng từ ${docnum}`);
                // } else {
                //     MessageToast.show("Đã tạo thành công chứng từ (chưa nhận được số chứng từ)");
                // }
                MessageToast.show("Lưu thành công.");

            } catch (e) {
                console.error(e);
                sap.m.MessageBox.error(e?.message || "Lưu thất bại.");
            } finally {
                busy.close();
            }
        }
    });
});
