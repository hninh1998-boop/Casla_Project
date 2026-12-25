@EndUserText.label: 'Custom Entity - Commercial Invoice'
@ObjectModel.query.implementedBy: 'ABAP:ZCL_CE_CI'
@Metadata.allowExtensions: true
define root custom entity zce_ci
{
  key ProFormaInvoice     : vbeln; // I_BillingDocument-BillingDocument
  key Item                : posnr; // I_BillingDocumentItem-BillingDocumentItem

      // I_BillingDocument
      DateCI              : fkdat; // BillingDocumentDate
      PortOfLoading       : abap.char(70); // IncotermsLocation1
      PriceTerm           : abap.char(35); // IncotermsClassification + IncotermsTransferLocation
      SalesOrganization   : vkorg; // SalesOrganization
      Customer            : kunrg; // PayerParty

      // I_BillingDocumentItem
      Material            : matnr; // Material
      @Semantics.quantity.unitOfMeasure: 'BillingQuantityUnit'
      Quantity            : fkimg; // BillingQuantity
      BillingQuantityUnit : vrkme; // BillingQuantityUnit
      TransactionCurrency : waerk; // TransactionCurrency
      @Semantics.amount.currencyCode: 'TransactionCurrency'
      Amount              : abap.curr(15,2); // NetAmount

      // I_SalesDocument
      PO                  : bstkd; // PurchaseOrderByCustomer

      // I_ProductBasicTextTP_2
      AZTID               : abap.string; // ProductLongText

      // Long text DO - I_OutboundDeliveryTP (BA 25/12/2026), có điền tay thì lấy giá trị điền
      VesselName          : abap.string; // Z038
      ContainerNo         : abap.string; // Z006
      ETD                 : abap.string; // Z062
      PortOfDestination   : abap.string; // Z060

      // Get by logic
      ToCI                : abap.string; // I_BusinessPartner
      LOT                 : abap.string; // I_ClfnCharacteristic - I_ClfnObjectCharcValue
      @Semantics.amount.currencyCode: 'TransactionCurrency'
      UnitPrice           : abap.curr(15,2); // Amount / Quantity

      // Fix data
      CountryOfOrigin     : abap.char(20); // VIETNAM

      // Điền text (Invoice, MB/L, HB/L) - bảng ztb_ci_text, nút Cập nhật thông tin in
      Invoice             : abap.string;
      MBL                 : abap.string;
      HBL                 : abap.string;
      ETA                 : abap.string; // Long text DO Z067, có điền tay thì lấy giá trị điền
      HTSCode             : abap.string; // FS v9: HS code theo app Khai báo mô tả hàng hóa
      QuartzSlabs         : abap.string;
      Bank                : abap.char(20); // FS v9: ngân hàng user chọn ở popup in

      // Logic cho tem in - để ở cuối ALV
      AddCI               : abap.string; // Address BP
      TelCI               : abap.string; // Telephone BP

      // Logic cho tem in Packing List - để ở cuối ALV
      // I_ClfnCharacteristic - I_ClfnObjectCharcValue --> CharcValue
      SizeL               : abap.string; // Z_CHIEU_DAI
      SizeW               : abap.string; // Z_CHIEU_RONG
      SizeH               : abap.string; // Z_DO_DAY_2

      // Packing List - N.W / G.W (KGS) theo từng batch
      NetWeight           : abap.dec(15,3);
      GrossWeight         : abap.dec(15,3);

      // Packing List / màn hình chi tiết: dòng batch thuộc billing item nào, batch nào
      BillingItem         : posnr;
      Batch               : abap.char(10);
}
