CLASS zcl_thung_implement DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    TYPES tt_data    TYPE STANDARD TABLE OF ztb_d_thung WITH EMPTY KEY.
    TYPES tt_data_od TYPE STANDARD TABLE OF ztb_d_od WITH EMPTY KEY.

    CONSTANTS:
      BEGIN OF hu_status,
        in_stock TYPE c LENGTH 1 VALUE '1', "Tồn kho
        issued   TYPE c LENGTH 1 VALUE '2', "Đã xuất
      END OF hu_status,

      BEGIN OF del_flag,
        none     TYPE c LENGTH 1 VALUE '',  "Đang hiệu lực
        deleted  TYPE c LENGTH 1 VALUE 'X', "Đã xóa
        unpacked TYPE c LENGTH 1 VALUE 'D', "Dỡ thùng
      END OF del_flag,

      " Plant cố định của kho thùng mẫu
      plant TYPE werks_d VALUE '6731',

      BEGIN OF tem,
        yes TYPE c LENGTH 1 VALUE 'C', "Có tem
        no  TYPE c LENGTH 1 VALUE 'K', "Không tem
      END OF tem.

    "! Kiểm tra từng dòng upload và ghi vào ZTB_CUSTOM_HU (qua BO zi_thung_mau).
    "! Lỗi (E): thùng nào có dòng lỗi thì không ghi dòng nào của thùng đó.
    "! Cảnh báo (W, FS v0.02): vẫn ghi; sau khi ghi message = thành công + nội dung cảnh báo.
    "! iv_check_only = true: chỉ kiểm tra và trả message cho từng dòng (dùng ngay lúc upload file),
    "! không ghi dữ liệu. Lúc bấm Ghi dữ liệu thì kiểm tra lại toàn bộ rồi mới ghi.
    CLASS-METHODS post
      IMPORTING iv_check_only TYPE abap_boolean DEFAULT abap_false
      CHANGING  ct_data       TYPE tt_data.

    "! Cập nhật lệnh xuất hàng (OD) cho thùng/pallet: gán OD cho mọi dòng đang sử dụng của thùng trong ZTB_CUSTOM_HU,
    "! thùng đã có OD thì ghi đè, để trống OD thì xóa OD của thùng (FS v0.02).
    "! iv_check_only = true: chỉ kiểm tra (lúc upload), không ghi.
    CLASS-METHODS post_od
      IMPORTING iv_check_only TYPE abap_boolean DEFAULT abap_false
      CHANGING  ct_data       TYPE tt_data_od.

  PROTECTED SECTION.
  PRIVATE SECTION.
    CLASS-METHODS set_error
      IMPORTING iv_message TYPE string
      CHANGING  cs_data    TYPE ztb_d_thung.

    CLASS-METHODS set_warning
      IMPORTING iv_message TYPE string
      CHANGING  cs_data    TYPE ztb_d_thung.

    CLASS-METHODS set_error_od
      IMPORTING iv_message TYPE string
      CHANGING  cs_data    TYPE ztb_d_od.
ENDCLASS.



