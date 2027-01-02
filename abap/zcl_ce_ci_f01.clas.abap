CLASS zcl_ce_ci_f01 DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    TYPES: BEGIN OF ty_sqm,
             proformainvoice TYPE vbeln,
             item            TYPE posnr,
             sqm             TYPE p LENGTH 16 DECIMALS 3,
           END OF ty_sqm,
           tt_sqm TYPE HASHED TABLE OF ty_sqm WITH UNIQUE KEY proformainvoice item.

    TYPES: tt_header      TYPE STANDARD TABLE OF zce_ci_h WITH EMPTY KEY,
           tt_item        TYPE STANDARD TABLE OF zce_ci_i WITH EMPTY KEY,
           "zcl_ce_ci_top=>tt_key_pdf chưa khai báo key (kiểu generic) → không dùng được cho RETURNING
           tt_invoice_key TYPE STANDARD TABLE OF zcl_ce_ci_top=>ty_key_pdf WITH EMPTY KEY.

    CLASS-METHODS requested
      IMPORTING
        io_request TYPE REF TO if_rap_query_request
      EXPORTING
        et_filters TYPE if_rap_query_filter=>tt_name_range_pairs.

    CLASS-METHODS response
      IMPORTING
        io_request  TYPE REF TO if_rap_query_request
        io_response TYPE REF TO if_rap_query_response
      CHANGING
        ct_result   TYPE zcl_ce_ci_top=>tt_result.

    CLASS-METHODS main
      IMPORTING
        it_filters  TYPE if_rap_query_filter=>tt_name_range_pairs
        it_keys_pdf TYPE zcl_ce_ci_top=>tt_key_pdf OPTIONAL
        "abap_true: lấy các dòng cho bảng Packing List (item), thay cho dòng TAN (header)
        iv_pl_items TYPE abap_bool DEFAULT abap_false
      EXPORTING
        et_result   TYPE zcl_ce_ci_top=>tt_result.

    CLASS-METHODS amount_to_words
      IMPORTING
        iv_amount       TYPE zce_ci-Amount
        iv_currency     TYPE zce_ci-TransactionCurrency
      RETURNING
        VALUE(rv_words) TYPE string.

    "Màn hình ngoài (zce_ci_h): mỗi Pro-forma invoice 1 dòng
    CLASS-METHODS get_headers
      IMPORTING
        it_filters        TYPE if_rap_query_filter=>tt_name_range_pairs
      RETURNING
        VALUE(rt_headers) TYPE tt_header.

    "Màn hình chi tiết (zce_ci_i): các dòng batch của Pro-forma invoice (giống bảng Packing List)
    CLASS-METHODS get_items
      IMPORTING
        ir_proformainvoice TYPE zcl_ce_ci_top=>ry_string
      RETURNING
        VALUE(rt_items)    TYPE tt_item.

    "N.W / G.W chỉ cho điền tay khi ProductGroup khác 320001 (TH2)
    CLASS-METHODS is_weight_auto
      IMPORTING
        iv_material    TYPE matnr
      RETURNING
        VALUE(rv_auto) TYPE abap_bool.

    "Tất cả billing item của các Pro-forma invoice (in PDF / Excel theo invoice)
    CLASS-METHODS get_invoice_keys
      IMPORTING
        ir_proformainvoice TYPE zcl_ce_ci_top=>ry_string
      RETURNING
        VALUE(rt_keys)     TYPE tt_invoice_key.

    "DISCOUNT (ZC03) / CLAIM-CREDIT (ZC01, ZC02, ZC04) / Price Adjustment Credit (ZC05, ZC06 - FS v9)
    "/ OCEAN FREIGHT (ZC07) / INSURANCE (ZC08) của 1 Pro-forma invoice
    CLASS-METHODS get_adjustments
      IMPORTING
        iv_proformainvoice TYPE vbeln
      EXPORTING
        ev_discount        TYPE zce_ci-Amount
        ev_claim           TYPE zce_ci-Amount
        ev_price_adj       TYPE zce_ci-Amount
        ev_freight         TYPE zce_ci-Amount
        ev_insurance       TYPE zce_ci-Amount.

    "FS v9: tên công ty in ở đầu form và chỗ ký (CI + PL)
    CONSTANTS gc_company_name TYPE string VALUE `CASABLANCA VIET NAM ONE MEMBER CO., LTD`.

    "FS v9: gán tham số in cho mọi dòng trước khi in / xuất Excel
    "- 12. (QuartzSlabs), Bank: giá trị user chọn ở popup
    "- 10.HTS CODE: gộp HS code (app Khai báo mô tả hàng hóa) của các dòng cùng Pro-forma invoice, không lặp, cách nhau ", "
    CLASS-METHODS fill_print_params
      IMPORTING
        iv_quartzslabs TYPE string
        iv_bank        TYPE zce_ci-Bank
      CHANGING
        ct_data        TYPE zcl_ce_ci_top=>tt_result.

    "FS v9 sheet "Ngân hàng": các dòng thông tin thanh toán theo ngân hàng (trống / không khớp → BIDV như form cũ)
    CLASS-METHODS get_bank_lines
      IMPORTING
        iv_bank         TYPE zce_ci-Bank
      RETURNING
        VALUE(rt_lines) TYPE string_table.

    "SQM (m2) theo I_ProductUnitsOfMeasure - Packing List
    CLASS-METHODS get_sqm
      IMPORTING
        it_data       TYPE zcl_ce_ci_top=>tt_result
      RETURNING
        VALUE(rt_sqm) TYPE tt_sqm.
  PROTECTED SECTION.
  PRIVATE SECTION.
    CLASS-METHODS get_longtext_result_do
      IMPORTING
        it_longtext_do TYPE zcl_ce_ci_top=>tt_longtext_do
        iv_longtextid  TYPE string
        iv_do          TYPE I_OutboundDelivery-OutboundDelivery
      RETURNING
        VALUE(rv_data) TYPE string.

    "Số → chuỗi, bỏ số 0 thừa sau dấu thập phân (1000.000 → 1000, 12.500 → 12.5)
    CLASS-METHODS format_number
      IMPORTING
        iv_value       TYPE decfloat34
      RETURNING
        VALUE(rv_text) TYPE string.

    CLASS-METHODS three_digits_to_words
      IMPORTING
        iv_number       TYPE i
      RETURNING
        VALUE(rv_words) TYPE string.

    "Khối lượng dạng text của app Quản lý thùng mẫu → số ('10,5' → 10.5); sai dạng số → 0
    CLASS-METHODS text_to_weight
      IMPORTING
        iv_text         TYPE csequence
      RETURNING
        VALUE(rv_value) TYPE decfloat34.
ENDCLASS.



