CLASS lhc_ThungMau DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    TYPES: tt_update TYPE TABLE FOR UPDATE zi_thung_mau,
           tr_thung  TYPE RANGE OF ztb_custom_hu-so_thung.

    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR ThungMau RESULT result.

    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR ThungMau RESULT result.

    METHODS deleteThung FOR MODIFY
      IMPORTING keys FOR ACTION ThungMau~deleteThung RESULT result.

    METHODS doThung FOR MODIFY
      IMPORTING keys FOR ACTION ThungMau~doThung RESULT result.

    METHODS chuyenViTri FOR MODIFY
      IMPORTING keys FOR ACTION ThungMau~chuyenViTri RESULT result.

    METHODS daXuat FOR MODIFY
      IMPORTING keys FOR ACTION ThungMau~daXuat RESULT result.

    METHODS updateDelivery FOR MODIFY
      IMPORTING keys FOR ACTION ThungMau~updateDelivery RESULT result.

    "! Chuyển vị trí / Dỡ thùng / Đã xuất chạy theo Số thùng/Pallet: lấy toàn bộ dòng
    "! Tồn kho, chưa đánh dấu xóa của các thùng được chọn.
    METHODS get_lines_by_thung
      IMPORTING ir_thung         TYPE tr_thung
      RETURNING VALUE(rt_update) TYPE tt_update.

ENDCLASS.