CLASS zcl_thung_implement IMPLEMENTATION.


  METHOD post.
    " Key nghiệp vụ (FS v0.02): Số thùng + Số SO/SO item + Mã hàng.
    " Batch vẫn là key kỹ thuật của bảng (bảng đã transport): dòng mới để trống, dữ liệu cũ có thể còn Batch.
    " Type: I = thêm mới, M = chỉnh sửa (thay toàn bộ thùng), D = đánh dấu xóa dòng
    TYPES: BEGIN OF ty_key,
             so_thung TYPE ztb_d_thung-so_thung,
             so_khsx  TYPE ztb_d_thung-so_khsx,
             material TYPE ztb_d_thung-material,
             cnt      TYPE i,
           END OF ty_key,

           BEGIN OF ty_thung_kl,
             so_thung     TYPE ztb_d_thung-so_thung,
             khoi_luong   TYPE ztb_d_thung-khoi_luong,
             gross_weight TYPE ztb_d_thung-gross_weight,
           END OF ty_thung_kl,

           BEGIN OF ty_thung_date,
             so_thung      TYPE ztb_d_thung-so_thung,
             ngay_nhap_kho TYPE ztb_d_thung-ngay_nhap_kho,
           END OF ty_thung_date,

           BEGIN OF ty_thung,
             so_thung   TYPE ztb_d_thung-so_thung,
             kl_count   TYPE i,            "Cặp Net / Gross weight khác nhau của thùng trong file
             date_count TYPE i,            "Ngày nhập kho khác nhau của thùng trong file
             exist      TYPE abap_boolean, "Số thùng đã có trong bảng (không xét đánh dấu xóa)
             active     TYPE abap_boolean, "Thùng còn dòng đang sử dụng (chưa xóa / dỡ thùng)
             issued     TYPE abap_boolean, "Thùng có dòng Đã xuất
             has_error  TYPE abap_boolean,
             has_insert TYPE abap_boolean, "Có dòng Type I
             has_modify TYPE abap_boolean, "Có dòng Type M
             has_delete TYPE abap_boolean, "Có dòng Type D
           END OF ty_thung,

           " SO/SO item đúng định dạng trong file (dạng SO/ITEM, đã bỏ số 0 đầu)
           BEGIN OF ty_so,
             so_khsx          TYPE ztb_d_thung-so_khsx,
             sales_order      TYPE I_SalesOrderItem-SalesOrder,
             sales_order_item TYPE I_SalesOrderItem-SalesOrderItem,
           END OF ty_so,

           " Tổng số lượng theo SO/SO item + Mã hàng: trong file (Y) và trong bảng (Z)
           BEGIN OF ty_qty,
             so_khsx  TYPE ztb_d_thung-so_khsx,
             material TYPE ztb_d_thung-material,
             file_qty TYPE ztb_d_thung-quantity,
             db_qty   TYPE ztb_d_thung-quantity,
           END OF ty_qty.

    DATA: lt_key      TYPE HASHED TABLE OF ty_key WITH UNIQUE KEY so_thung so_khsx material,
          lt_del_key  TYPE HASHED TABLE OF ty_key WITH UNIQUE KEY so_thung so_khsx material,
          lt_thung_kl TYPE SORTED TABLE OF ty_thung_kl WITH UNIQUE KEY so_thung khoi_luong gross_weight,
          lt_thung_dt TYPE SORTED TABLE OF ty_thung_date WITH UNIQUE KEY so_thung ngay_nhap_kho,
          lt_thung    TYPE HASHED TABLE OF ty_thung WITH UNIQUE KEY so_thung,
          lt_so       TYPE HASHED TABLE OF ty_so WITH UNIQUE KEY so_khsx,
          lt_qty      TYPE HASHED TABLE OF ty_qty WITH UNIQUE KEY so_khsx material,
          lv_so_txt   TYPE string,
          lv_item_txt TYPE string,
          ls_so       TYPE ty_so.

    DATA: lt_create TYPE TABLE FOR CREATE zi_thung_mau,
          lt_update TYPE TABLE FOR UPDATE zi_thung_mau.

    IF ct_data IS INITIAL.
      RETURN.
    ENDIF.

    " ── 1. Gom key / thùng / SO trong file ────────────────────────
    LOOP AT ct_data ASSIGNING FIELD-SYMBOL(<lfs_data>).
      CLEAR: <lfs_data>-messagetype, <lfs_data>-message.

      READ TABLE lt_key ASSIGNING FIELD-SYMBOL(<lfs_key>)
        WITH TABLE KEY so_thung = <lfs_data>-so_thung
                       so_khsx  = <lfs_data>-so_khsx
                       material = <lfs_data>-material.
      IF sy-subrc = 0.
        <lfs_key>-cnt = <lfs_key>-cnt + 1.
      ELSE.
        INSERT VALUE #( so_thung = <lfs_data>-so_thung
                        so_khsx  = <lfs_data>-so_khsx
                        material = <lfs_data>-material
                        cnt      = 1 ) INTO TABLE lt_key.
      ENDIF.

      READ TABLE lt_thung ASSIGNING FIELD-SYMBOL(<lfs_thung>)
        WITH TABLE KEY so_thung = <lfs_data>-so_thung.
      IF sy-subrc <> 0.
        INSERT VALUE #( so_thung = <lfs_data>-so_thung ) INTO TABLE lt_thung ASSIGNING <lfs_thung>.
      ENDIF.

      CASE <lfs_data>-type.
        WHEN 'I' OR 'M'.
          IF <lfs_data>-type = 'M'.
            <lfs_thung>-has_modify = abap_true.
          ELSE.
            <lfs_thung>-has_insert = abap_true.
          ENDIF.

          " Net / Gross weight: so nguyên text đã bỏ khoảng trắng hai đầu; ô trống cũng tính là một giá trị
          INSERT VALUE #( so_thung     = <lfs_data>-so_thung
                          khoi_luong   = <lfs_data>-khoi_luong
                          gross_weight = <lfs_data>-gross_weight ) INTO TABLE lt_thung_kl.
          IF sy-subrc = 0.
            <lfs_thung>-kl_count = <lfs_thung>-kl_count + 1.
          ENDIF.

          " Một số thùng chỉ có một Ngày nhập kho (ô trống / sai định dạng cũng tính là một giá trị)
          INSERT VALUE #( so_thung      = <lfs_data>-so_thung
                          ngay_nhap_kho = <lfs_data>-ngay_nhap_kho ) INTO TABLE lt_thung_dt.
          IF sy-subrc = 0.
            <lfs_thung>-date_count = <lfs_thung>-date_count + 1.
          ENDIF.

          " SO/SO item đúng định dạng → gom để đọc Sales Order item, cộng số lượng trong file (Y)
          IF matches( val = condense( <lfs_data>-so_khsx ) pcre = '^[0-9]{1,10}/[0-9]{1,6}$' ).
            IF NOT line_exists( lt_so[ so_khsx = <lfs_data>-so_khsx ] ).
              SPLIT condense( <lfs_data>-so_khsx ) AT '/' INTO lv_so_txt lv_item_txt.
              CLEAR ls_so.
              ls_so-so_khsx          = <lfs_data>-so_khsx.
              ls_so-sales_order      = lv_so_txt.
              ls_so-sales_order      = |{ ls_so-sales_order ALPHA = IN }|.
              ls_so-sales_order_item = lv_item_txt.
              INSERT ls_so INTO TABLE lt_so.
            ENDIF.

            READ TABLE lt_qty ASSIGNING FIELD-SYMBOL(<lfs_qty>)
              WITH TABLE KEY so_khsx = <lfs_data>-so_khsx material = <lfs_data>-material.
            IF sy-subrc <> 0.
              INSERT VALUE #( so_khsx  = <lfs_data>-so_khsx
                              material = <lfs_data>-material ) INTO TABLE lt_qty ASSIGNING <lfs_qty>.
            ENDIF.
            <lfs_qty>-file_qty = <lfs_qty>-file_qty + <lfs_data>-quantity.
          ENDIF.

        WHEN 'D'.
          <lfs_thung>-has_delete = abap_true.
          INSERT VALUE #( so_thung = <lfs_data>-so_thung
                          so_khsx  = <lfs_data>-so_khsx
                          material = <lfs_data>-material ) INTO TABLE lt_del_key.
      ENDCASE.
    ENDLOOP.

    " ── 2. Đọc dữ liệu hiện có ────────────────────────────────────
    SELECT FROM ztb_custom_hu
      FIELDS *
      FOR ALL ENTRIES IN @ct_data
      WHERE so_thung = @ct_data-so_thung
      INTO TABLE @DATA(lt_db).

    " Batch trống đứng trước → dòng được ghi đè khi trùng key nghiệp vụ
    SORT lt_db BY so_thung so_khsx material batch.

    LOOP AT lt_db INTO DATA(ls_db).
      READ TABLE lt_thung ASSIGNING <lfs_thung> WITH TABLE KEY so_thung = ls_db-so_thung.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.

      <lfs_thung>-exist = abap_true.

      IF ls_db-del_flag = del_flag-none.
        <lfs_thung>-active = abap_true.
      ENDIF.

      IF ls_db-status = hu_status-issued.
        <lfs_thung>-issued = abap_true.
      ENDIF.
    ENDLOOP.

    " WITH PRIVILEGED ACCESS: hàm này còn được gọi lúc upload (determination on save của ZI_M_THUNG),
    " ở giai đoạn đó RAP cấm kiểm tra quyền DCL ngầm của CDS view → dump BEHAVIOR_ILLEGAL_STATEMENT
    SELECT FROM I_Product WITH PRIVILEGED ACCESS
      FIELDS Product
      FOR ALL ENTRIES IN @ct_data
      WHERE Product = @ct_data-material
      INTO TABLE @DATA(lt_product).

    SELECT FROM I_StorageLocation WITH PRIVILEGED ACCESS
      FIELDS StorageLocation
      FOR ALL ENTRIES IN @ct_data
      WHERE Plant           = @plant
        AND StorageLocation = @ct_data-storage_location
      INTO TABLE @DATA(lt_sloc).

    " Sales Order item, khách hàng (SearchTerm1 của Sold-to) và số lượng đã có trong bảng theo SO/SO item
    IF lt_so IS NOT INITIAL.
      SELECT FROM I_SalesOrderItem WITH PRIVILEGED ACCESS
        FIELDS SalesOrder, SalesOrderItem, Product, OrderQuantity, OrderQuantityUnit, SoldToParty
        FOR ALL ENTRIES IN @lt_so
        WHERE SalesOrder     = @lt_so-sales_order
          AND SalesOrderItem = @lt_so-sales_order_item
        INTO TABLE @DATA(lt_soitem).

      " SearchTerm1 của Sold-to cho cảnh báo khách hàng (bước 3)
      IF lt_soitem IS NOT INITIAL.
        SELECT FROM I_BusinessPartner WITH PRIVILEGED ACCESS
          FIELDS BusinessPartner, SearchTerm1
          FOR ALL ENTRIES IN @lt_soitem
          WHERE BusinessPartner = @lt_soitem-SoldToParty
          INTO TABLE @DATA(lt_bp).
      ENDIF.

      " Z = số lượng trên bảng theo SO/SO item + Mã hàng ở trạng thái Tồn kho, Đã xuất (dòng đang sử dụng),
      " loại trừ thùng có Type M trong file (đã tính ở Y) và dòng đang bị xóa bằng Type D
      SELECT FROM ztb_custom_hu
        FIELDS so_thung, so_khsx, material, quantity
        FOR ALL ENTRIES IN @lt_so
        WHERE so_khsx  = @lt_so-so_khsx
          AND del_flag = @del_flag-none
          AND ( status = @hu_status-in_stock OR status = @hu_status-issued )
        INTO TABLE @DATA(lt_db_so).

      LOOP AT lt_db_so INTO DATA(ls_db_so).
        READ TABLE lt_thung ASSIGNING <lfs_thung> WITH TABLE KEY so_thung = ls_db_so-so_thung.
        IF sy-subrc = 0 AND <lfs_thung>-has_modify = abap_true.
          CONTINUE.
        ENDIF.

        IF line_exists( lt_del_key[ so_thung = ls_db_so-so_thung
                                    so_khsx  = ls_db_so-so_khsx
                                    material = ls_db_so-material ] ).
          CONTINUE.
        ENDIF.

        READ TABLE lt_qty ASSIGNING <lfs_qty>
          WITH TABLE KEY so_khsx = ls_db_so-so_khsx material = ls_db_so-material.
        IF sy-subrc = 0.
          <lfs_qty>-db_qty = <lfs_qty>-db_qty + ls_db_so-quantity.
        ENDIF.
      ENDLOOP.
    ENDIF.

    " ── 3. Kiểm tra từng dòng ─────────────────────────────────────
    LOOP AT ct_data ASSIGNING <lfs_data>.
      " ALPHA = OUT trên field CHAR 40 trả về cả khoảng trắng đệm → condense trước khi ghép message
      DATA(lv_material) = condense( |{ <lfs_data>-material ALPHA = OUT }| ).
      DATA(lv_line)     = |thùng { <lfs_data>-so_thung }, SO/SO item { <lfs_data>-so_khsx }, mã hàng { lv_material }|.

      READ TABLE lt_thung ASSIGNING <lfs_thung> WITH TABLE KEY so_thung = <lfs_data>-so_thung.

      IF <lfs_data>-type <> 'I' AND <lfs_data>-type <> 'M' AND <lfs_data>-type <> 'D'.
        set_error( EXPORTING iv_message = |Type phải là I (thêm mới), M (chỉnh sửa) hoặc D (xóa)|
                   CHANGING  cs_data    = <lfs_data> ).
      ENDIF.

      IF <lfs_data>-so_thung IS INITIAL OR <lfs_data>-material IS INITIAL.
        set_error( EXPORTING iv_message = |Bắt buộc nhập Số thùng (tối đa 9 ký tự) và Mã hàng|
                   CHANGING  cs_data    = <lfs_data> ).
      ENDIF.

      " Trùng key trong file
      READ TABLE lt_key ASSIGNING <lfs_key>
        WITH TABLE KEY so_thung = <lfs_data>-so_thung
                       so_khsx  = <lfs_data>-so_khsx
                       material = <lfs_data>-material.
      IF sy-subrc = 0 AND <lfs_key>-cnt > 1.
        set_error( EXPORTING iv_message = |Trùng dòng trong file: { lv_line }|
                   CHANGING  cs_data    = <lfs_data> ).
      ENDIF.

      " Một thùng trong cùng file chỉ được xóa dòng (D) hoặc thêm / sửa (I, M)
      IF <lfs_thung>-has_delete = abap_true
      AND ( <lfs_thung>-has_insert = abap_true OR <lfs_thung>-has_modify = abap_true ).
        set_error( EXPORTING iv_message = |Thùng { <lfs_data>-so_thung } vừa có dòng D vừa có dòng I / M trong file, tách thành 2 lần upload|
                   CHANGING  cs_data    = <lfs_data> ).
      ENDIF.

      CASE <lfs_data>-type.
        WHEN 'I' OR 'M'.
          " Một số thùng chỉ có một Net weight và một Gross weight
          IF <lfs_thung>-kl_count > 1.
            set_error( EXPORTING iv_message = |Thùng { <lfs_data>-so_thung } có nhiều Net weight / Gross weight khác nhau trong file, 1 thùng chỉ được có 1 giá trị mỗi loại|
                       CHANGING  cs_data    = <lfs_data> ).
          ENDIF.

          " Một số thùng chỉ có một Ngày nhập kho
          IF <lfs_thung>-date_count > 1.
            set_error( EXPORTING iv_message = |Số thùng/Pallet { <lfs_data>-so_thung } đang có nhiều ngày nhập kho, kiểm tra lại|
                       CHANGING  cs_data    = <lfs_data> ).
          ENDIF.

          IF NOT line_exists( lt_product[ Product = <lfs_data>-material ] ).
            set_error( EXPORTING iv_message = |Mã hàng { lv_material } không tồn tại|
                       CHANGING  cs_data    = <lfs_data> ).
          ENDIF.

          IF <lfs_data>-quantity <= 0.
            set_error( EXPORTING iv_message = |Số lượng trống hoặc không hợp lệ|
                       CHANGING  cs_data    = <lfs_data> ).
          ENDIF.

          IF <lfs_data>-ngay_nhap_kho IS INITIAL.
            set_error( EXPORTING iv_message = |Ngày nhập kho trống hoặc sai định dạng DD/MM/YYYY|
                       CHANGING  cs_data    = <lfs_data> ).
          ENDIF.

          IF <lfs_data>-tem <> tem-yes AND <lfs_data>-tem <> tem-no.
            set_error( EXPORTING iv_message = |Tem phải là CÓ TEM hoặc KHÔNG TEM|
                       CHANGING  cs_data    = <lfs_data> ).
          ENDIF.

          IF <lfs_data>-storage_location IS NOT INITIAL
          AND NOT line_exists( lt_sloc[ StorageLocation = <lfs_data>-storage_location ] ).
            set_error( EXPORTING iv_message = |Kho { <lfs_data>-storage_location } không tồn tại ở plant { plant }|
                       CHANGING  cs_data    = <lfs_data> ).
          ENDIF.

          " SO/SO item (FS v0.02): trống → cảnh báo; sai định dạng / không tồn tại / khác mã hàng → lỗi;
          " khách hàng khác SearchTerm1 của Sold-to hoặc tổng số lượng > số lượng SO → cảnh báo
          IF <lfs_data>-so_khsx IS INITIAL.
            set_warning( EXPORTING iv_message = |Chưa điền SO/ SO item|
                         CHANGING  cs_data    = <lfs_data> ).

          ELSEIF NOT line_exists( lt_so[ so_khsx = <lfs_data>-so_khsx ] ).
            set_error( EXPORTING iv_message = |Số SO/SO item { <lfs_data>-so_khsx } sai định dạng, nhập dạng số SO/số item (vd 10001234/10)|
                       CHANGING  cs_data    = <lfs_data> ).

          ELSE.
            ls_so = lt_so[ so_khsx = <lfs_data>-so_khsx ].
            READ TABLE lt_soitem INTO DATA(ls_soitem)
              WITH KEY SalesOrder     = ls_so-sales_order
                       SalesOrderItem = ls_so-sales_order_item.
            DATA(lv_so_found) = xsdbool( sy-subrc = 0 ).

            IF lv_so_found = abap_false.
              CLEAR ls_soitem.
              set_error( EXPORTING iv_message = |Số SO/SO item { <lfs_data>-so_khsx } không tồn tại|
                         CHANGING  cs_data    = <lfs_data> ).

            ELSE.
              " Khách hàng (FS v0.02): cột Khách hàng phải = SearchTerm1 của Sold-to trên SO, khác thì cảnh báo (vẫn ghi)
              READ TABLE lt_bp INTO DATA(ls_bp) WITH KEY BusinessPartner = ls_soitem-SoldToParty.
              DATA(lv_term) = COND string( WHEN sy-subrc = 0 THEN to_upper( condense( ls_bp-SearchTerm1 ) ) ).
              IF lv_term <> to_upper( condense( <lfs_data>-customer ) ).
                set_warning( EXPORTING iv_message = |Khách hàng { <lfs_data>-customer } không khớp với SO/SO item { <lfs_data>-so_khsx } | &&
                                                    |(khách hàng trên SO: { lv_term })|
                             CHANGING  cs_data    = <lfs_data> ).
              ENDIF.
            ENDIF.

            IF lv_so_found = abap_false.
              " SO item không tồn tại: đã báo lỗi ở trên
            ELSEIF ls_soitem-Product <> <lfs_data>-material.
              " 01/12/2026 (người dùng): khác mã hàng chỉ cảnh báo, vẫn cho ghi dữ liệu (FS v0.02 ghi là chặn)
              set_warning( EXPORTING iv_message = |Số SO/SO item { <lfs_data>-so_khsx } không khớp mã hàng { lv_material } | &&
                                                  |(mã hàng trên SO: { condense( |{ ls_soitem-Product ALPHA = OUT }| ) }), kiểm tra lại dữ liệu|
                           CHANGING  cs_data    = <lfs_data> ).

            ELSE.
              READ TABLE lt_qty INTO DATA(ls_qty)
                WITH TABLE KEY so_khsx = <lfs_data>-so_khsx material = <lfs_data>-material.
              IF sy-subrc = 0 AND ls_qty-file_qty + ls_qty-db_qty > ls_soitem-OrderQuantity.
                set_warning( EXPORTING iv_message = |Tổng số lượng trong các thùng ({ ls_qty-file_qty + ls_qty-db_qty }) đang lớn hơn | &&
                                                    |số lượng SO/SO item { <lfs_data>-so_khsx } ({ ls_soitem-OrderQuantity } { ls_soitem-OrderQuantityUnit })|
                             CHANGING  cs_data    = <lfs_data> ).
              ENDIF.
            ENDIF.
          ENDIF.

          " Thùng đã xuất → không cho cập nhật (cả I và M).
          " I: thùng còn ít nhất 1 dòng đang sử dụng → báo thùng đã tồn tại.
          "    Thùng chỉ còn dòng đã xóa / dỡ thùng → dòng trùng key được ghi đè, key mới thì thêm dòng.
          " M: dòng trùng key được ghi đè (reset về Tồn kho, bỏ đánh dấu xóa / dỡ thùng), key mới thì thêm dòng,
          "    dòng đang sử dụng của thùng không còn trong file thì đánh dấu X
          IF <lfs_thung>-issued = abap_true.
            set_error( EXPORTING iv_message = |Thùng { <lfs_data>-so_thung } đã xuất, không cho phép cập nhật ({ lv_line })|
                       CHANGING  cs_data    = <lfs_data> ).
          ELSEIF <lfs_data>-type = 'I' AND <lfs_thung>-active = abap_true.
            set_error( EXPORTING iv_message = |Thùng { <lfs_data>-so_thung } đã tồn tại trong hệ thống ({ lv_line })|
                       CHANGING  cs_data    = <lfs_data> ).
          ELSEIF <lfs_data>-type = 'M' AND <lfs_thung>-exist = abap_false.
            set_error( EXPORTING iv_message = |Thùng { <lfs_data>-so_thung } chưa tồn tại, không thể chỉnh sửa|
                       CHANGING  cs_data    = <lfs_data> ).
          ENDIF.

        WHEN 'D'.
          " D: đánh dấu X cho dòng đang sử dụng có cùng Số thùng + SO/SO item + Mã hàng
          IF <lfs_thung>-issued = abap_true.
            set_error( EXPORTING iv_message = |Thùng { <lfs_data>-so_thung } đã xuất, không cho phép xóa ({ lv_line })|
                       CHANGING  cs_data    = <lfs_data> ).
          ELSEIF NOT line_exists( lt_db[ so_thung = <lfs_data>-so_thung
                                         so_khsx  = <lfs_data>-so_khsx
                                         material = <lfs_data>-material
                                         del_flag = del_flag-none ] ).
            set_error( EXPORTING iv_message = |Không có dòng đang sử dụng để xóa ({ lv_line })|
                       CHANGING  cs_data    = <lfs_data> ).
          ENDIF.
      ENDCASE.

      IF <lfs_data>-messagetype = 'E'.
        <lfs_thung>-has_error = abap_true.
      ENDIF.
    ENDLOOP.

    " Chỉ kiểm tra (lúc upload): dòng hợp lệ thuộc thùng có lỗi cũng báo lỗi, không ghi gì
    IF iv_check_only = abap_true.
      LOOP AT ct_data ASSIGNING <lfs_data> WHERE messagetype <> 'E'.
        READ TABLE lt_thung ASSIGNING <lfs_thung> WITH TABLE KEY so_thung = <lfs_data>-so_thung.
        IF sy-subrc = 0 AND <lfs_thung>-has_error = abap_true.
          set_error( EXPORTING iv_message = |Thùng { <lfs_data>-so_thung } có dòng lỗi nên sẽ không được cập nhật|
                     CHANGING  cs_data    = <lfs_data> ).
        ENDIF.
      ENDLOOP.
      RETURN.
    ENDIF.

    " ── 4. Build dữ liệu ghi - bỏ qua toàn bộ thùng có dòng lỗi ──
    LOOP AT ct_data ASSIGNING <lfs_data>.
      DATA(lv_tabix) = sy-tabix.

      READ TABLE lt_thung ASSIGNING <lfs_thung> WITH TABLE KEY so_thung = <lfs_data>-so_thung.
      IF <lfs_thung>-has_error = abap_true.
        CONTINUE.
      ENDIF.

      IF <lfs_data>-type = 'D'.
        LOOP AT lt_db INTO ls_db WHERE so_thung = <lfs_data>-so_thung
                                   AND so_khsx  = <lfs_data>-so_khsx
                                   AND material = <lfs_data>-material
                                   AND del_flag = del_flag-none.
          APPEND VALUE #( SoThung          = ls_db-so_thung
                          Material         = ls_db-material
                          Batch            = ls_db-batch
                          SoKhsx           = ls_db-so_khsx
                          DelFlag          = del_flag-deleted
                          %control-DelFlag = if_abap_behv=>mk-on ) TO lt_update.
        ENDLOOP.
        CONTINUE.
      ENDIF.

      " I / M: dòng đã có cùng key nghiệp vụ (dữ liệu cũ có thể khác Batch) → ghi đè dòng đầu tiên
      " (Batch trống trước), reset về Tồn kho; các dòng cùng key nghiệp vụ còn đang sử dụng thì đánh dấu X
      DATA(lv_found) = abap_false.
      LOOP AT lt_db INTO ls_db WHERE so_thung = <lfs_data>-so_thung
                                 AND so_khsx  = <lfs_data>-so_khsx
                                 AND material = <lfs_data>-material.
        IF lv_found = abap_false.
          lv_found = abap_true.
          APPEND VALUE #( SoThung         = ls_db-so_thung
                          Material        = ls_db-material
                          Batch           = ls_db-batch
                          SoKhsx          = ls_db-so_khsx
                          Quantity        = <lfs_data>-quantity
                          StorageLocation = <lfs_data>-storage_location
                          Customer        = <lfs_data>-customer
                          NgayNhapKho     = <lfs_data>-ngay_nhap_kho
                          Tem             = <lfs_data>-tem
                          KhoiLuong       = <lfs_data>-khoi_luong
                          GrossWeight     = <lfs_data>-gross_weight
                          TrangThai       = hu_status-in_stock
                          DelFlag         = del_flag-none
                          Uuidfile        = <lfs_data>-uuidfile
                          %control        = VALUE #( Quantity        = if_abap_behv=>mk-on
                                                     StorageLocation = if_abap_behv=>mk-on
                                                     Customer        = if_abap_behv=>mk-on
                                                     NgayNhapKho     = if_abap_behv=>mk-on
                                                     Tem             = if_abap_behv=>mk-on
                                                     KhoiLuong       = if_abap_behv=>mk-on
                                                     GrossWeight     = if_abap_behv=>mk-on
                                                     TrangThai       = if_abap_behv=>mk-on
                                                     DelFlag         = if_abap_behv=>mk-on
                                                     Uuidfile        = if_abap_behv=>mk-on ) ) TO lt_update.
        ELSEIF ls_db-del_flag = del_flag-none.
          APPEND VALUE #( SoThung          = ls_db-so_thung
                          Material         = ls_db-material
                          Batch            = ls_db-batch
                          SoKhsx           = ls_db-so_khsx
                          DelFlag          = del_flag-deleted
                          %control-DelFlag = if_abap_behv=>mk-on ) TO lt_update.
        ENDIF.
      ENDLOOP.

      IF lv_found = abap_false.
        APPEND VALUE #( %cid            = |THUNG_{ lv_tabix }|
                        SoKhsx          = <lfs_data>-so_khsx
                        SoThung         = <lfs_data>-so_thung
                        Material        = <lfs_data>-material
                        Quantity        = <lfs_data>-quantity
                        StorageLocation = <lfs_data>-storage_location
                        Customer        = <lfs_data>-customer
                        NgayNhapKho     = <lfs_data>-ngay_nhap_kho
                        Tem             = <lfs_data>-tem
                        KhoiLuong       = <lfs_data>-khoi_luong
                        GrossWeight     = <lfs_data>-gross_weight
                        TrangThai       = hu_status-in_stock
                        DelFlag         = del_flag-none
                        Uuidfile        = <lfs_data>-uuidfile ) TO lt_create.
      ENDIF.
    ENDLOOP.

    " Type M: dòng đang hiệu lực của thùng mà không còn trong file → đánh dấu X
    LOOP AT lt_thung ASSIGNING <lfs_thung> WHERE has_modify = abap_true AND has_error = abap_false.
      LOOP AT lt_db INTO ls_db WHERE so_thung = <lfs_thung>-so_thung
                                 AND del_flag = del_flag-none.
        IF line_exists( lt_key[ so_thung = ls_db-so_thung
                                so_khsx  = ls_db-so_khsx
                                material = ls_db-material ] ).
          CONTINUE.
        ENDIF.

        APPEND VALUE #( SoThung          = ls_db-so_thung
                        Material         = ls_db-material
                        Batch            = ls_db-batch
                        SoKhsx           = ls_db-so_khsx
                        DelFlag          = del_flag-deleted
                        %control-DelFlag = if_abap_behv=>mk-on ) TO lt_update.
      ENDLOOP.
    ENDLOOP.

    " ── 5. Ghi vào ZTB_CUSTOM_HU qua BO zi_thung_mau ──────────────
    IF lt_create IS NOT INITIAL OR lt_update IS NOT INITIAL.
      MODIFY ENTITIES OF zi_thung_mau
        ENTITY ThungMau
          CREATE FIELDS ( SoKhsx SoThung Material
                          Quantity StorageLocation Customer
                          NgayNhapKho Tem KhoiLuong GrossWeight TrangThai DelFlag Uuidfile )
          WITH lt_create
          UPDATE FROM lt_update
        FAILED   DATA(ls_failed)
        REPORTED DATA(ls_reported).

      LOOP AT ls_failed-thungmau INTO DATA(ls_fail).
        DATA(lv_thung_fail) = ls_fail-SoThung.

        IF ls_fail-%cid IS NOT INITIAL.
          READ TABLE lt_create INTO DATA(ls_create) WITH KEY %cid = ls_fail-%cid.
          IF sy-subrc = 0.
            lv_thung_fail = ls_create-SoThung.
          ENDIF.
        ENDIF.

        READ TABLE lt_thung ASSIGNING <lfs_thung> WITH TABLE KEY so_thung = lv_thung_fail.
        IF sy-subrc = 0.
          <lfs_thung>-has_error = abap_true.
        ENDIF.
      ENDLOOP.
    ENDIF.

    " ── 6. Trả message cho từng dòng ──────────────────────────────
    " Dòng có cảnh báo: đã ghi → S, nội dung cảnh báo giữ lại trong message
    LOOP AT ct_data ASSIGNING <lfs_data>.
      READ TABLE lt_thung ASSIGNING <lfs_thung> WITH TABLE KEY so_thung = <lfs_data>-so_thung.

      IF <lfs_thung>-has_error = abap_true.
        set_error( EXPORTING iv_message = |Thùng { <lfs_data>-so_thung } có dòng lỗi nên không được cập nhật|
                   CHANGING  cs_data    = <lfs_data> ).
      ELSE.
        DATA(lv_ok) = SWITCH string( <lfs_data>-type
                                     WHEN 'I' THEN `Thêm mới thành công`
                                     WHEN 'M' THEN `Chỉnh sửa thành công`
                                     ELSE `Đánh dấu xóa thành công` ).
        <lfs_data>-message     = COND #( WHEN <lfs_data>-messagetype = 'W'
                                         THEN |{ lv_ok } (cảnh báo: { <lfs_data>-message })|
                                         ELSE lv_ok ).
        <lfs_data>-messagetype = 'S'.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD post_od.
    TYPES: BEGIN OF ty_thung_od,
             so_thung TYPE ztb_d_od-so_thung,
             delivery TYPE ztb_d_od-delivery,
           END OF ty_thung_od,

           BEGIN OF ty_thung,
             so_thung  TYPE ztb_d_od-so_thung,
             od_count  TYPE i,            "Số OD khác nhau của thùng trong file (OD trống cũng tính)
             exist     TYPE abap_boolean, "Số thùng đã có trong bảng
             active    TYPE abap_boolean, "Thùng còn dòng đang sử dụng (chưa xóa / dỡ thùng)
             issued    TYPE abap_boolean, "Thùng có dòng Đã xuất
             has_error TYPE abap_boolean,
           END OF ty_thung.

    DATA: lt_thung_od TYPE SORTED TABLE OF ty_thung_od WITH UNIQUE KEY so_thung delivery,
          lt_thung    TYPE HASHED TABLE OF ty_thung WITH UNIQUE KEY so_thung,
          lt_update   TYPE TABLE FOR UPDATE zi_thung_mau.

    IF ct_data IS INITIAL.
      RETURN.
    ENDIF.

    " ── 1. Gom OD theo thùng trong file ───────────────────────────
    LOOP AT ct_data ASSIGNING FIELD-SYMBOL(<lfs_data>).
      CLEAR: <lfs_data>-messagetype, <lfs_data>-message.

      READ TABLE lt_thung ASSIGNING FIELD-SYMBOL(<lfs_thung>)
        WITH TABLE KEY so_thung = <lfs_data>-so_thung.
      IF sy-subrc <> 0.
        INSERT VALUE #( so_thung = <lfs_data>-so_thung ) INTO TABLE lt_thung ASSIGNING <lfs_thung>.
      ENDIF.

      INSERT VALUE #( so_thung = <lfs_data>-so_thung
                      delivery = <lfs_data>-delivery ) INTO TABLE lt_thung_od.
      IF sy-subrc = 0.
        <lfs_thung>-od_count = <lfs_thung>-od_count + 1.
      ENDIF.
    ENDLOOP.

    " ── 2. Đọc dữ liệu hiện có ────────────────────────────────────
    SELECT FROM ztb_custom_hu
      FIELDS so_thung, material, batch, so_khsx, delivery, status, del_flag
      FOR ALL ENTRIES IN @ct_data
      WHERE so_thung = @ct_data-so_thung
      INTO TABLE @DATA(lt_db).

    " Cùng quy tắc với upload thùng mẫu: thùng đã xuất thì không cho cập nhật,
    " chỉ cập nhật các dòng đang sử dụng của thùng
    LOOP AT lt_db INTO DATA(ls_db_flag).
      READ TABLE lt_thung ASSIGNING <lfs_thung> WITH TABLE KEY so_thung = ls_db_flag-so_thung.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.

      <lfs_thung>-exist = abap_true.

      IF ls_db_flag-del_flag = del_flag-none.
        <lfs_thung>-active = abap_true.
      ENDIF.

      IF ls_db_flag-status = hu_status-issued.
        <lfs_thung>-issued = abap_true.
      ENDIF.
    ENDLOOP.

    " WITH PRIVILEGED ACCESS: cũng được gọi lúc upload (determination on save), không được kiểm tra quyền DCL
    SELECT FROM I_OutboundDelivery WITH PRIVILEGED ACCESS
      FIELDS OutboundDelivery
      FOR ALL ENTRIES IN @ct_data
      WHERE OutboundDelivery = @ct_data-delivery
      INTO TABLE @DATA(lt_od).

    " ── 3. Kiểm tra từng dòng ─────────────────────────────────────
    LOOP AT ct_data ASSIGNING <lfs_data>.
      READ TABLE lt_thung ASSIGNING <lfs_thung> WITH TABLE KEY so_thung = <lfs_data>-so_thung.
      DATA(lv_od) = |{ <lfs_data>-delivery ALPHA = OUT }|.

      " FS v0.02: cho phép để trống Lệnh xuất hàng = xóa OD của thùng
      IF <lfs_data>-so_thung IS INITIAL.
        set_error_od( EXPORTING iv_message = |Bắt buộc nhập Số thùng/Pallet (tối đa 9 ký tự)|
                      CHANGING  cs_data    = <lfs_data> ).
      ENDIF.

      " 1 thùng chỉ có 1 lệnh xuất hàng
      IF <lfs_thung>-od_count > 1.
        set_error_od( EXPORTING iv_message = |Thùng { <lfs_data>-so_thung } có nhiều lệnh xuất hàng khác nhau trong file, 1 thùng chỉ được có 1 lệnh xuất hàng|
                      CHANGING  cs_data    = <lfs_data> ).
      ENDIF.

      IF <lfs_data>-so_thung IS NOT INITIAL.
        IF <lfs_thung>-exist = abap_false.
          set_error_od( EXPORTING iv_message = |Thùng { <lfs_data>-so_thung } chưa tồn tại trong hệ thống|
                        CHANGING  cs_data    = <lfs_data> ).
        ELSEIF <lfs_thung>-issued = abap_true.
          set_error_od( EXPORTING iv_message = |Thùng { <lfs_data>-so_thung } đã xuất, không cho phép cập nhật lệnh xuất hàng|
                        CHANGING  cs_data    = <lfs_data> ).
        ELSEIF <lfs_thung>-active = abap_false.
          set_error_od( EXPORTING iv_message = |Thùng { <lfs_data>-so_thung } đã xóa / dỡ thùng, không thể cập nhật lệnh xuất hàng|
                        CHANGING  cs_data    = <lfs_data> ).
        ENDIF.
      ENDIF.

      IF <lfs_data>-delivery IS NOT INITIAL
      AND NOT line_exists( lt_od[ OutboundDelivery = <lfs_data>-delivery ] ).
        set_error_od( EXPORTING iv_message = |Lệnh xuất hàng { lv_od } không tồn tại|
                      CHANGING  cs_data    = <lfs_data> ).
      ENDIF.

      IF <lfs_data>-messagetype = 'E'.
        <lfs_thung>-has_error = abap_true.
      ENDIF.
    ENDLOOP.

    IF iv_check_only = abap_true.
      RETURN.
    ENDIF.

    " ── 4. Gán OD cho các dòng đang sử dụng của thùng (có OD rồi thì ghi đè, OD trống thì xóa) ──
    LOOP AT lt_thung_od INTO DATA(ls_thung_od).
      READ TABLE lt_thung ASSIGNING <lfs_thung> WITH TABLE KEY so_thung = ls_thung_od-so_thung.
      IF <lfs_thung>-has_error = abap_true.
        CONTINUE.
      ENDIF.

      LOOP AT lt_db INTO DATA(ls_db) WHERE so_thung = ls_thung_od-so_thung
                                       AND del_flag = del_flag-none.
        APPEND VALUE #( SoThung           = ls_db-so_thung
                        Material          = ls_db-material
                        Batch             = ls_db-batch
                        SoKhsx            = ls_db-so_khsx
                        Delivery          = ls_thung_od-delivery
                        %control-Delivery = if_abap_behv=>mk-on ) TO lt_update.
      ENDLOOP.
    ENDLOOP.

    IF lt_update IS NOT INITIAL.
      MODIFY ENTITIES OF zi_thung_mau
        ENTITY ThungMau
          UPDATE FROM lt_update
        FAILED   DATA(ls_failed)
        REPORTED DATA(ls_reported).

      LOOP AT ls_failed-thungmau INTO DATA(ls_fail).
        READ TABLE lt_thung ASSIGNING <lfs_thung> WITH TABLE KEY so_thung = ls_fail-SoThung.
        IF sy-subrc = 0.
          <lfs_thung>-has_error = abap_true.
        ENDIF.
      ENDLOOP.
    ENDIF.

    " ── 5. Trả message cho từng dòng ──────────────────────────────
    LOOP AT ct_data ASSIGNING <lfs_data> WHERE messagetype <> 'E'.
      READ TABLE lt_thung ASSIGNING <lfs_thung> WITH TABLE KEY so_thung = <lfs_data>-so_thung.
      IF <lfs_thung>-has_error = abap_true.
        set_error_od( EXPORTING iv_message = |Không cập nhật được lệnh xuất hàng cho thùng { <lfs_data>-so_thung }|
                      CHANGING  cs_data    = <lfs_data> ).
        CONTINUE.
      ENDIF.

      " OD cũ của thùng (trước khi cập nhật) để báo thêm mới / ghi đè / xóa
      READ TABLE lt_db INTO ls_db WITH KEY so_thung = <lfs_data>-so_thung
                                           del_flag = del_flag-none.
      <lfs_data>-messagetype = 'S'.
      <lfs_data>-message     = COND #( WHEN ls_db-delivery = <lfs_data>-delivery
                                       THEN |Lệnh xuất hàng không thay đổi|
                                       WHEN <lfs_data>-delivery IS INITIAL
                                       THEN |Xóa lệnh xuất hàng thành công (bỏ { condense( |{ ls_db-delivery ALPHA = OUT }| ) })|
                                       WHEN ls_db-delivery IS INITIAL
                                       THEN |Thêm lệnh xuất hàng thành công|
                                       ELSE |Cập nhật lệnh xuất hàng thành công (thay cho { condense( |{ ls_db-delivery ALPHA = OUT }| ) })| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD set_error_od.
    " Giữ lỗi đầu tiên của dòng
    IF cs_data-messagetype = 'E'.
      RETURN.
    ENDIF.

    cs_data-messagetype = 'E'.
    cs_data-message     = iv_message.
  ENDMETHOD.


  METHOD set_error.
    " Giữ lỗi đầu tiên của dòng; lỗi thay cho cảnh báo
    IF cs_data-messagetype = 'E'.
      RETURN.
    ENDIF.

    cs_data-messagetype = 'E'.
    cs_data-message     = iv_message.
  ENDMETHOD.


  METHOD set_warning.
    " Cảnh báo không chặn ghi dữ liệu; dòng đã có lỗi thì giữ lỗi, nhiều cảnh báo thì nối với nhau
    CASE cs_data-messagetype.
      WHEN 'E'.
        RETURN.
      WHEN 'W'.
        cs_data-message = |{ cs_data-message }; { iv_message }|.
      WHEN OTHERS.
        cs_data-messagetype = 'W'.
        cs_data-message     = iv_message.
    ENDCASE.
  ENDMETHOD.
ENDCLASS.