CLASS ZCL_CE_CI_F01 IMPLEMENTATION.


  METHOD main.
    """"""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""
    "1. Build Param
    LOOP AT it_filters INTO  DATA(ls_filter).
      CASE ls_filter-name.
        WHEN 'SALESORGANIZATION'.
          DATA(lr_SalesOrganization) = CORRESPONDING zcl_ce_ci_top=>ry_string( ls_filter-range ).
        WHEN 'DATE'.
          DATA(lr_Date) = CORRESPONDING zcl_ce_ci_top=>ry_string( ls_filter-range ).
        WHEN 'PROFORMAINVOICE'.
          DATA(lr_ProFormaInvoice) = CORRESPONDING zcl_ce_ci_top=>ry_string( ls_filter-range ).
        WHEN 'CUSTOMER'.
          DATA(lr_Customer) = CORRESPONDING zcl_ce_ci_top=>ry_string( ls_filter-range ).
        WHEN 'ITEM'.
          DATA(lr_item) = CORRESPONDING zcl_ce_ci_top=>ry_string( ls_filter-range ).
      ENDCASE.
    ENDLOOP.

    """"""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""
    "2. Build Main Data
    "2.1. Get BP Customer
    SELECT FROM I_BusinessPartner AS a
    INNER JOIN I_BusinessPartnerCustomer AS b
        ON b~BusinessPartner = a~BusinessPartner
    FIELDS
        b~Customer,

        a~BusinessPartnerCategory,
        a~OrganizationBPName2,
        a~OrganizationBPName3,
        a~OrganizationBPName4,
        a~BusinessPartnerFullName
    WHERE
        a~SearchTerm1              LIKE 'AT%'
        AND b~CustomerAccountGroup = 'CUST'
    INTO TABLE @DATA(lt_bp_cust).
    IF lt_bp_cust IS INITIAL.
      RETURN.
    ENDIF.

    SORT lt_bp_cust BY Customer.
    DELETE ADJACENT DUPLICATES FROM lt_bp_cust COMPARING Customer.

    DATA: lr_bp_cust TYPE RANGE OF kunnr.
    LOOP AT lt_bp_cust INTO DATA(ls_bp_cust).
      APPEND INITIAL LINE TO lr_bp_cust ASSIGNING FIELD-SYMBOL(<lfs_bp_cust>).
      <lfs_bp_cust>-sign   = 'I'.
      <lfs_bp_cust>-option = 'EQ'.
      <lfs_bp_cust>-low    = ls_bp_cust-Customer.
    ENDLOOP.

    "2.2. Get keys
    IF it_keys_pdf IS INITIAL.
      SELECT FROM I_BillingDocumentItem AS a
      INNER JOIN I_BillingDocument AS b
          ON b~BillingDocument = a~BillingDocument
      FIELDS
          a~BillingDocument     AS ProFormaInvoice,
          a~BillingDocumentItem AS Item
      WHERE
          b~BillingDocumentType            = 'F8'
          AND b~BillingDocumentIsCancelled IS INITIAL
          AND b~CancelledBillingDocument   IS INITIAL
          AND b~PayerParty                 IN @lr_bp_cust
          AND ( ( a~SalesDocumentItemCategory  = 'TAN' AND a~BillingQuantity <> 0 )
             OR   a~SalesDocumentItemCategory IN ( 'CB99', 'CBLN' ) )
          AND b~SalesOrganization   IN @lr_salesorganization
          AND b~BillingDocumentDate IN @lr_date
          AND b~BillingDocument     IN @lr_proformainvoice
          AND b~PayerParty          IN @lr_customer
          AND a~BillingDocumentItem IN @lr_item
      GROUP BY
          a~BillingDocument,
          a~BillingDocumentItem
      INTO TABLE @DATA(lt_keys_raw).
      IF sy-subrc <> 0.
        RETURN.
      ENDIF.

      DATA(lt_keys) = lt_keys_raw.
    ELSE.
      "In PDF / Excel: lấy các dòng đang chọn
      SELECT FROM I_BillingDocumentItem AS a
      FIELDS
          a~BillingDocument     AS ProFormaInvoice,
          a~BillingDocumentItem AS Item,
          a~SalesDocumentItemCategory AS ItemCategory,
          a~BillingQuantity           AS Quantity
      FOR ALL ENTRIES IN @it_keys_pdf
      WHERE
          a~BillingDocument         = @it_keys_pdf-proformainvoice
          AND a~BillingDocumentItem = @it_keys_pdf-item
      INTO TABLE @DATA(lt_keys_sel).

      "Chỉ lấy item có item category = TAN và BillingQuantity <> 0 (giống danh sách ở 2.2, FS cột 13)
      "(Packing List: mỗi dòng TAN được tách theo batch của delivery ở cuối method - xem iv_pl_items)
      DELETE lt_keys_sel WHERE ItemCategory <> 'TAN' OR Quantity = 0.

      IF lt_keys_sel IS INITIAL.
        RETURN.
      ENDIF.
      lt_keys = CORRESPONDING #( lt_keys_sel ).
      SORT lt_keys BY ProFormaInvoice Item.
    ENDIF.

    "2.3. Get bases
    SELECT FROM @lt_keys AS a
    LEFT JOIN I_BillingDocument AS b
        ON b~BillingDocument = a~proformainvoice
    "FS v9: CompanyCode hiệu lực (ủy thác xuất khẩu) để tìm mô tả hàng hóa - cùng quy tắc báo cáo ECUS
    LEFT JOIN zi_billdoccchieuluc AS c
        ON c~BillingDocument = a~proformainvoice
    FIELDS
        a~proformainvoice,
        a~item,
        b~PayerParty          AS Customer,
        b~BillingDocumentDate AS DateCI,
        b~IncotermsLocation1  AS PortOfLoading,
        b~IncotermsClassification,
        b~IncotermsTransferLocation,
        b~SoldToParty         AS soldtoparty,
        c~CompanyCodeHieuLuc  AS cc_hieuluc
    INTO TABLE @DATA(lt_bases).

    "2.4. Get PO
    SELECT FROM I_BillingDocumentItem AS b
    LEFT JOIN I_SalesDocument AS c
        ON c~SalesDocument = b~SalesDocument
    FIELDS
        b~BillingDocument     AS ProFormaInvoice,
        b~BillingDocumentItem AS Item,

        c~PurchaseOrderByCustomer AS po
    FOR ALL ENTRIES IN @lt_keys
    WHERE
        b~BillingDocument         = @lt_keys-proformainvoice
        AND b~BillingDocumentItem = @lt_keys-item
    INTO TABLE @DATA(lt_po).

    "2.5. Get Material
    "AZT ID: MaterialByCustomer trên Sales order item của billing item
    SELECT FROM I_BillingDocumentItem AS a
    LEFT JOIN I_SalesOrderItem AS b
        ON  b~SalesOrder     = a~SalesDocument
        AND b~SalesOrderItem = a~SalesDocumentItem
    FIELDS
        a~BillingDocument     AS ProFormaInvoice,
        a~BillingDocumentItem AS Item,
        a~Product             AS Material,
        a~SalesDocumentItemCategory AS ItemCategory,
        a~ReferenceSDDocument,
        a~ReferenceSDDocumentItem,
        b~MaterialByCustomer  AS aztid,
        a~BillingQuantityUnit,
        a~BillingQuantity     AS Quantity,
        a~TransactionCurrency,
        a~NetAmount           AS Amount
    FOR ALL ENTRIES IN @lt_keys
    WHERE
        a~BillingDocument         = @lt_keys-proformainvoice
        AND a~BillingDocumentItem = @lt_keys-item
    INTO TABLE @DATA(lt_material).

    "Amount: ConditionAmount của ZPR0, không có ZPR0 thì lấy ZPR2
    SELECT FROM I_BillingDocumentItemPrcgElmnt
    FIELDS
        BillingDocument     AS ProFormaInvoice,
        BillingDocumentItem AS Item,
        ConditionType,
        ConditionAmount
    FOR ALL ENTRIES IN @lt_keys
    WHERE
        BillingDocument         = @lt_keys-proformainvoice
        AND BillingDocumentItem = @lt_keys-item
        AND ConditionType       IN ( 'ZPR0', 'ZPR2' )
    INTO TABLE @DATA(lt_price).

    "2.5b. FS v9 - AZT ID (TH1) / 10.HTS CODE theo app Khai báo mô tả hàng hóa (bảng zrap_desc_goods)
    "Thứ tự tìm theo FS, cùng CompanyCode hiệu lực:
    "  1. khách hàng + Material     2. Material
    "  3. khách hàng + PH           4. PH
    "  Khách hàng = SoldToParty; PH của material = ParentNode (I_ProdUnivHierarchyNodeBasic, PH_SALES_6730)
    "  hiệu lực ngày billing, bỏ số 0 đầu.
    "  17/12/2026: ô PH khai báo khớp khi bằng node của material HOẶC node cấp trên bất kỳ của nó
    "  (VD material thuộc 2010101 → khớp 2010101, 20101, 201, 2), ưu tiên node gần nhất.
    "  Cấp 1, 2: dòng khai báo để trống PH cũng khớp (xét sau các dòng có PH).
    "AZT ID: cấp đầu tiên có Customer Invoice Description; không có → MaterialByCustomer (TH2)
    "HTS CODE: cấp đầu tiên có HS code; không có → để trống
    TYPES: BEGIN OF ty_desc,
             proformainvoice TYPE vbeln,
             item            TYPE posnr,
             aztid           TYPE string,
             hts             TYPE string,
           END OF ty_desc,
           BEGIN OF ty_desc_lvl,
             ph  TYPE string,
             kh  TYPE kunnr,
             mat TYPE matnr,
           END OF ty_desc_lvl,
           BEGIN OF ty_desc_node,
             node   TYPE I_ProdUnivHierarchyNodeBasic-HierarchyNode,
             parent TYPE I_ProdUnivHierarchyNodeBasic-ParentNode,
             vfrom  TYPE I_ProdUnivHierarchyNodeBasic-ProdHierarchyValidityStartDate,
             vto    TYPE I_ProdUnivHierarchyNodeBasic-ProdHierarchyValidityEndDate,
           END OF ty_desc_node.
    DATA: lt_desc       TYPE SORTED TABLE OF ty_desc WITH UNIQUE KEY proformainvoice item,
          lt_desc_lvl   TYPE STANDARD TABLE OF ty_desc_lvl WITH EMPTY KEY,
          lr_desc_cc    TYPE RANGE OF bukrs,
          lt_desc_node  TYPE STANDARD TABLE OF ty_desc_node WITH EMPTY KEY,
          lt_desc_new   TYPE STANDARD TABLE OF ty_desc_node WITH EMPTY KEY,
          lr_desc_node  TYPE RANGE OF ty_desc_node-node,
          lt_desc_chain TYPE STANDARD TABLE OF string WITH EMPTY KEY.

    IF lt_material IS NOT INITIAL.
      SELECT FROM I_ProdUnivHierarchyNodeBasic
      FIELDS
          Product,
          ParentNode,
          ProdHierarchyValidityStartDate,
          ProdHierarchyValidityEndDate
      FOR ALL ENTRIES IN @lt_material
      WHERE
          Product               = @lt_material-Material
          AND ProdUnivHierarchy = 'PH_SALES_6730'
      INTO TABLE @DATA(lt_desc_ph).

      "Các node cấp trên của PH (cây PH_SALES_6730): đọc dần từng cấp, tối đa 10 cấp
      lr_desc_node = VALUE #( FOR ls_desc_p IN lt_desc_ph WHERE ( ParentNode IS NOT INITIAL )
                              ( sign = 'I' option = 'EQ' low = ls_desc_p-ParentNode ) ).
      DO 10 TIMES.
        SORT lr_desc_node BY low.
        DELETE ADJACENT DUPLICATES FROM lr_desc_node COMPARING low.
        IF lr_desc_node IS INITIAL.
          EXIT.
        ENDIF.
        CLEAR lt_desc_new.
        SELECT FROM I_ProdUnivHierarchyNodeBasic
        FIELDS
            HierarchyNode                  AS node,
            ParentNode                     AS parent,
            ProdHierarchyValidityStartDate AS vfrom,
            ProdHierarchyValidityEndDate   AS vto
        WHERE
            ProdUnivHierarchy = 'PH_SALES_6730'
            AND HierarchyNode IN @lr_desc_node
        INTO CORRESPONDING FIELDS OF TABLE @lt_desc_new.
        APPEND LINES OF lt_desc_new TO lt_desc_node.
        lr_desc_node = VALUE #( FOR ls_desc_n IN lt_desc_new WHERE ( parent IS NOT INITIAL )
                                ( sign = 'I' option = 'EQ' low = ls_desc_n-parent ) ).
        LOOP AT lr_desc_node INTO DATA(ls_desc_rn).
          IF line_exists( lt_desc_node[ node = ls_desc_rn-low ] ).
            DELETE lr_desc_node.
          ENDIF.
        ENDLOOP.
      ENDDO.

      lr_desc_cc = VALUE #( FOR ls_cc IN lt_bases WHERE ( cc_hieuluc IS NOT INITIAL )
                            ( sign = 'I' option = 'EQ' low = ls_cc-cc_hieuluc ) ).
      SORT lr_desc_cc BY low.
      DELETE ADJACENT DUPLICATES FROM lr_desc_cc COMPARING low.

      IF lr_desc_cc IS NOT INITIAL.
        SELECT FROM zrap_desc_goods
        FIELDS
            company_code,
            product_hierarchy,
            ship_to_party,
            product,
            customer_description,
            hs_code
        WHERE company_code IN @lr_desc_cc
        INTO TABLE @DATA(lt_desc_cfg).
      ENDIF.

      LOOP AT lt_material INTO DATA(ls_desc_mat).
        READ TABLE lt_bases INTO DATA(ls_desc_base) WITH KEY proformainvoice = ls_desc_mat-ProFormaInvoice
                                                             item            = ls_desc_mat-Item.
        IF sy-subrc <> 0.
          CONTINUE.
        ENDIF.

        "PH của material hiệu lực ngày billing, rồi lần lên các node cấp trên (gần → xa)
        CLEAR lt_desc_chain.
        DATA(lv_desc_node) = VALUE ty_desc_node-node( ).
        LOOP AT lt_desc_ph INTO DATA(ls_desc_ph) WHERE Product                        =  ls_desc_mat-Material
                                                   AND ProdHierarchyValidityStartDate <= ls_desc_base-dateci
                                                   AND ProdHierarchyValidityEndDate   >= ls_desc_base-dateci.
          lv_desc_node = ls_desc_ph-ParentNode.
          EXIT.
        ENDLOOP.
        DO 10 TIMES.
          IF lv_desc_node IS INITIAL.
            EXIT.
          ENDIF.
          DATA(lv_desc_ph) = condense( CONV string( lv_desc_node ) ).
          SHIFT lv_desc_ph LEFT DELETING LEADING '0'.
          IF lv_desc_ph IS NOT INITIAL AND NOT line_exists( lt_desc_chain[ table_line = lv_desc_ph ] ).
            APPEND lv_desc_ph TO lt_desc_chain.
          ENDIF.
          "node cha: ưu tiên dòng hiệu lực ngày billing, không có thì lấy dòng bất kỳ của node
          DATA(lv_desc_up) = VALUE ty_desc_node-parent( ).
          LOOP AT lt_desc_node INTO DATA(ls_desc_node) WHERE node  =  lv_desc_node
                                                         AND vfrom <= ls_desc_base-dateci
                                                         AND vto   >= ls_desc_base-dateci.
            lv_desc_up = ls_desc_node-parent.
            EXIT.
          ENDLOOP.
          IF sy-subrc <> 0.
            READ TABLE lt_desc_node INTO ls_desc_node WITH KEY node = lv_desc_node.
            IF sy-subrc = 0.
              lv_desc_up = ls_desc_node-parent.
            ENDIF.
          ENDIF.
          lv_desc_node = lv_desc_up.
        ENDDO.

        CLEAR lt_desc_lvl.
        "1. khách hàng + Material (PH khai báo: node gần → xa, cuối cùng PH trống)
        LOOP AT lt_desc_chain INTO DATA(lv_desc_c).
          APPEND VALUE #( ph = lv_desc_c kh = ls_desc_base-soldtoparty mat = ls_desc_mat-Material ) TO lt_desc_lvl.
        ENDLOOP.
        APPEND VALUE #( ph = `` kh = ls_desc_base-soldtoparty mat = ls_desc_mat-Material ) TO lt_desc_lvl.
        "2. Material (khách hàng trống)
        LOOP AT lt_desc_chain INTO lv_desc_c.
          APPEND VALUE #( ph = lv_desc_c kh = `` mat = ls_desc_mat-Material ) TO lt_desc_lvl.
        ENDLOOP.
        APPEND VALUE #( ph = `` kh = `` mat = ls_desc_mat-Material ) TO lt_desc_lvl.
        "3. khách hàng + PH (Material trống)
        LOOP AT lt_desc_chain INTO lv_desc_c.
          APPEND VALUE #( ph = lv_desc_c kh = ls_desc_base-soldtoparty mat = `` ) TO lt_desc_lvl.
        ENDLOOP.
        "4. PH (khách hàng, Material trống)
        LOOP AT lt_desc_chain INTO lv_desc_c.
          APPEND VALUE #( ph = lv_desc_c kh = `` mat = `` ) TO lt_desc_lvl.
        ENDLOOP.

        DATA(ls_desc) = VALUE ty_desc( proformainvoice = ls_desc_mat-ProFormaInvoice
                                       item            = ls_desc_mat-Item ).
        LOOP AT lt_desc_lvl INTO DATA(ls_desc_lvl).
          LOOP AT lt_desc_cfg INTO DATA(ls_desc_cfg) WHERE company_code      = ls_desc_base-cc_hieuluc
                                                       AND product_hierarchy = ls_desc_lvl-ph
                                                       AND ship_to_party     = ls_desc_lvl-kh
                                                       AND product           = ls_desc_lvl-mat.
            IF ls_desc-aztid IS INITIAL AND ls_desc_cfg-customer_description IS NOT INITIAL.
              ls_desc-aztid = ls_desc_cfg-customer_description.
            ENDIF.
            IF ls_desc-hts IS INITIAL AND ls_desc_cfg-hs_code IS NOT INITIAL.
              ls_desc-hts = ls_desc_cfg-hs_code.
            ENDIF.
          ENDLOOP.
          IF ls_desc-aztid IS NOT INITIAL AND ls_desc-hts IS NOT INITIAL.
            EXIT.
          ENDIF.
        ENDLOOP.
        INSERT ls_desc INTO TABLE lt_desc.
      ENDLOOP.
    ENDIF.

    "2.6. Get LOT
    IF lt_material IS NOT INITIAL.
      "(2) - Tìm Batch cho LOT
      TYPES: BEGIN OF ty_lot_batch,
               proformainvoice TYPE vbeln,
               item            TYPE posnr,
               material        TYPE matnr,
               batch           TYPE I_BillingDocumentItem-Batch,
               delivery        TYPE vbeln,                                      "delivery của batch
               do_item         TYPE posnr,                                      "item delivery của batch
               qty             TYPE I_OutboundDeliveryItem-ActualDeliveryQuantity,
               lot             TYPE string,                                     "lot của riêng batch này
             END OF ty_lot_batch.
      DATA lt_batch TYPE STANDARD TABLE OF ty_lot_batch WITH EMPTY KEY.

      "- Dòng TAN: batch lấy từ delivery (I_OutboundDeliveryItem)
      "  + Item delivery tương ứng (DeliveryDocumentItemCategory = TAN) có batch → lấy batch đó
      "  + Item delivery TAN không có batch (tách batch) → lấy batch của các item con
      "    (HigherLvlItmOfBatSpltItm = item delivery tương ứng, item con là CB99 nên không lọc TAN)
      DATA(lt_tan) = lt_material.
      DELETE lt_tan WHERE ItemCategory <> 'TAN' OR ReferenceSDDocument IS INITIAL.

      IF lt_tan IS NOT INITIAL.
        SELECT FROM I_OutboundDeliveryItem
        FIELDS
            OutboundDelivery,
            OutboundDeliveryItem,
            HigherLvlItmOfBatSpltItm,
            DeliveryDocumentItemCategory,
            Batch,
            ActualDeliveryQuantity
        FOR ALL ENTRIES IN @lt_tan
        WHERE
            OutboundDelivery = @lt_tan-ReferenceSDDocument
            AND ( OutboundDeliveryItem     = @lt_tan-ReferenceSDDocumentItem
               OR HigherLvlItmOfBatSpltItm = @lt_tan-ReferenceSDDocumentItem )
        INTO TABLE @DATA(lt_do_item).
        SORT lt_do_item BY OutboundDelivery OutboundDeliveryItem.

        LOOP AT lt_tan INTO DATA(ls_tan).
          READ TABLE lt_do_item INTO DATA(ls_do_item) WITH KEY OutboundDelivery     = ls_tan-ReferenceSDDocument
                                                               OutboundDeliveryItem = ls_tan-ReferenceSDDocumentItem
                                                               BINARY SEARCH.
          IF sy-subrc <> 0 OR ls_do_item-DeliveryDocumentItemCategory <> 'TAN'.
            CONTINUE.
          ENDIF.

          IF ls_do_item-Batch IS NOT INITIAL.
            APPEND VALUE #( proformainvoice = ls_tan-ProFormaInvoice
                            item            = ls_tan-Item
                            material        = ls_tan-Material
                            batch           = ls_do_item-Batch
                            delivery        = ls_tan-ReferenceSDDocument
                            do_item         = ls_do_item-OutboundDeliveryItem
                            qty             = ls_do_item-ActualDeliveryQuantity ) TO lt_batch.
          ELSE.
            LOOP AT lt_do_item INTO ls_do_item WHERE OutboundDelivery         = ls_tan-ReferenceSDDocument
                                                 AND HigherLvlItmOfBatSpltItm = ls_tan-ReferenceSDDocumentItem
                                                 AND Batch                    IS NOT INITIAL.
              APPEND VALUE #( proformainvoice = ls_tan-ProFormaInvoice
                              item            = ls_tan-Item
                              material        = ls_tan-Material
                              batch           = ls_do_item-Batch
                              delivery        = ls_tan-ReferenceSDDocument
                              do_item         = ls_do_item-OutboundDeliveryItem
                              qty             = ls_do_item-ActualDeliveryQuantity ) TO lt_batch.
            ENDLOOP.
          ENDIF.
        ENDLOOP.
      ENDIF.

      "- Dòng khác TAN (chỉ hiện trên ALV): batch của chính billing item đó
      SELECT FROM I_BillingDocumentItem AS a
      FIELDS
        a~BillingDocument     AS ProformaInvoice,
        a~BillingDocumentItem AS Item,
        a~Product             AS Material,
        a~Batch
      FOR ALL ENTRIES IN @lt_keys
      WHERE
        a~BillingDocument               = @lt_keys-proformainvoice
        AND a~BillingDocumentItem       = @lt_keys-item
        AND a~SalesDocumentItemCategory <> 'TAN'
        AND a~Batch                     <> ''
      APPENDING CORRESPONDING FIELDS OF TABLE @lt_batch.
      SORT lt_batch BY proformainvoice item.

      DATA: lr_mch1 TYPE RANGE OF I_ClfnObjectCharcValue-CharcValue,
            lr_mara TYPE RANGE OF I_ClfnObjectCharcValue-CharcValue.
      LOOP AT lt_batch INTO DATA(ls_batch).
        "Build MCH1 - Material + Batch
        IF ls_batch-batch IS NOT INITIAL.
          APPEND INITIAL LINE TO lr_mch1 ASSIGNING FIELD-SYMBOL(<lfs_mch1>).
          <lfs_mch1>-sign   = 'I'.
          <lfs_mch1>-option = 'EQ'.
          <lfs_mch1>-low    = |{ ls_batch-material WIDTH = 40 ALIGN = LEFT }{ ls_batch-batch }|.
        ENDIF.
        "Build MARA - Material
        APPEND INITIAL LINE TO lr_mara ASSIGNING FIELD-SYMBOL(<lfs_mara>).
        <lfs_mara>-sign   = 'I'.
        <lfs_mara>-option = 'EQ'.
        <lfs_mara>-low    = ls_batch-material.
      ENDLOOP.

      "Không có batch nào thì bỏ qua, tránh select với range rỗng (lấy toàn bộ dữ liệu)
      IF lr_mch1 IS NOT INITIAL.
      "(1) Tìm charc Value - MCH1
      SELECT FROM I_ClfnObjectCharcValue AS a
      INNER JOIN I_ClfnCharacteristic AS b
          ON b~CharcInternalID     = a~CharcInternalID
          AND b~TimeIntervalNumber = a~TimeIntervalNumber
      FIELDS
          a~ClfnObjectID,
          a~CharcValue
      WHERE
          b~Characteristic      = 'Z_SHADE_1'
          AND a~ClassType       = '023'
          AND a~ClfnObjectID    IN @lr_mch1
          AND a~ClfnObjectTable = 'MCH1'
      INTO TABLE @DATA(lt_mch1).

      "(3) Tìm charc Value - MARA
      SELECT FROM I_ClfnObjectCharcValue AS a
      INNER JOIN I_ClfnCharacteristic AS b
          ON b~CharcInternalID     = a~CharcInternalID
          AND b~TimeIntervalNumber = a~TimeIntervalNumber
      FIELDS
          a~ClfnObjectID,
          a~CharcValue
      WHERE
          b~Characteristic      = 'Z_CHE_DO_MAI'
          AND a~ClassType       = '001'
          AND a~ClfnObjectID IN @lr_mara
          AND a~ClfnObjectTable = 'MARA'
      INTO TABLE @DATA(lt_mara).
      ENDIF.
    ENDIF.

    "2.6b. Thông tin in user tự điền (nút Cập nhật thông tin in) - ztb_ci_text
    "(16/12/2026: lọc bằng range số invoice thay cho FOR ALL ENTRIES - cột string không dùng được với FAE, kết quả như cũ)
    DATA lr_ci_text_inv TYPE RANGE OF vbeln.
    lr_ci_text_inv = VALUE #( FOR ls_ci_key IN lt_keys ( sign = 'I' option = 'EQ' low = ls_ci_key-proformainvoice ) ).
    SORT lr_ci_text_inv BY low.
    DELETE ADJACENT DUPLICATES FROM lr_ci_text_inv COMPARING low.

    SELECT FROM zi_ci_text
    FIELDS
        ProFormaInvoice,
        Item,
        InvoiceNo,
        MBL,
        HBL,
        ETA,
        VesselName,
        ETD,
        ContainerNo,
        PortOfDestination
    WHERE
        ProFormaInvoice IN @lr_ci_text_inv
        AND Item        = '000000'         "thông tin cấp header, lưu ở dòng item = 000000
    INTO TABLE @DATA(lt_ci_text).

    "2.6c. Số Commercial Invoice bên app Integration ECUS (popup Header Change) - zecus_hdr, chỉ có sau khi bấm Save bên ECUS
    SELECT FROM zecus_hdr
    FIELDS
        billingdocument   AS ProFormaInvoice,
        commercialinvoice AS InvoiceNo
    WHERE
        billingdocument       IN @lr_ci_text_inv
        AND commercialinvoice <> ''
    INTO TABLE @DATA(lt_ecus_inv).

    "2.8. Long text DO - I_OutboundDeliveryTP
    "(1) - Lấy dữ liệu DO
    SELECT FROM I_BillingDocumentItem AS a
    INNER JOIN I_OutboundDelivery AS b
        ON b~OutboundDelivery = a~ReferenceSDDocument
    FIELDS
        a~BillingDocument     AS ProformaInvoice,
        a~BillingDocumentItem AS Item,
        b~OutboundDelivery AS do
    FOR ALL ENTRIES IN @lt_keys
    WHERE
        a~ReferenceSDDocumentCategory = 'J'
        AND a~BillingDocument         = @lt_keys-proformainvoice
        AND a~BillingDocumentItem     = @lt_keys-item
    INTO TABLE @DATA(lt_do).

    "(2) - lấy longtext DO qua I_OutboundDeliveryTP
    READ ENTITIES OF I_OutboundDeliveryTP FORWARDING PRIVILEGED
    ENTITY OutboundDelivery
    BY \_Text
    ALL FIELDS WITH VALUE #( FOR do IN lt_do ( OutboundDelivery = do-do ) )
    RESULT DATA(lt_longtext_do)
    FAILED DATA(ls_failed_do)
    REPORTED DATA(ls_reported_do).

    "2.9. Get Address + Telephone
    SELECT FROM i_businesspartner
    FIELDS
        BusinessPartner AS customer,
        \_CurrentDefaultAddress-AddressID
    WHERE BusinessPartner IN @lr_bp_cust
    INTO TABLE @DATA(lt_addressid).
    IF sy-subrc = 0.
      "(1) - Address
      SELECT FROM i_address_2 WITH PRIVILEGED ACCESS
      LEFT JOIN I_CountryText
          ON I_CountryText~Language = @sy-langu
          AND I_CountryText~Country = i_address_2~Country
      FIELDS
          i_address_2~AddressID,
          i_address_2~streetname        AS Street1,
          i_address_2~streetprefixname1 AS Street2,
          i_address_2~streetprefixname2 AS Street3,
          i_address_2~streetsuffixname1 AS Street4,
          i_address_2~CityName          AS City,
          i_address_2~Country,
          I_CountryText~CountryShortName AS CountryForeignName
      FOR ALL ENTRIES IN @lt_addressid
      WHERE AddressID = @lt_addressid-addressid
      INTO TABLE @DATA(lt_address).

      "(2) - Telephone
      SELECT FROM I_AddressPhoneNumber_2 WITH PRIVILEGED ACCESS
      FIELDS
          AddressID,
          PhoneAreaCodeSubscriberNumber AS Telephone,
          PhoneExtensionNumber
      FOR ALL ENTRIES IN @lt_addressid
      WHERE
          AddressID           = @lt_addressid-addressid
          AND AddressPersonID IS INITIAL
      INTO TABLE @DATA(lt_tel).
    ENDIF.

    "2.10. Get Size L W H (Packing List)
    "TH1: I_ProductUnitsOfMeasure - UnitSpecificProductLength / Width / Height
    "TH2: TH1 trống → classification MARA (Z_CHIEU_DAI / Z_CHIEU_RONG / Z_DO_DAY_2)
    IF lt_material IS NOT INITIAL.
      SELECT FROM I_ProductUnitsOfMeasure
      FIELDS
          Product,
          AlternativeUnit,
          UnitSpecificProductLength,
          UnitSpecificProductWidth,
          UnitSpecificProductHeight
      FOR ALL ENTRIES IN @lt_material
      WHERE
          Product = @lt_material-Material
      INTO TABLE @DATA(lt_size_uom).

      DATA lr_size_mat TYPE RANGE OF I_ClfnObjectCharcValue-ClfnObjectID.
      lr_size_mat = VALUE #( FOR ls_mat IN lt_material ( sign = 'I' option = 'EQ' low = ls_mat-Material ) ).
      SORT lr_size_mat BY low.
      DELETE ADJACENT DUPLICATES FROM lr_size_mat COMPARING low.

      SELECT FROM I_ClfnObjectCharcValue AS a
      INNER JOIN I_ClfnCharacteristic AS b
          ON b~CharcInternalID     = a~CharcInternalID
          AND b~TimeIntervalNumber = a~TimeIntervalNumber
      FIELDS
          a~ClfnObjectID,
          b~Characteristic,
          a~CharcValue
      WHERE
          b~Characteristic      IN ( 'Z_CHIEU_DAI', 'Z_CHIEU_RONG', 'Z_DO_DAY_2' )
          AND a~ClassType       = '001'
          AND a~ClfnObjectID IN @lr_size_mat
          AND a~ClfnObjectTable = 'MARA'
      INTO TABLE @DATA(lt_size_lwh).
    ENDIF.

    """"""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""
    "3. Build Result Data
    LOOP AT lt_keys INTO DATA(ls_key).
      APPEND INITIAL LINE TO et_result ASSIGNING FIELD-SYMBOL(<lfs_result>).
      "Key fields
      <lfs_result>-ProFormaInvoice = ls_key-proformainvoice.
      <lfs_result>-Item            = ls_key-item.

      READ TABLE lt_bases INTO DATA(ls_base) WITH KEY proformainvoice = ls_key-proformainvoice
                                                      item            = ls_key-item.
      IF sy-subrc = 0.
        "Base fields
        <lfs_result>-DateCI            = ls_base-dateci.
        <lfs_result>-Customer          = ls_base-customer.
        <lfs_result>-PortOfLoading     = ls_base-portofloading.
        <lfs_result>-PriceTerm         = |{ ls_base-IncotermsClassification } |
                                         && ls_base-IncotermsTransferLocation.

        READ TABLE lt_bp_cust INTO ls_bp_cust WITH KEY Customer = ls_base-customer.
        IF sy-subrc = 0.
          "ToCI field
          <lfs_result>-ToCI = COND #( WHEN ls_bp_cust-BusinessPartnerCategory = '2' THEN ls_bp_cust-OrganizationBPName2
                                                                                         && ls_bp_cust-OrganizationBPName3
                                                                                         && ls_bp_cust-OrganizationBPName4
                                      WHEN ls_bp_cust-BusinessPartnerCategory = '1' THEN ls_bp_cust-BusinessPartnerFullName ).

          READ TABLE lt_addressid INTO DATA(ls_addressid) WITH KEY customer = ls_base-customer.
          IF sy-subrc = 0.
            "Address field
            READ TABLE lt_address INTO DATA(ls_address) WITH KEY AddressID = ls_addressid-addressid.
            IF sy-subrc = 0.
              DATA(lt_parts) = VALUE string_table( ( CONV string( ls_address-street1 ) )
                                                   ( CONV string( ls_address-street2 ) )
                                                   ( CONV string( ls_address-street3 ) )
                                                   ( CONV string( ls_address-street4 ) )
                                                   ( CONV string( ls_address-city ) )
                                                   ( CONV string( ls_address-countryforeignname ) ) ).
              DELETE lt_parts WHERE TABLE_line IS INITIAL.
              <lfs_result>-AddCI = concat_lines_of( table = lt_parts
                                                    sep   = `, ` ).
            ENDIF.
            "Tel field
            READ TABLE lt_tel INTO DATA(ls_tel) WITH KEY AddressID = ls_addressid-addressid.
            IF sy-subrc = 0.
              <lfs_result>-TelCI = COND #( WHEN ls_tel-PhoneExtensionNumber IS NOT INITIAL
                                           THEN |{ ls_tel-telephone }-{ ls_tel-PhoneExtensionNumber }|
                                           ELSE ls_tel-telephone ).
            ENDIF.
          ENDIF.
        ENDIF.
      ENDIF.

      "PO field
      READ TABLE lt_po INTO DATA(ls_po) WITH KEY proformainvoice = ls_key-proformainvoice
                                                 item            = ls_key-item.
      IF sy-subrc = 0.
        <lfs_result>-po = ls_po-po.
      ENDIF.

      "Material field
      READ TABLE lt_material INTO DATA(ls_material) WITH KEY proformainvoice = ls_key-proformainvoice
                                                             item            = ls_key-item.
      IF sy-subrc = 0.
        <lfs_result>-Material            = ls_material-material.
        "FS v9: AZT ID - TH1 Customer Invoice Description (Khai báo mô tả hàng hóa), TH2 MaterialByCustomer
        "       HTS CODE - HS code (Khai báo mô tả hàng hóa)
        READ TABLE lt_desc INTO DATA(ls_desc_res) WITH TABLE KEY proformainvoice = ls_key-proformainvoice
                                                                 item            = ls_key-item.
        IF sy-subrc <> 0.
          CLEAR ls_desc_res.
        ENDIF.
        <lfs_result>-aztid               = COND #( WHEN ls_desc_res-aztid IS NOT INITIAL
                                                   THEN ls_desc_res-aztid
                                                   ELSE ls_material-aztid ).
        <lfs_result>-HTSCode             = ls_desc_res-hts.
        <lfs_result>-BillingQuantityUnit = ls_material-BillingQuantityUnit.
        <lfs_result>-Quantity            = ls_material-quantity.
        <lfs_result>-TransactionCurrency = ls_material-TransactionCurrency.
        "Amount: ConditionAmount của ZPR0, không có thì ZPR2
        READ TABLE lt_price INTO DATA(ls_price) WITH KEY proformainvoice = ls_key-proformainvoice
                                                         item            = ls_key-item
                                                         ConditionType   = 'ZPR0'.
        IF sy-subrc <> 0.
          READ TABLE lt_price INTO ls_price WITH KEY proformainvoice = ls_key-proformainvoice
                                                     item            = ls_key-item
                                                     ConditionType   = 'ZPR2'.
        ENDIF.
        <lfs_result>-Amount    = COND #( WHEN sy-subrc = 0 THEN ls_price-ConditionAmount ).
        "Unit price = Amount / Quantity
        <lfs_result>-UnitPrice = COND #( WHEN <lfs_result>-Quantity IS NOT INITIAL
                                         THEN <lfs_result>-Amount / <lfs_result>-Quantity ).
        CLEAR ls_price.
        "Size L W H - TH1: kích thước trên UoM của material
        "Ưu tiên dòng đơn vị bán; dòng đó không có kích thước thì lấy dòng UoM đầu tiên có kích thước
        READ TABLE lt_size_uom INTO DATA(ls_size_uom) WITH KEY Product         = ls_material-material
                                                               AlternativeUnit = ls_material-BillingQuantityUnit.
        IF sy-subrc <> 0
           OR (     ls_size_uom-UnitSpecificProductLength IS INITIAL
                AND ls_size_uom-UnitSpecificProductWidth  IS INITIAL
                AND ls_size_uom-UnitSpecificProductHeight IS INITIAL ).
          CLEAR ls_size_uom.
          LOOP AT lt_size_uom INTO DATA(ls_size_uom_any) WHERE Product = ls_material-material.
            IF    ls_size_uom_any-UnitSpecificProductLength IS NOT INITIAL
               OR ls_size_uom_any-UnitSpecificProductWidth  IS NOT INITIAL
               OR ls_size_uom_any-UnitSpecificProductHeight IS NOT INITIAL.
              ls_size_uom = ls_size_uom_any.
              EXIT.
            ENDIF.
          ENDLOOP.
        ENDIF.

        IF ls_size_uom-UnitSpecificProductLength IS NOT INITIAL.
          <lfs_result>-SizeL = format_number( CONV #( ls_size_uom-UnitSpecificProductLength ) ).
        ELSE.
          "TH2: classification
          READ TABLE lt_size_lwh INTO DATA(ls_size) WITH KEY ClfnObjectID   = ls_material-material
                                                             Characteristic = 'Z_CHIEU_DAI'.
          IF sy-subrc = 0.
            <lfs_result>-SizeL = ls_size-CharcValue.
          ENDIF.
        ENDIF.

        IF ls_size_uom-UnitSpecificProductWidth IS NOT INITIAL.
          <lfs_result>-SizeW = format_number( CONV #( ls_size_uom-UnitSpecificProductWidth ) ).
        ELSE.
          READ TABLE lt_size_lwh INTO ls_size WITH KEY ClfnObjectID   = ls_material-material
                                                       Characteristic = 'Z_CHIEU_RONG'.
          IF sy-subrc = 0.
            <lfs_result>-SizeW = ls_size-CharcValue.
          ENDIF.
        ENDIF.

        IF ls_size_uom-UnitSpecificProductHeight IS NOT INITIAL.
          <lfs_result>-SizeH = format_number( CONV #( ls_size_uom-UnitSpecificProductHeight ) ).
        ELSE.
          READ TABLE lt_size_lwh INTO ls_size WITH KEY ClfnObjectID   = ls_material-material
                                                       Characteristic = 'Z_DO_DAY_2'.
          IF sy-subrc = 0.
            <lfs_result>-SizeH = ls_size-CharcValue.
          ENDIF.
        ENDIF.
        CLEAR ls_size_uom.
      ENDIF.

      "LOT field - mỗi lot = D_(1)_(2)(3), mỗi lot 1 dòng, không lặp
      "Batch của từng dòng đã xác định ở bước 2.6 (TAN: theo delivery, khác TAN: batch của chính dòng)
      DATA lt_lot TYPE STANDARD TABLE OF string WITH EMPTY KEY.
      CLEAR lt_lot.

      LOOP AT lt_batch INTO ls_batch WHERE proformainvoice = ls_key-proformainvoice
                                       AND item            = ls_key-item.
        DATA(lv_batch_tabix) = sy-tabix.
        "(2) - Batch (cắt 6 ký tự đầu của batch: đang là định dạng yymmdd --> chuyển sang định dạng mmddyyyy)
        DATA(lv_batch_raw) = ls_batch-Batch+0(6). "định dạng yymmdd
        IF lv_batch_raw <> '000000' AND lv_batch_raw CO '0123456789'.
          "Chuyển sang định dạng mmddyyyy
          DATA(lv_batch_date) = |{ lv_batch_raw+2(2) }{ lv_batch_raw+4(2) }20{ lv_batch_raw+0(2) }|.
        ENDIF.

        "(1) - MCH1 - CharcValue (Z_SHADE_1 theo Material + Batch)
        DATA(lv_batch_value) = |{ ls_batch-material WIDTH = 40 ALIGN = LEFT }{ ls_batch-batch }|.

        READ TABLE lt_mch1 INTO DATA(ls_mch1) WITH KEY ClfnObjectID = lv_batch_value.
        IF sy-subrc = 0.
          DATA(lv_mch1) = ls_mch1-CharcValue.
        ENDIF.

        "(3) - MARA - CharcValue (Z_CHE_DO_MAI theo Material)
        READ TABLE lt_mara INTO DATA(ls_mara) WITH KEY ClfnObjectID = ls_batch-material.
        IF sy-subrc = 0.
          DATA(lv_mara) = ls_mara-CharcValue.
        ENDIF.

        IF lv_batch_date IS NOT INITIAL AND lv_mch1 IS NOT INITIAL AND lv_mara IS NOT INITIAL.
          DATA(lv_lot) = |D_{ lv_mch1 }_{ lv_batch_date }{ lv_mara }|.
          lt_batch[ lv_batch_tabix ]-lot = lv_lot. "Packing List: lot của riêng batch
          IF NOT line_exists( lt_lot[ table_line = lv_lot ] ).
            APPEND lv_lot TO lt_lot.
          ENDIF.
        ENDIF.

        CLEAR: lv_batch_raw,
               lv_batch_date,
               lv_batch_value,
               lv_mch1,
               lv_mara,
               lv_lot.
      ENDLOOP.

      <lfs_result>-lot = concat_lines_of( table = lt_lot
                                          sep   = cl_abap_char_utilities=>newline ).

      "Longtext DO Field
      READ TABLE lt_do INTO DATA(ls_do) WITH KEY proformainvoice = ls_key-proformainvoice
                                                 item            = ls_key-item.
      IF sy-subrc = 0.
        "BA 25/12/2026: các mục 3, 4, 5, 6, 8 của REMARKS lấy long text header của OD, OD trống thì để trống
        "Vessel's Name - Z038
        <lfs_result>-VesselName = get_longtext_result_do( it_longtext_do = lt_longtext_do
                                                          iv_do          = ls_do-do
                                                          iv_longtextid  = 'Z038' ).
        "ETD - Z062 (Estimated Of Delivery)
        <lfs_result>-etd = get_longtext_result_do( it_longtext_do = lt_longtext_do
                                                   iv_do          = ls_do-do
                                                   iv_longtextid  = 'Z062' ).
        "ETA - Z067
        <lfs_result>-eta = get_longtext_result_do( it_longtext_do = lt_longtext_do
                                                   iv_do          = ls_do-do
                                                   iv_longtextid  = 'Z067' ).
        "Container No - Z006
        <lfs_result>-ContainerNo = get_longtext_result_do( it_longtext_do = lt_longtext_do
                                                           iv_do          = ls_do-do
                                                           iv_longtextid  = 'Z006' ).
        "Port of destination - Z060 (cảng đến)
        <lfs_result>-PortOfDestination = get_longtext_result_do( it_longtext_do = lt_longtext_do
                                                                 iv_do          = ls_do-do
                                                                 iv_longtextid  = 'Z060' ).

      ENDIF.
      CLEAR ls_do.

      "Country of Origin - Fix Text VIETNAM
      <lfs_result>-CountryOfOrigin = 'VIETNAM'.

      "Invoice# - BA 25/12/2026: lấy số Commercial Invoice bên app Integration ECUS
      READ TABLE lt_ecus_inv INTO DATA(ls_ecus_inv) WITH KEY ProFormaInvoice = ls_key-proformainvoice.
      IF sy-subrc = 0.
        <lfs_result>-Invoice = condense( CONV string( ls_ecus_inv-InvoiceNo ) ).
      ENDIF.
      CLEAR ls_ecus_inv.

      "Thông tin user tự điền (FS ghi "Điền text"): MB/L, HB/L - cấp header,
      "mọi dòng của Pro-forma invoice dùng chung
      READ TABLE lt_ci_text INTO DATA(ls_ci_text) WITH KEY ProFormaInvoice = ls_key-proformainvoice.
      IF sy-subrc = 0.
        "Invoice#: có điền tay thì lấy giá trị điền, không thì giữ số bên ECUS
        IF ls_ci_text-InvoiceNo IS NOT INITIAL.
          <lfs_result>-Invoice = ls_ci_text-InvoiceNo.
        ENDIF.
        <lfs_result>-MBL     = ls_ci_text-MBL.
        <lfs_result>-HBL     = ls_ci_text-HBL.
        "Vessel Name / ETD / ETA / Container No / Port of destination: có điền tay thì lấy giá trị điền, không thì giữ long text
        IF ls_ci_text-VesselName IS NOT INITIAL.
          <lfs_result>-VesselName = ls_ci_text-VesselName.
        ENDIF.
        IF ls_ci_text-ETD IS NOT INITIAL.
          <lfs_result>-ETD = ls_ci_text-ETD.
        ENDIF.
        IF ls_ci_text-ETA IS NOT INITIAL.
          <lfs_result>-ETA = ls_ci_text-ETA.
        ENDIF.
        IF ls_ci_text-ContainerNo IS NOT INITIAL.
          <lfs_result>-ContainerNo = ls_ci_text-ContainerNo.
        ENDIF.
        IF ls_ci_text-PortOfDestination IS NOT INITIAL.
          <lfs_result>-PortOfDestination = ls_ci_text-PortOfDestination.
        ENDIF.
      ENDIF.
      CLEAR ls_ci_text.
    ENDLOOP.

    """"""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""""
    "3. Bảng Packing List: mỗi batch của delivery là 1 dòng (FS: 17 SQM, 18 PCS, 21 LOT)
    "- Dòng TAN có batch          → 1 dòng
    "- Dòng TAN đã tách batch     → mỗi item con (HigherLvlItmOfBatSpltItm) 1 dòng
    "PCS = ActualDeliveryQuantity của item delivery, LOT = lot của riêng batch đó
    "Item của dòng tách ra chỉ là số thứ tự nội bộ trong invoice (không hiện lên form)
    IF iv_pl_items = abap_true.
      DATA: lt_pl_rows    TYPE zcl_ce_ci_top=>tt_result,
            lv_pl_seq     TYPE posnr,
            lv_pl_invoice TYPE vbeln,
            lv_nw         TYPE decfloat34.

      "N.W / G.W (KGS) - chỉ tính khi ProductGroup = 320001, còn lại để trống cho user điền tay
      "- N.W = tổng CharcFromNumericValue của Z_KHOI_LUONG_2 trên batch (class type 023, MCH1)
      "- G.W = N.W + trọng lượng phương tiện đóng hàng
      "        (delivery → I_DeliveryDocument-YY1_PTDHHEADER_DLH = mã → ZR_TLPTDH-Ptdh → TrongLuong)
      "- ProductGroup khác 320001: N.W / G.W user điền tay trên màn hình chi tiết (ztb_ci_item)
      IF et_result IS NOT INITIAL.
        SELECT FROM I_Product
        FIELDS Product, ProductGroup
        FOR ALL ENTRIES IN @et_result
        WHERE Product = @et_result-Material
        INTO TABLE @DATA(lt_prod_grp).
      ENDIF.

      IF lr_mch1 IS NOT INITIAL.
        SELECT FROM I_ClfnObjectCharcValue AS a
        INNER JOIN I_ClfnCharacteristic AS b
            ON b~CharcInternalID     = a~CharcInternalID
            AND b~TimeIntervalNumber = a~TimeIntervalNumber
        FIELDS
            a~ClfnObjectID,
            a~CharcFromNumericValue
        WHERE
            b~Characteristic      = 'Z_KHOI_LUONG_2'
            AND a~ClassType       = '023'
            AND a~ClfnObjectTable = 'MCH1'
            AND a~ClfnObjectID    IN @lr_mch1
        INTO TABLE @DATA(lt_kl).
      ENDIF.

      "N.W / G.W user điền tay trên màn hình chi tiết (ztb_ci_item) - có giá trị thì ưu tiên
      SELECT FROM zi_ci_item
      FIELDS ProFormaInvoice, BillingItem, Batch, NetWeight, GrossWeight
      FOR ALL ENTRIES IN @lt_keys
      WHERE ProFormaInvoice = @lt_keys-proformainvoice
        AND BillingItem     = @lt_keys-item
      INTO TABLE @DATA(lt_item_text).

      "FS v9 - N.W / G.W TH2 (ProductGroup khác 320001): app Quản lý thùng mẫu (ztb_custom_hu)
      "- Dòng thùng mẫu: Delivery = delivery của billing item, Mã hàng = Material, chưa xóa (del_flag trống)
      "- N.W = cột Net weight (khoi_luong), G.W = cột Gross weight; dạng text → số, sai dạng số thì bỏ qua
      "- Dòng thùng mẫu có batch → cộng vào dòng Packing List cùng batch
      "  Dòng thùng mẫu không có batch → cộng vào dòng Packing List đầu tiên của delivery + material
      "  (1 billing item tách nhiều batch thì không cộng lặp)
      "- Giá trị user điền tay (ztb_ci_item, khác 0) vẫn được ưu tiên → không mất dữ liệu đã nhập
      TYPES: BEGIN OF ty_hu_sum,
               delivery TYPE vbeln_vl,
               material TYPE matnr,
               batch    TYPE charg_d,
               nw       TYPE decfloat34,
               gw       TYPE decfloat34,
             END OF ty_hu_sum,
             BEGIN OF ty_hu_used,
               delivery TYPE vbeln_vl,
               material TYPE matnr,
             END OF ty_hu_used.
      DATA: lt_hu_sum  TYPE SORTED TABLE OF ty_hu_sum WITH UNIQUE KEY delivery material batch,
            lt_hu_used TYPE SORTED TABLE OF ty_hu_used WITH UNIQUE KEY delivery material,
            lr_hu_dlv  TYPE RANGE OF vbeln_vl,
            lv_hu_nw   TYPE decfloat34,
            lv_hu_gw   TYPE decfloat34.

      lr_hu_dlv = VALUE #( FOR ls_hu_mat IN lt_material WHERE ( ReferenceSDDocument IS NOT INITIAL )
                           ( sign = 'I' option = 'EQ' low = ls_hu_mat-ReferenceSDDocument ) ).
      SORT lr_hu_dlv BY low.
      DELETE ADJACENT DUPLICATES FROM lr_hu_dlv COMPARING low.

      IF lr_hu_dlv IS NOT INITIAL.
        SELECT FROM ztb_custom_hu
        FIELDS delivery, material, batch, khoi_luong, gross_weight
        WHERE delivery IN @lr_hu_dlv
          AND del_flag = ''
        INTO TABLE @DATA(lt_hu).

        LOOP AT lt_hu INTO DATA(ls_hu).
          READ TABLE lt_hu_sum ASSIGNING FIELD-SYMBOL(<lfs_hu_sum>)
               WITH TABLE KEY delivery = ls_hu-delivery material = ls_hu-material batch = ls_hu-batch.
          IF sy-subrc <> 0.
            INSERT VALUE #( delivery = ls_hu-delivery material = ls_hu-material batch = ls_hu-batch )
                   INTO TABLE lt_hu_sum ASSIGNING <lfs_hu_sum>.
          ENDIF.
          <lfs_hu_sum>-nw += text_to_weight( ls_hu-khoi_luong ).
          <lfs_hu_sum>-gw += text_to_weight( ls_hu-gross_weight ).
        ENDLOOP.
      ENDIF.

      DATA(lt_pl_dlv) = lt_batch.
      DELETE lt_pl_dlv WHERE delivery IS INITIAL.
      SORT lt_pl_dlv BY delivery.
      DELETE ADJACENT DUPLICATES FROM lt_pl_dlv COMPARING delivery.
      TYPES: BEGIN OF ty_ptdh,
               deliverydocument TYPE vbeln,
               trong_luong       TYPE decfloat34,
             END OF ty_ptdh.
      DATA lt_ptdh TYPE STANDARD TABLE OF ty_ptdh WITH EMPTY KEY.

      IF lt_pl_dlv IS NOT INITIAL.
        "Mã phương tiện đóng hàng trên header delivery
        SELECT FROM I_DeliveryDocument
        FIELDS DeliveryDocument, YY1_PTDHHEADER_DLH
        FOR ALL ENTRIES IN @lt_pl_dlv
        WHERE DeliveryDocument = @lt_pl_dlv-delivery
        INTO TABLE @DATA(lt_dlv_ptdh).

        "Bảng khai báo trọng lượng phương tiện (ít dòng) - so mã sau khi bỏ số 0 đứng đầu
        SELECT FROM zr_tlptdh
        FIELDS Ptdh, TrongLuong
        INTO TABLE @DATA(lt_tlptdh).

        LOOP AT lt_dlv_ptdh INTO DATA(ls_dlv_ptdh) WHERE YY1_PTDHHEADER_DLH IS NOT INITIAL.
          DATA(lv_ptdh_dlv) = condense( CONV string( ls_dlv_ptdh-YY1_PTDHHEADER_DLH ) ).
          SHIFT lv_ptdh_dlv LEFT DELETING LEADING '0'.
          LOOP AT lt_tlptdh INTO DATA(ls_tlptdh).
            DATA(lv_ptdh_tab) = condense( CONV string( ls_tlptdh-Ptdh ) ).
            SHIFT lv_ptdh_tab LEFT DELETING LEADING '0'.
            IF lv_ptdh_tab = lv_ptdh_dlv.
              APPEND VALUE #( deliverydocument = ls_dlv_ptdh-DeliveryDocument
                              trong_luong       = ls_tlptdh-TrongLuong ) TO lt_ptdh.
              EXIT.
            ENDIF.
          ENDLOOP.
        ENDLOOP.
      ENDIF.

      LOOP AT et_result INTO DATA(ls_res).
        "Đánh số lại từ 1 cho mỗi invoice
        IF ls_res-ProFormaInvoice <> lv_pl_invoice.
          lv_pl_invoice = ls_res-ProFormaInvoice.
          CLEAR lv_pl_seq.
        ENDIF.

        DATA(lv_split) = abap_false.
        LOOP AT lt_batch INTO DATA(ls_pl_batch) WHERE proformainvoice = ls_res-ProFormaInvoice
                                                  AND item            = ls_res-Item
                                                  AND do_item         IS NOT INITIAL.
          lv_split = abap_true.
          lv_pl_seq += 1.
          DATA(ls_pl_row)      = ls_res.
          ls_pl_row-Item        = lv_pl_seq.
          ls_pl_row-BillingItem = ls_res-Item.
          ls_pl_row-Batch       = ls_pl_batch-batch.
          ls_pl_row-Quantity    = ls_pl_batch-qty.
          ls_pl_row-Amount      = ls_res-UnitPrice * ls_pl_batch-qty.
          ls_pl_row-LOT         = ls_pl_batch-lot.

          "N.W / G.W - TH1: ProductGroup = 320001 (TH2: để trống, điền tay)
          IF line_exists( lt_prod_grp[ Product = ls_res-Material ProductGroup = '320001' ] ).
            CLEAR lv_nw.
            DATA(lv_kl_object) = |{ ls_pl_batch-material WIDTH = 40 ALIGN = LEFT }{ ls_pl_batch-batch }|.
            LOOP AT lt_kl INTO DATA(ls_kl) WHERE ClfnObjectID = lv_kl_object.
              lv_nw += ls_kl-CharcFromNumericValue.
            ENDLOOP.
            IF lv_nw IS NOT INITIAL.
              ls_pl_row-NetWeight = lv_nw.
              READ TABLE lt_ptdh INTO DATA(ls_ptdh) WITH KEY DeliveryDocument = ls_pl_batch-delivery.
              ls_pl_row-GrossWeight = lv_nw + COND decfloat34( WHEN sy-subrc = 0 THEN ls_ptdh-trong_luong ).
            ENDIF.

          "TH2 (ProductGroup khác 320001): giá trị user điền tay trên màn hình chi tiết,
          "chưa điền (hoặc = 0) → lấy theo app Quản lý thùng mẫu (FS v9)
          ELSE.
            READ TABLE lt_item_text INTO DATA(ls_item_text) WITH KEY ProFormaInvoice = ls_res-ProFormaInvoice
                                                                     BillingItem     = ls_res-Item
                                                                     Batch           = ls_pl_batch-batch.
            IF sy-subrc = 0 AND ( ls_item_text-NetWeight IS NOT INITIAL OR ls_item_text-GrossWeight IS NOT INITIAL ).
              ls_pl_row-NetWeight   = ls_item_text-NetWeight.
              ls_pl_row-GrossWeight = ls_item_text-GrossWeight.
            ELSE.
              CLEAR: lv_hu_nw, lv_hu_gw.
              "Dòng thùng mẫu cùng batch
              IF ls_pl_batch-batch IS NOT INITIAL.
                READ TABLE lt_hu_sum INTO DATA(ls_hu_sum) WITH TABLE KEY delivery = ls_pl_batch-delivery
                                                                         material = ls_pl_batch-material
                                                                         batch    = ls_pl_batch-batch.
                IF sy-subrc = 0.
                  lv_hu_nw = ls_hu_sum-nw.
                  lv_hu_gw = ls_hu_sum-gw.
                ENDIF.
              ENDIF.
              "Dòng thùng mẫu không batch: chỉ cộng vào dòng đầu tiên của delivery + material
              IF NOT line_exists( lt_hu_used[ delivery = ls_pl_batch-delivery material = ls_pl_batch-material ] ).
                INSERT VALUE #( delivery = ls_pl_batch-delivery material = ls_pl_batch-material ) INTO TABLE lt_hu_used.
                READ TABLE lt_hu_sum INTO ls_hu_sum WITH TABLE KEY delivery = ls_pl_batch-delivery
                                                                   material = ls_pl_batch-material
                                                                   batch    = ''.
                IF sy-subrc = 0.
                  lv_hu_nw += ls_hu_sum-nw.
                  lv_hu_gw += ls_hu_sum-gw.
                ENDIF.
              ENDIF.
              ls_pl_row-NetWeight   = lv_hu_nw.
              ls_pl_row-GrossWeight = lv_hu_gw.
            ENDIF.
          ENDIF.

          APPEND ls_pl_row TO lt_pl_rows.
        ENDLOOP.

        IF lv_split = abap_false.
          lv_pl_seq += 1.
          ls_pl_row             = ls_res.
          ls_pl_row-Item        = lv_pl_seq.
          ls_pl_row-BillingItem = ls_res-Item.
          READ TABLE lt_item_text INTO ls_item_text WITH KEY ProFormaInvoice = ls_res-ProFormaInvoice
                                                             BillingItem     = ls_res-Item
                                                             Batch           = ''.
          DATA(lv_manual_found) = xsdbool( sy-subrc = 0 ).
          "Không có batch thì không tính được N.W tự động (TH1) → chỉ TH2: điền tay, chưa điền thì theo thùng mẫu
          IF NOT line_exists( lt_prod_grp[ Product = ls_res-Material ProductGroup = '320001' ] ).
            IF lv_manual_found = abap_true
               AND ( ls_item_text-NetWeight IS NOT INITIAL OR ls_item_text-GrossWeight IS NOT INITIAL ).
              ls_pl_row-NetWeight   = ls_item_text-NetWeight.
              ls_pl_row-GrossWeight = ls_item_text-GrossWeight.
            ELSE.
              "Thùng mẫu của delivery + material (mọi batch), chỉ cộng 1 lần cho mỗi delivery + material
              READ TABLE lt_material INTO DATA(ls_hu_res_mat) WITH KEY proformainvoice = ls_res-ProFormaInvoice
                                                                       item            = ls_res-Item.
              IF sy-subrc = 0 AND ls_hu_res_mat-ReferenceSDDocument IS NOT INITIAL
                 AND NOT line_exists( lt_hu_used[ delivery = ls_hu_res_mat-ReferenceSDDocument
                                                  material = ls_res-Material ] ).
                INSERT VALUE #( delivery = ls_hu_res_mat-ReferenceSDDocument material = ls_res-Material )
                       INTO TABLE lt_hu_used.
                CLEAR: lv_hu_nw, lv_hu_gw.
                LOOP AT lt_hu_sum INTO ls_hu_sum WHERE delivery = ls_hu_res_mat-ReferenceSDDocument
                                                   AND material = ls_res-Material.
                  lv_hu_nw += ls_hu_sum-nw.
                  lv_hu_gw += ls_hu_sum-gw.
                ENDLOOP.
                ls_pl_row-NetWeight   = lv_hu_nw.
                ls_pl_row-GrossWeight = lv_hu_gw.
              ENDIF.
            ENDIF.
          ENDIF.
          APPEND ls_pl_row TO lt_pl_rows.
        ENDIF.
      ENDLOOP.

      et_result = lt_pl_rows.
    ENDIF.
  ENDMETHOD.


  METHOD requested.
    TRY.
        et_filters = io_request->get_filter( )->get_as_ranges( ).
      CATCH cx_rap_query_filter_no_range.
        "handle exception
    ENDTRY.
  ENDMETHOD.


  METHOD response.
    " ── a. AGGREGATION ──
    TRY.
        DATA(lo_aggregation) = io_request->get_aggregation( ).
        DATA(lt_group_by)    = lo_aggregation->get_grouped_elements( ).    " table of string
        DATA(lt_agg_elems)   = lo_aggregation->get_aggregated_elements( ). " table of ty_aggregation_element
      CATCH cx_rap_query_provider.
    ENDTRY.

    " ── b. RESPONSE ────────────────────────────────
    DATA(lv_total) = lines( ct_result ).

    IF io_request->is_total_numb_of_rec_requested( ).
      io_response->set_total_number_of_records( CONV int8( lv_total ) ).
    ENDIF.
    " ── c. HANDLE SORT ─────────────────────────────────────
    DATA(lt_sort) = io_request->get_sort_elements( ).
    IF lt_sort IS NOT INITIAL.
      DATA lt_sort_order TYPE abap_sortorder_tab.
      LOOP AT lt_sort INTO DATA(ls_sort).
        APPEND VALUE #(
            name       = ls_sort-element_name
            descending = ls_sort-descending
        ) TO lt_sort_order.
      ENDLOOP.
      SORT ct_result BY (lt_sort_order).
    ELSE.
      " Default sort
    ENDIF.


    " ── d. PAGING ──────────────────────────────────────────
    DATA(lv_skip) = io_request->get_paging( )->get_offset( ).
    DATA(lv_top)  = io_request->get_paging( )->get_page_size( ).

    IF lv_top = if_rap_query_paging=>page_size_unlimited.
      lv_top = lv_total.
    ENDIF.

    IF lv_skip > 0.
      DELETE ct_result TO lv_skip.
    ENDIF.

    IF lv_top < lines( ct_result ).
      DELETE ct_result FROM lv_top + 1.
    ENDIF.

    io_response->set_data( ct_result ).
  ENDMETHOD.


  METHOD get_longtext_result_do.
    "Text trên OD lưu bằng tiếng Anh → đọc 'E' trước (không phụ thuộc ngôn ngữ đăng nhập, giống app ECUS),
    "không có thì lấy theo ngôn ngữ đăng nhập
    READ TABLE it_longtext_do INTO DATA(ls_longtext) WITH KEY entity
      COMPONENTS %key-OutboundDelivery = iv_do
                 %key-LongTextID = iv_longtextid
                 %key-Language = 'E'.
    IF sy-subrc <> 0 OR ls_longtext-LongText IS INITIAL.
      CLEAR ls_longtext.
      READ TABLE it_longtext_do INTO ls_longtext WITH KEY entity
        COMPONENTS %key-OutboundDelivery = iv_do
                   %key-LongTextID = iv_longtextid
                   %key-Language = sy-langu.
    ENDIF.
    rv_data = ls_longtext-LongText.
  ENDMETHOD.


  METHOD amount_to_words.
    "VD: 1234.50 USD => ONE THOUSAND TWO HUNDRED THIRTY-FOUR DOLLARS AND FIFTY CENTS
    DATA: lt_scale       TYPE STANDARD TABLE OF string WITH EMPTY KEY,
          lv_abs         TYPE p LENGTH 16 DECIMALS 2,
          lv_integer     TYPE p LENGTH 16 DECIMALS 0,
          lv_cents       TYPE i,
          lv_group       TYPE i,
          lv_index       TYPE i,
          lv_group_words TYPE string.

    lt_scale = VALUE #( ( `` ) ( `THOUSAND` ) ( `MILLION` ) ( `BILLION` ) ( `TRILLION` ) ).

    lv_abs     = abs( iv_amount ).
    lv_integer = trunc( lv_abs ).
    lv_cents   = ( lv_abs - lv_integer ) * 100.

    "Form hiện chỉ dùng USD, tiền tệ khác tạm in mã tiền tệ
    DATA(lv_unit) = COND string( WHEN iv_currency <> 'USD' THEN iv_currency
                                 WHEN lv_integer = 1       THEN `DOLLAR`
                                 ELSE `DOLLARS` ).

    IF lv_integer = 0.
      rv_words = `ZERO`.
    ENDIF.

    "Tách từng nhóm 3 chữ số từ phải sang trái
    WHILE lv_integer > 0.
      lv_index   = lv_index + 1.
      lv_group   = lv_integer MOD 1000.
      lv_integer = lv_integer DIV 1000.
      IF lv_group = 0.
        CONTINUE.
      ENDIF.

      lv_group_words = three_digits_to_words( lv_group ).
      DATA(lv_scale) = lt_scale[ lv_index ].
      IF lv_scale IS NOT INITIAL.
        lv_group_words = |{ lv_group_words } { lv_scale }|.
      ENDIF.
      rv_words = COND #( WHEN rv_words IS INITIAL
                         THEN lv_group_words
                         ELSE |{ lv_group_words } { rv_words }| ).
    ENDWHILE.

    IF iv_amount < 0.
      rv_words = |MINUS { rv_words }|.
    ENDIF.

    rv_words = |{ rv_words } { lv_unit }|.

    IF lv_cents > 0.
      rv_words = |{ rv_words } AND { three_digits_to_words( lv_cents ) } |
              && COND string( WHEN lv_cents = 1 THEN `CENT` ELSE `CENTS` ).
    ENDIF.
  ENDMETHOD.


  METHOD three_digits_to_words.
    DATA: lt_ones       TYPE STANDARD TABLE OF string WITH EMPTY KEY,
          lt_tens       TYPE STANDARD TABLE OF string WITH EMPTY KEY,
          lv_rest_words TYPE string.

    lt_ones = VALUE #( ( `ONE` ) ( `TWO` ) ( `THREE` ) ( `FOUR` ) ( `FIVE` )
                       ( `SIX` ) ( `SEVEN` ) ( `EIGHT` ) ( `NINE` ) ( `TEN` )
                       ( `ELEVEN` ) ( `TWELVE` ) ( `THIRTEEN` ) ( `FOURTEEN` ) ( `FIFTEEN` )
                       ( `SIXTEEN` ) ( `SEVENTEEN` ) ( `EIGHTEEN` ) ( `NINETEEN` ) ).
    lt_tens = VALUE #( ( `TEN` ) ( `TWENTY` ) ( `THIRTY` ) ( `FORTY` ) ( `FIFTY` )
                       ( `SIXTY` ) ( `SEVENTY` ) ( `EIGHTY` ) ( `NINETY` ) ).

    DATA(lv_hundreds) = iv_number DIV 100.
    DATA(lv_rest)     = iv_number MOD 100.

    IF lv_hundreds > 0.
      rv_words = |{ lt_ones[ lv_hundreds ] } HUNDRED|.
    ENDIF.

    IF lv_rest = 0.
      RETURN.
    ENDIF.

    IF lv_rest < 20.
      lv_rest_words = lt_ones[ lv_rest ].
    ELSE.
      DATA(lv_ten) = lv_rest DIV 10.
      DATA(lv_one) = lv_rest MOD 10.
      lv_rest_words = lt_tens[ lv_ten ].
      IF lv_one > 0.
        lv_rest_words = |{ lv_rest_words }-{ lt_ones[ lv_one ] }|.
      ENDIF.
    ENDIF.

    rv_words = COND #( WHEN rv_words IS INITIAL
                       THEN lv_rest_words
                       ELSE |{ rv_words } { lv_rest_words }| ).
  ENDMETHOD.


  METHOD get_adjustments.
    CLEAR: ev_discount, ev_claim, ev_price_adj, ev_freight, ev_insurance.

    "DISCOUNT (as for free sample) - ZC03
    SELECT SUM( ConditionAmount )
      FROM I_BillingDocumentItemPrcgElmnt
      WHERE BillingDocument = @iv_proformainvoice
        AND ConditionType   = 'ZC03'
      INTO @DATA(lv_discount).
    ev_discount = lv_discount.

    "CLAIM/CREDIT - ZC01, ZC02, ZC04 (BA 30/12/2026 thêm ZC04)
    SELECT SUM( ConditionAmount )
      FROM I_BillingDocumentItemPrcgElmnt
      WHERE BillingDocument = @iv_proformainvoice
        AND ConditionType   IN ( 'ZC01', 'ZC02', 'ZC04' )
      INTO @DATA(lv_claim).
    ev_claim = lv_claim.

    "FS v9: Price Adjustment Credit - ZC05, ZC06
    SELECT SUM( ConditionAmount )
      FROM I_BillingDocumentItemPrcgElmnt
      WHERE BillingDocument = @iv_proformainvoice
        AND ConditionType   IN ( 'ZC05', 'ZC06' )
      INTO @DATA(lv_price_adj).
    ev_price_adj = lv_price_adj.

    "BA 30/12/2026: OCEAN FREIGHT - ZC07
    SELECT SUM( ConditionAmount )
      FROM I_BillingDocumentItemPrcgElmnt
      WHERE BillingDocument = @iv_proformainvoice
        AND ConditionType   = 'ZC07'
      INTO @DATA(lv_freight).
    ev_freight = lv_freight.

    "BA 30/12/2026: INSURANCE - ZC08
    SELECT SUM( ConditionAmount )
      FROM I_BillingDocumentItemPrcgElmnt
      WHERE BillingDocument = @iv_proformainvoice
        AND ConditionType   = 'ZC08'
      INTO @DATA(lv_insurance).
    ev_insurance = lv_insurance.
  ENDMETHOD.


  METHOD fill_print_params.
    TYPES: BEGIN OF ty_hts,
             proformainvoice TYPE vbeln,
             text            TYPE string,
           END OF ty_hts.
    DATA: lt_hts       TYPE SORTED TABLE OF ty_hts WITH UNIQUE KEY proformainvoice,
          lt_hts_codes TYPE string_table.

    "10.HTS CODE: mỗi Pro-forma invoice gộp HS code của các dòng, không lặp, theo thứ tự dòng
    LOOP AT ct_data INTO DATA(ls_data) GROUP BY ls_data-ProFormaInvoice INTO DATA(lv_invoice).
      CLEAR lt_hts_codes.
      LOOP AT GROUP lv_invoice INTO DATA(ls_member).
        DATA(lv_code) = condense( ls_member-HTSCode ).
        IF lv_code IS NOT INITIAL AND NOT line_exists( lt_hts_codes[ table_line = lv_code ] ).
          APPEND lv_code TO lt_hts_codes.
        ENDIF.
      ENDLOOP.
      INSERT VALUE #( proformainvoice = lv_invoice
                      text            = concat_lines_of( table = lt_hts_codes sep = `, ` ) ) INTO TABLE lt_hts.
    ENDLOOP.

    LOOP AT ct_data ASSIGNING FIELD-SYMBOL(<lfs_data>).
      <lfs_data>-HTSCode     = VALUE #( lt_hts[ proformainvoice = <lfs_data>-ProFormaInvoice ]-text OPTIONAL ).
      <lfs_data>-QuartzSlabs = iv_quartzslabs.
      <lfs_data>-Bank        = iv_bank.
    ENDLOOP.
  ENDMETHOD.


  METHOD get_bank_lines.
    "Beneficiary / Address giống nhau cho mọi ngân hàng (FS v9 sheet Ngân hàng)
    "Beneficiary Name = tên công ty mới (user xác nhận 16/12/2026), cùng hằng với đầu form / dòng ký tên
    rt_lines = VALUE #( ( |Beneficiary Name: { gc_company_name }| )
                        ( `Address: Lot CN-03 Chau Son Industrial Zone, Chau Son Ward, Ninh Binh Province, Vietnam` ) ).

    DATA(lv_bank) = to_upper( condense( CONV string( iv_bank ) ) ).
    CASE lv_bank.
      WHEN 'VIETTIN' OR 'VIETTINBANK' OR 'VIETINBANK'.
        rt_lines = VALUE #( BASE rt_lines
          ( `Advising Bank: Vietnam Joint Stock Commercial Bank for Industry and Trade - Nam Thang Long Branch, Hanoi` )
          ( `Bank's Address: No. 117A Hoang Quoc Viet Street, Cau Giay District, Hanoi, Vietnam` )
          ( `SWIFT Code: ICBVVNVX140` )
          ( `Account number: 112002632523` ) ).
      WHEN 'MB' OR 'MB BANK' OR 'MBBANK'.
        rt_lines = VALUE #( BASE rt_lines
          ( `Advising Bank: Military Commercial Joint Stock Bank-Tran Duy Hung Branch` )
          ( `Bank's Address: 1st Floor, 17T2 Building, Hoang Dao Thuy Street, Yen Hoa Ward, Hanoi City, Viet Nam` )
          ( `SWIFT Code: MSCBVNVX` )
          ( `Account number: 0051103229999` ) ).
      WHEN 'VIETCOMBANK'.
        rt_lines = VALUE #( BASE rt_lines
          ( `Advising Bank: Joint Stock Commercial Bank for Foreign Trade of Vietnam - Ha Nam Branch` )
          ( `Bank's Address: Le Hoan Road, Phu Ly Ward, Ninh Binh Province, Vietnam` )
          ( `SWIFT Code: BFTVVNVX090` )
          ( `Account number: 0901370286868` ) ).
      WHEN 'AGRIBANK'.
        rt_lines = VALUE #( BASE rt_lines
          ( `Advising Bank: Vietnam Bank for Agriculture and Rural Development (Agribank) - Ha Nam Branch` )
          ( `Bank's Address: No. 52 Tran Phu Street, Phu Ly Ward, Ninh Binh Province, Vietnam` )
          ( `SWIFT Code: VBAAVNVX351` )
          ( `Account number: 2900201013890` ) ).
      WHEN OTHERS. "BIDV (mặc định)
        rt_lines = VALUE #( BASE rt_lines
          ( `Advising Bank: Joint Stock Commercial Bank for Investment and development of Vietnam, Hoang Mai Hanoi branch` )
          ( `Bank's Address: 1st and 2nd Floor, CT4 Ecogreen City Building, `
         && `South West Kim Giang I Urban Area, Thanh Liet Ward, Hanoi City, Vietnam` )
          ( `SWIFT Code: BIDVVNVX` )
          ( `Account number: 1290000056` ) ).
    ENDCASE.
  ENDMETHOD.


  METHOD text_to_weight.
    "Bỏ khoảng trắng, ',' → '.'; chỉ nhận dạng số tối đa 9 số nguyên + 3 số lẻ (giống ZI_EcusThungMauLine)
    DATA(lv_text) = replace( val = condense( val = CONV string( iv_text ) to = `` ) sub = `,` with = `.` occ = 0 ).
    IF lv_text IS NOT INITIAL AND matches( val = lv_text pcre = `^[0-9]{1,9}([.][0-9]{1,3})?$` ).
      rv_value = CONV decfloat34( lv_text ).
    ENDIF.
  ENDMETHOD.


  METHOD get_sqm.
    "1 đơn vị AlternativeUnit = QuantityNumerator / QuantityDenominator đơn vị BaseUnit
    "- AlternativeUnit = M2, BaseUnit <> M2: m2 = Quantity * Denominator / Numerator
    "- BaseUnit = M2, AlternativeUnit = đơn vị bán (PC...): m2 = Quantity * Numerator / Denominator
    IF it_data IS INITIAL.
      RETURN.
    ENDIF.

    SELECT FROM I_Product AS a
    INNER JOIN I_ProductUnitsOfMeasure AS b
        ON b~Product = a~Product
    FIELDS
        a~Product,
        a~BaseUnit,
        b~AlternativeUnit,
        b~QuantityNumerator,
        b~QuantityDenominator
    FOR ALL ENTRIES IN @it_data
    WHERE
        a~Product = @it_data-Material
    INTO TABLE @DATA(lt_uom).

    LOOP AT it_data INTO DATA(ls_data).
      DATA(ls_sqm) = VALUE ty_sqm( proformainvoice = ls_data-ProFormaInvoice
                                   item            = ls_data-Item ).

      READ TABLE lt_uom INTO DATA(ls_uom) WITH KEY Product         = ls_data-Material
                                                   AlternativeUnit = 'M2'.
      IF sy-subrc = 0 AND ls_uom-BaseUnit <> 'M2' AND ls_uom-QuantityNumerator <> 0.
        ls_sqm-sqm = ls_data-Quantity * ls_uom-QuantityDenominator / ls_uom-QuantityNumerator.
      ELSE.
        READ TABLE lt_uom INTO ls_uom WITH KEY Product         = ls_data-Material
                                               BaseUnit        = 'M2'
                                               AlternativeUnit = ls_data-BillingQuantityUnit.
        IF sy-subrc = 0 AND ls_uom-QuantityDenominator <> 0.
          ls_sqm-sqm = ls_data-Quantity * ls_uom-QuantityNumerator / ls_uom-QuantityDenominator.
        ENDIF.
      ENDIF.

      INSERT ls_sqm INTO TABLE rt_sqm.
      CLEAR ls_uom.
    ENDLOOP.
  ENDMETHOD.


  METHOD format_number.
    rv_text = |{ iv_value NUMBER = RAW }|.
    IF rv_text CS '.'.
      SHIFT rv_text RIGHT DELETING TRAILING '0'.
      SHIFT rv_text RIGHT DELETING TRAILING '.'.
      CONDENSE rv_text.
    ENDIF.
  ENDMETHOD.


  METHOD get_headers.
    "Filter Date trên màn hình có tên DATECI, main đọc theo tên DATE
    DATA(lt_filters) = it_filters.
    LOOP AT lt_filters ASSIGNING FIELD-SYMBOL(<lfs_filter>) WHERE name = 'DATECI'.
      <lfs_filter>-name = 'DATE'.
    ENDLOOP.

    main( EXPORTING it_filters = lt_filters
          IMPORTING et_result  = DATA(lt_data) ).

    SORT lt_data BY ProFormaInvoice Item.

    LOOP AT lt_data INTO DATA(ls_data).
      IF line_exists( rt_headers[ ProFormaInvoice = ls_data-ProFormaInvoice ] ).
        CONTINUE.
      ENDIF.
      APPEND VALUE #( ProFormaInvoice   = ls_data-ProFormaInvoice
                      ToCI              = ls_data-ToCI
                      Invoice           = ls_data-Invoice
                      DateCI            = ls_data-DateCI
                      PO                = ls_data-PO
                      MBL               = ls_data-MBL
                      HBL               = ls_data-HBL
                      VesselName        = ls_data-VesselName
                      ETD               = ls_data-ETD
                      ETA               = ls_data-ETA
                      ContainerNo       = ls_data-ContainerNo
                      PortOfLoading     = ls_data-PortOfLoading
                      PortOfDestination = ls_data-PortOfDestination
                      PriceTerm         = ls_data-PriceTerm
                      CountryOfOrigin   = ls_data-CountryOfOrigin
                      SalesOrganization = ls_data-SalesOrganization
                      Customer          = ls_data-Customer ) TO rt_headers.
    ENDLOOP.
  ENDMETHOD.


  METHOD get_items.
    DATA lt_filters TYPE if_rap_query_filter=>tt_name_range_pairs.

    DATA(lt_keys) = get_invoice_keys( ir_proformainvoice ).
    IF lt_keys IS INITIAL.
      RETURN.
    ENDIF.

    lt_filters = VALUE #( ( name = 'PROFORMAINVOICE' range = CORRESPONDING #( ir_proformainvoice ) ) ).

    "Cùng logic bảng Packing List: dòng TAN, tách theo batch của delivery
    main( EXPORTING it_filters  = lt_filters
                    it_keys_pdf = lt_keys
                    iv_pl_items = abap_true
          IMPORTING et_result   = DATA(lt_data) ).

    "ProductGroup 320001 → N.W / G.W tự tính, không cho sửa tay
    IF lt_data IS NOT INITIAL.
      SELECT FROM I_Product
      FIELDS Product
      FOR ALL ENTRIES IN @lt_data
      WHERE Product      = @lt_data-Material
        AND ProductGroup = '320001'
      INTO TABLE @DATA(lt_auto).
    ENDIF.

    LOOP AT lt_data INTO DATA(ls_data).
      APPEND VALUE #( ProFormaInvoice     = ls_data-ProFormaInvoice
                      WeightAuto          = xsdbool( line_exists( lt_auto[ Product = ls_data-Material ] ) )
                      BillingItem         = ls_data-BillingItem
                      Batch               = ls_data-Batch
                      PO                  = ls_data-PO
                      Material            = ls_data-Material
                      AZTID               = ls_data-AZTID
                      VendorID            = '223637'
                      Quantity            = ls_data-Quantity
                      BillingQuantityUnit = ls_data-BillingQuantityUnit
                      NetWeight           = ls_data-NetWeight
                      GrossWeight         = ls_data-GrossWeight
                      SizeL               = ls_data-SizeL
                      SizeW               = ls_data-SizeW
                      SizeH               = ls_data-SizeH
                      LOT                 = ls_data-LOT
                      UnitPrice           = ls_data-UnitPrice
                      Amount              = ls_data-Amount
                      TransactionCurrency = ls_data-TransactionCurrency ) TO rt_items.
    ENDLOOP.
  ENDMETHOD.


  METHOD get_invoice_keys.
    IF ir_proformainvoice IS INITIAL.
      RETURN.
    ENDIF.

    SELECT FROM I_BillingDocumentItem
    FIELDS
        BillingDocument     AS ProFormaInvoice,
        BillingDocumentItem AS Item
    WHERE BillingDocument IN @ir_proformainvoice
    INTO CORRESPONDING FIELDS OF TABLE @rt_keys.
  ENDMETHOD.


  METHOD is_weight_auto.
    SELECT SINGLE FROM I_Product
      FIELDS ProductGroup
      WHERE Product = @iv_material
      INTO @DATA(lv_product_group).
    rv_auto = xsdbool( sy-subrc = 0 AND lv_product_group = '320001' ).
  ENDMETHOD.
ENDCLASS.
