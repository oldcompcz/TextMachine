; TextMachine 3.0D - persistent TMF header and initial document arena
; Address range: $BB80-$BFA7 (1,064 bytes)
; The 3.0D manual fixes the file header at 910 bytes. Code paths prove
; the vertical marks, tab ruler, 32 illustration records, page settings,
; editable header/footer lines, file length and document stream boundary.

org $BB80

vertical_text_markers:
    defw $0000,$0000,$0000,$0000       ; four persistent Set #1..#4 line positions

  ; One byte per document column: $A9 is an ordinary position, $AA a
  ; tab stop and $AB a margin marker. The installed ruler is preserved.
horizontal_tab_ruler:
    defb $AB,$A9,$A9,$A9,$A9,$AA,$A9,$A9,$A9,$A9,$AA,$A9,$A9,$A9,$A9,$A9
    defb $A9,$A9,$A9,$A9,$AA,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$AA,$A9
    defb $A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$AA,$A9,$A9,$A9,$A9,$A9,$A9,$A9
    defb $A9,$A9,$AA,$A9,$A9,$A9,$A9,$AA,$A9,$A9,$A9,$A9,$AA,$A9,$A9,$AB

  ; Thirty-two fixed 16-byte placement records. Each record contains
  ; selector, start line, final-line offset, column, width and ten
  ; filename bytes. A zero selector marks an unused record.
illustration_records:
illustration_record_00:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_01:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_02:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_03:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_04:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_05:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_06:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_07:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_08:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_09:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_10:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_11:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_12:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_13:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_14:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_15:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_16:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_17:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_18:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_19:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_20:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_21:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_22:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_23:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_24:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_25:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_26:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_27:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_28:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_29:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_30:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
illustration_record_31:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

  ; Preserved 60-byte pass-through area. No decoded 3.0D code treats
  ; individual bytes as active fields, but SAVE and LOAD retain them.
tmf_reserved_header_snapshot:
    defb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
    defb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
    defb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
    defb $0D,$0D,$00,$00,$00,$00,$00,$0D,$0D,$0D,$0D,$0D

tmf_saved_document_position:
    defw $0000                         ; restored to document_position_counter
tmf_total_file_length:
    defw $038F                         ; serialized state through document end

page_header_to_text_space:
    defb $02
page_text_to_footer_space:
    defb $02
page_double_lines:
    defb $1E                         ; 30 pairs of 12-dot lines
page_first_number:
    defb $01
page_inter_page_skip:
    defb $08

  ; Default page header as 64 interleaved character/style cells.
page_header_line:
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$2D,$00,$23,$00,$2D,$00
    defb $20,$0C,$20,$0C,$20,$0C,$20,$0C,$20,$0C,$20,$0C,$20,$0C,$20,$0C
    defb $20,$0C,$20,$0C,$20,$0C,$20,$0C,$20,$0C,$20,$0C,$20,$0C,$20,$0C
    defb $20,$0C,$20,$0C,$20,$0C,$20,$0C,$20,$0C,$20,$0C,$20,$0C,$20,$0C
    defb $20,$0C,$20,$0C,$20,$0C,$20,$0C,$20,$0C,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $2D,$00,$23,$00,$2D,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00

  ; Default page footer in the same 64-cell representation.
page_footer_line:
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $5F,$00,$5F,$00,$5F,$00,$5F,$00,$5F,$00,$5F,$00,$5F,$00,$5F,$00
    defb $5F,$00,$5F,$00,$5F,$00,$5F,$00,$5F,$00,$5F,$00,$5F,$00,$5F,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00

tmf_header_sentinel:
    defb $0D

  ; Initial compact document image. CR bytes delimit empty lines; the
  ; remaining bytes form the preserved startup page contents.
initial_document_stream:
    defb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
    defb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
    defb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
    defb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
    defb $0D,$0D,$86,$8E,$84,$90,$86,$8E,$84,$90,$86,$8E,$0D,$8E,$8E,$8E
    defb $8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E
    defb $8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E
    defb $8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$8E,$43,$0D,$8E
    defb $86,$8E,$84,$90,$86,$8E,$84,$90,$86,$8E,$0D,$8E,$8E,$8E,$8E,$8E
    defb $8E,$8E,$8E,$8E,$8E,$43,$0D,$8E,$86,$8E
