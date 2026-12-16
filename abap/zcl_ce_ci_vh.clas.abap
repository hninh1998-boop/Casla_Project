CLASS zcl_ce_ci_vh DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

    " Value help cố định cho 2 dropdown trên filter bar (FS v4)
    " - zce_ci_vh_hts  : 10.HTS CODE
    " - zce_ci_vh_slabs: 12.
    INTERFACES if_rap_query_provider .
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS ZCL_CE_CI_VH IMPLEMENTATION.


  METHOD if_rap_query_provider~select.

    DATA: lt_hts   TYPE STANDARD TABLE OF zce_ci_vh_hts WITH EMPTY KEY,
          lt_slabs TYPE STANDARD TABLE OF zce_ci_vh_slabs WITH EMPTY KEY.

    CASE io_request->get_entity_id( ).
      WHEN 'ZCE_CI_VH_HTS'.
        lt_hts = VALUE #( ( HTSCode = '6810990020' )
                          ( HTSCode = '6810990040' )
                          ( HTSCode = '70200060' ) ).

        IF io_request->is_total_numb_of_rec_requested( ).
          io_response->set_total_number_of_records( lines( lt_hts ) ).
        ENDIF.
        IF io_request->is_data_requested( ).
          io_response->set_data( lt_hts ).
        ENDIF.

      WHEN 'ZCE_CI_VH_SLABS'.
        lt_slabs = VALUE #( ( QuartzSlabs = 'QUARTZ SLABS' )
                            ( QuartzSlabs = 'QUARTZ SLABS SAMPLES/QUARTZ SLABS AND QUARTZ SLABS SAMPLES' )
                            ( QuartzSlabs = 'CUT-TO-SIZE QUARTZ SLABS OF THE TYPE USED FOR COUNTERTOPS' )
                            ( QuartzSlabs = 'GLASS SLABS' )
                            ( QuartzSlabs = 'GLASS SAMPLES' )
                            ( QuartzSlabs = 'GLASS SLABS & GLASS SAMPLES' ) ).

        IF io_request->is_total_numb_of_rec_requested( ).
          io_response->set_total_number_of_records( lines( lt_slabs ) ).
        ENDIF.
        IF io_request->is_data_requested( ).
          io_response->set_data( lt_slabs ).
        ENDIF.
    ENDCASE.

  ENDMETHOD.
ENDCLASS.