CLASS lhc_ThungMau IMPLEMENTATION.

  METHOD get_instance_features.
    " Chỉ cho thao tác khi trạng thái = Tồn kho và chưa đánh dấu xóa/dỡ thùng
    READ ENTITIES OF zi_thung_mau IN LOCAL MODE
      ENTITY ThungMau
        FIELDS ( TrangThai DelFlag )
        WITH CORRESPONDING #( keys )
      RESULT DATA(lt_thung)
      FAILED failed.

    result = VALUE #( FOR ls_thung IN lt_thung
                      LET lv_fc = COND #( WHEN ls_thung-TrangThai  = zcl_thung_implement=>hu_status-in_stock
                                           AND ls_thung-DelFlag = zcl_thung_implement=>del_flag-none
                                          THEN if_abap_behv=>fc-o-enabled
                                          ELSE if_abap_behv=>fc-o-disabled )
                      IN ( %tky                   = ls_thung-%tky
                           %action-deleteThung    = lv_fc
                           %action-doThung        = lv_fc
                           %action-chuyenViTri    = lv_fc
                           %action-daXuat         = lv_fc
                           %action-updateDelivery = lv_fc ) ).
  ENDMETHOD.


  METHOD get_global_authorizations.
  ENDMETHOD.


  METHOD get_lines_by_thung.
    IF ir_thung IS INITIAL.
      RETURN.
    ENDIF.

    " Dòng đã xuất hoặc có DELETE <> null thì không thay đổi
    SELECT FROM ztb_custom_hu
      FIELDS so_thung,
             material,
             batch,
             so_khsx
      WHERE so_thung IN @ir_thung
        AND status   =  @zcl_thung_implement=>hu_status-in_stock
        AND del_flag =  @zcl_thung_implement=>del_flag-none
      INTO TABLE @DATA(lt_line).

    " Key từ FS v0.02 có thêm Số SO/SO item
    rt_update = VALUE #( FOR ls_line IN lt_line ( SoThung  = ls_line-so_thung
                                                  Material = ls_line-material
                                                  Batch    = ls_line-batch
                                                  SoKhsx   = ls_line-so_khsx ) ).
  ENDMETHOD.


  METHOD deleteThung.
    " Delete chạy theo từng dòng được chọn
    DATA lt_update TYPE tt_update.

    READ ENTITIES OF zi_thung_mau IN LOCAL MODE
      ENTITY ThungMau
        FIELDS ( TrangThai DelFlag )
        WITH CORRESPONDING #( keys )
      RESULT DATA(lt_thung).

    LOOP AT lt_thung INTO DATA(ls_thung).
      " Chỉ cho đánh dấu xóa khi trạng thái = Tồn kho
      IF ls_thung-TrangThai <> zcl_thung_implement=>hu_status-in_stock
      OR ls_thung-DelFlag <> zcl_thung_implement=>del_flag-none.
        APPEND VALUE #( %tky = ls_thung-%tky ) TO failed-thungmau.
        APPEND VALUE #( %tky = ls_thung-%tky
                        %msg = new_message_with_text(
                                 severity = if_abap_behv_message=>severity-error
                                 text     = |Thùng { ls_thung-SoThung }: chỉ được xóa khi trạng thái = Tồn kho| )
                      ) TO reported-thungmau.
        CONTINUE.
      ENDIF.

      APPEND VALUE #( %tky    = ls_thung-%tky
                      DelFlag = zcl_thung_implement=>del_flag-deleted ) TO lt_update.
    ENDLOOP.

    IF lt_update IS NOT INITIAL.
      MODIFY ENTITIES OF zi_thung_mau IN LOCAL MODE
        ENTITY ThungMau
          UPDATE FIELDS ( DelFlag )
          WITH lt_update
        FAILED   DATA(lt_failed)
        REPORTED DATA(lt_reported).
    ENDIF.

    READ ENTITIES OF zi_thung_mau IN LOCAL MODE
      ENTITY ThungMau
        ALL FIELDS WITH CORRESPONDING #( keys )
      RESULT DATA(lt_result).

    result = VALUE #( FOR ls_result IN lt_result ( %tky   = ls_result-%tky
                                                   %param = ls_result ) ).
  ENDMETHOD.


  METHOD doThung.
    " Dỡ thùng: đánh dấu D cho toàn bộ dòng Tồn kho của số thùng/pallet được chọn
    DATA(lt_update) = get_lines_by_thung( VALUE #( FOR ls_key IN keys
                                                   ( sign = 'I' option = 'EQ' low = ls_key-SoThung ) ) ).

    LOOP AT lt_update ASSIGNING FIELD-SYMBOL(<lfs_update>).
      <lfs_update>-DelFlag = zcl_thung_implement=>del_flag-unpacked.
    ENDLOOP.

    IF lt_update IS NOT INITIAL.
      MODIFY ENTITIES OF zi_thung_mau IN LOCAL MODE
        ENTITY ThungMau
          UPDATE FIELDS ( DelFlag )
          WITH lt_update
        FAILED   DATA(lt_failed)
        REPORTED DATA(lt_reported).
    ENDIF.

    READ ENTITIES OF zi_thung_mau IN LOCAL MODE
      ENTITY ThungMau
        ALL FIELDS WITH CORRESPONDING #( keys )
      RESULT DATA(lt_result).

    result = VALUE #( FOR ls_result IN lt_result ( %tky   = ls_result-%tky
                                                   %param = ls_result ) ).
  ENDMETHOD.


  METHOD chuyenViTri.
    " Chuyển vị trí: cập nhật Storage Location cho toàn bộ dòng Tồn kho của số thùng/pallet được chọn
    READ TABLE keys INTO DATA(ls_first) INDEX 1.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.

    DATA(lv_sloc)  = ls_first-%param-StorageLocation.
    DATA(lv_error) = VALUE string( ).

    IF lv_sloc IS INITIAL.
      lv_error = |Vui lòng nhập Storage Location|.
    ELSE.
      " Storage Location phải thuộc plant cố định của kho thùng mẫu
      SELECT SINGLE FROM I_StorageLocation
        FIELDS StorageLocation
        WHERE Plant           = @zcl_thung_implement=>plant
          AND StorageLocation = @lv_sloc
        INTO @DATA(lv_exist).
      IF sy-subrc <> 0.
        lv_error = |Storage Location { lv_sloc } không tồn tại ở plant { zcl_thung_implement=>plant }|.
      ENDIF.
    ENDIF.

    IF lv_error IS NOT INITIAL.
      LOOP AT keys INTO DATA(ls_key_err).
        APPEND VALUE #( %tky = ls_key_err-%tky ) TO failed-thungmau.
        APPEND VALUE #( %tky = ls_key_err-%tky
                        %msg = new_message_with_text(
                                 severity = if_abap_behv_message=>severity-error
                                 text     = lv_error )
                      ) TO reported-thungmau.
      ENDLOOP.
      RETURN.
    ENDIF.

    DATA(lt_update) = get_lines_by_thung( VALUE #( FOR ls_key IN keys
                                                   ( sign = 'I' option = 'EQ' low = ls_key-SoThung ) ) ).

    LOOP AT lt_update ASSIGNING FIELD-SYMBOL(<lfs_update>).
      <lfs_update>-StorageLocation = lv_sloc.
    ENDLOOP.

    IF lt_update IS NOT INITIAL.
      MODIFY ENTITIES OF zi_thung_mau IN LOCAL MODE
        ENTITY ThungMau
          UPDATE FIELDS ( StorageLocation )
          WITH lt_update
        FAILED   DATA(lt_failed)
        REPORTED DATA(lt_reported).
    ENDIF.

    READ ENTITIES OF zi_thung_mau IN LOCAL MODE
      ENTITY ThungMau
        ALL FIELDS WITH CORRESPONDING #( keys )
      RESULT DATA(lt_result).

    result = VALUE #( FOR ls_result IN lt_result ( %tky   = ls_result-%tky
                                                   %param = ls_result ) ).
  ENDMETHOD.


  METHOD daXuat.
    " Đã xuất: chuyển Tồn kho → Đã xuất cho toàn bộ dòng của số thùng/pallet được chọn
    DATA(lt_update) = get_lines_by_thung( VALUE #( FOR ls_key IN keys
                                                   ( sign = 'I' option = 'EQ' low = ls_key-SoThung ) ) ).

    LOOP AT lt_update ASSIGNING FIELD-SYMBOL(<lfs_update>).
      <lfs_update>-TrangThai = zcl_thung_implement=>hu_status-issued.
    ENDLOOP.

    IF lt_update IS NOT INITIAL.
      MODIFY ENTITIES OF zi_thung_mau IN LOCAL MODE
        ENTITY ThungMau
          UPDATE FIELDS ( TrangThai )
          WITH lt_update
        FAILED   DATA(lt_failed)
        REPORTED DATA(lt_reported).
    ENDIF.

    READ ENTITIES OF zi_thung_mau IN LOCAL MODE
      ENTITY ThungMau
        ALL FIELDS WITH CORRESPONDING #( keys )
      RESULT DATA(lt_result).

    result = VALUE #( FOR ls_result IN lt_result ( %tky   = ls_result-%tky
                                                   %param = ls_result ) ).
  ENDMETHOD.


  METHOD updateDelivery.
    " Update Delivery (FS v0.02): gán / ghi đè / xóa (để trống) lệnh xuất hàng cho toàn bộ dòng đang sử dụng
    " của số thùng/pallet được chọn. Dùng chung logic kiểm tra + ghi với upload lệnh xuất hàng (post_od):
    " thùng phải còn Tồn kho, OD phải tồn tại.
    DATA lt_od TYPE zcl_thung_implement=>tt_data_od.

    READ TABLE keys INTO DATA(ls_first) INDEX 1.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.

    DATA(lv_delivery) = ls_first-%param-Delivery.
    IF lv_delivery IS NOT INITIAL.
      lv_delivery = |{ lv_delivery ALPHA = IN }|.
    ENDIF.

    " Mỗi thùng 1 dòng, dù chọn nhiều dòng của cùng thùng
    LOOP AT keys INTO DATA(ls_key).
      IF NOT line_exists( lt_od[ so_thung = ls_key-SoThung ] ).
        APPEND VALUE #( so_thung = ls_key-SoThung
                        delivery = lv_delivery ) TO lt_od.
      ENDIF.
    ENDLOOP.

    zcl_thung_implement=>post_od( CHANGING ct_data = lt_od ).

    LOOP AT lt_od INTO DATA(ls_od).
      IF ls_od-messagetype = 'E'.
        LOOP AT keys INTO ls_key WHERE SoThung = ls_od-so_thung.
          APPEND VALUE #( %tky = ls_key-%tky ) TO failed-thungmau.
        ENDLOOP.
      ENDIF.

      " Message theo thùng (gắn vào dòng chọn đầu tiên của thùng).
      " new_message_with_text chỉ giữ 50 ký tự → chia text vào 4 biến của ZTHUNG_MSG/001 (&1&2&3&4), tối đa 200 ký tự.
      " Không cắt ngay sau dấu cách vì biến message bỏ khoảng trắng cuối.
      DATA(lv_text) = |Thùng { ls_od-so_thung }: { ls_od-message }|.
      DATA lt_part TYPE STANDARD TABLE OF symsgv WITH EMPTY KEY.
      CLEAR lt_part.
      WHILE lv_text IS NOT INITIAL AND lines( lt_part ) < 4.
        DATA(lv_len) = nmin( val1 = 50 val2 = strlen( lv_text ) ).
        WHILE lv_len > 1 AND lv_len < strlen( lv_text ) AND substring( val = lv_text off = lv_len - 1 len = 1 ) = ` `.
          lv_len = lv_len - 1.
        ENDWHILE.
        APPEND CONV symsgv( substring( val = lv_text len = lv_len ) ) TO lt_part.
        lv_text = substring( val = lv_text off = lv_len ).
      ENDWHILE.
      DO 4 - lines( lt_part ) TIMES.
        APPEND INITIAL LINE TO lt_part.
      ENDDO.

      READ TABLE keys INTO ls_key WITH KEY SoThung = ls_od-so_thung.
      APPEND VALUE #( %tky = ls_key-%tky
                      %msg = new_message( id       = 'ZTHUNG_MSG'
                                          number   = '001'
                                          severity = COND #( WHEN ls_od-messagetype = 'E'
                                                             THEN if_abap_behv_message=>severity-error
                                                             ELSE if_abap_behv_message=>severity-success )
                                          v1       = lt_part[ 1 ]
                                          v2       = lt_part[ 2 ]
                                          v3       = lt_part[ 3 ]
                                          v4       = lt_part[ 4 ] )
                    ) TO reported-thungmau.
    ENDLOOP.

    READ ENTITIES OF zi_thung_mau IN LOCAL MODE
      ENTITY ThungMau
        ALL FIELDS WITH CORRESPONDING #( keys )
      RESULT DATA(lt_result).

    result = VALUE #( FOR ls_result IN lt_result ( %tky   = ls_result-%tky
                                                   %param = ls_result ) ).
  ENDMETHOD.

ENDCLASS.
