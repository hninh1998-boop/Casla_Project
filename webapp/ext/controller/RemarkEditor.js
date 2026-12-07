sap.ui.define([
    "sap/m/VBox",
    "sap/m/HBox",
    "sap/m/Input",
    "sap/m/Button",
    "sap/m/FlexItemData"
], function (VBox, HBox, Input, Button, FlexItemData) {
    "use strict";

    // Remark ô 8 (FS v0.03): mỗi ô nhập là 1 dòng in trên form, nút "+" thêm dòng, nút "×" xóa dòng.
    // Backend lưu các dòng nối bằng xuống dòng (ZTB_CO_TEXT-REMARK, tối đa 1000 ký tự).
    var MAX_LENGTH = 1000;

    return {
        MAX_LENGTH: MAX_LENGTH,

        // Tách giá trị lưu trong DB thành các dòng
        split: function (sValue) {
            return (sValue || "").replace(/\r/g, "").split("\n").filter(function (s) { return s.trim(); });
        },

        create: function () {
            var oRows = new VBox({ width: "100%" });
            var sPlaceholder = "";

            var fnAddRow = function (sText) {
                var oRow;
                var oInput = new Input({
                    width: "100%",
                    value: sText || "",
                    placeholder: oRows.getItems().length === 0 ? sPlaceholder : "",
                    layoutData: new FlexItemData({ growFactor: 1 })
                });
                var oRemove = new Button({
                    icon: "sap-icon://decline",
                    type: "Transparent",
                    tooltip: "Xóa dòng",
                    press: function () {
                        oRows.removeItem(oRow);
                        oRow.destroy();
                        if (!oRows.getItems().length) { fnAddRow(""); }
                    }
                });
                oRow = new HBox({ width: "100%", alignItems: "Center", items: [oInput, oRemove] });
                oRows.addItem(oRow);
                return oInput;
            };

            var oAdd = new Button({
                text: "Thêm dòng",
                icon: "sap-icon://add",
                type: "Transparent",
                press: function () {
                    // Ô mới chỉ focus được sau khi render (focus ngay thì phím cách lại bấm tiếp nút này)
                    var oInput = fnAddRow("");
                    setTimeout(function () { oInput.focus(); }, 0);
                }
            });

            var oEditor = {
                control: new VBox({ width: "100%", items: [oRows, oAdd] }),

                // aLines: các dòng hiện sẵn; sHint: placeholder của dòng đầu (vd. giá trị đang có)
                setLines: function (aLines, sHint) {
                    sPlaceholder = sHint || "";
                    oRows.destroyItems();
                    (aLines && aLines.length ? aLines : [""]).forEach(function (sLine) { fnAddRow(sLine); });
                },

                // Các dòng đã nhập (bỏ dòng trống)
                getLines: function () {
                    return oRows.getItems().map(function (oRow) {
                        return oRow.getItems()[0].getValue().trim();
                    }).filter(function (s) { return s; });
                },

                setVisible: function (bVisible) {
                    this.control.setVisible(bVisible);
                    return this;
                }
            };
            oEditor.setLines([]);
            return oEditor;
        }
    };
});
