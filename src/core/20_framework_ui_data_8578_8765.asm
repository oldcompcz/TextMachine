  ; TextMachine 3.0D — framework strings, descriptors and mutable state
  ; Address range: $8578-$8765 (494 bytes)

org $8578

  ; The first editor row is a mutable stream.  Mode toggles replace whole
  ; fields with either their label or spaces; the style updater writes compact
  ; effect symbols and the selected font name into the fields below.
keyboard_caps_status_field:
    defb "     "
keyboard_graph_status_field:
    defb "GRAPH "
insert_status_field:
    defb "Insert "  ; toggled by the line editor
wordwrap_status_field:
    defb "Wordwrap  "  ; two trailing cells keep the next field aligned
style_effect_status_field:
    defb "                    "
current_font_status_field:
    defb "   1:Normal     "
  ; Key input keeps its small shared tables beside the mutable first-row status.
  ; The six default keys are Q/A/O/P/M/1; the border byte is mixed with R during
  ; the short key-feedback pulse.
default_editor_keys:
    defb "QAOPM1"
key_feedback_border_colour:
    defb $07

graph_mode_label:
    defb "GRAPH"  ; copied into keyboard_graph_status_field
caps_mode_label:
    defb "CAPS "  ; copied into keyboard_caps_status_field
blank_mode_label:
    defb "     "  ; clears either five-cell mode field

  ; Pair tables consumed by read_command_key.  Each record is ROM key code, then
  ; TextMachine character code; $24,$24 is the common terminator.  The normal
  ; table mainly recovers punctuation from Spectrum token codes.
normal_command_translation_table:
    defb $C6,$5B
    defb $C5,$5D
    defb $E2,$7E
    defb $C3,$7C
    defb $CD,$5C  ; backslash
    defb $CC,$7B
    defb $CB,$7D
    defb $24,$24  ; terminator

  ; GRAPH mode maps the Czech/Slovak keyboard positions into the editor's paired
  ; $80-$9F diacritic namespace.  Lower-case codes are even; CAPS increments them
  ; to their odd upper-case partner after this table has been applied.
graph_command_translation_table:
    defb $31,$96,$21,$97,$32,$82,$40,$83
    defb $33,$84,$23,$85,$34,$86,$24,$87
    defb $35,$88,$25,$89,$36,$8A,$26,$8B
    defb $37,$8C,$27,$8D,$38,$8E,$28,$8F
    defb $39,$90,$29,$91,$30,$80,$5F,$81
    defb $58,$93,$78,$92,$2A,$94,$60,$95
    defb $3E,$98,$3C,$99,$71,$9A,$51,$9B
    defb $77,$9C,$57,$9D,$3D,$9E,$5E,$9F
    defb $2B,$7F,$C3,$21,$C6,$28,$C5,$29
    defb $24,$24  ; terminator

  ; Shared panel/stream state.  Descriptors are decoded into row/column and
  ; height/width once, then compact text streams keep a local cursor relative to
  ; that origin.
panel_origin_column:
    defb $2C
panel_origin_row:
    defb $03
panel_width:
    defb $10
panel_height:
    defb $13
text_stream_cursor_column:
    defb $00
text_stream_cursor_row:
    defb $13
compact_stream_item_count:
    defb $11  ; rebuilt by draw_panel_and_scan_stream
active_compact_stream_pointer:
    defw misc_menu_text_stream

fixed_width_field_modified_flag:
    defb $00
fixed_width_field_screen_position:
    defw $0F09
fixed_width_field_storage_pointer:
    defw numeric_edit_workspace  ; record base, retained while IX moves
numeric_edit_workspace:
    defb "65000"
horizontal_ruler_pointer:
    defw horizontal_tab_ruler

  ; Sixty-four display cells for the ruler itself.  $A9 is an ordinary position,
  ; $AA a tab stop and $AB an edge marker.  The installed pattern is retained.
horizontal_ruler_cells:
    defb $AB,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9
    defb $A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$AA
    defb $A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9
    defb $A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$A9,$AA,$AB

  ; Last screen-row address resolved by the 8- or 12-pixel row helpers.  Cursor
  ; XOR routines reuse it rather than recalculating Spectrum layout.
cached_screen_row_address:
    defw $4040


  ; The file bridge keeps one live transfer description here.  Application
  ; commands replace these three fields before opening LOAD, SAVE or CAT.  The
  ; filename pointer addresses a fourteen-byte resident record: ten display/edit
  ; bytes, a fixed three-letter file type and a trailing record terminator.
file_transfer_destination:
    defw $5E00
file_transfer_length:
    defw $1800  ; CODE length used by BASIC variable l
file_name_object_pointer:
    defw all_fonts_filename_record

startup_about_stream:
    defb $03,$C1,$01
    defb $06,$CF,$54,$45,$58,$54,$20,$4D,$41,$43,$48,$49,$4E,$45,$20,$33
    defb $2E,$30,$0D,$0D,$20,$28,$43,$29,$31,$39,$39,$30,$2C,$39,$31,$20
    defb $43,$59,$42,$45,$58,$4C,$41,$42,$2C,$4D,$53,$2D,$43,$49,$44,$00
    defb $00,$53,$41,$56,$49,$4E,$47,$3A,$20,$0D,$20,$20,$20,$20,$20,$20
    defb $20,$20,$20,$20,$2E,$44,$54,$50,$20,$20,$56,$3A,$20,$30,$0D,$00
  ; Compact panel descriptors used by the common LOAD, SAVE and CAT dialogue.
file_operation_load_panel:
    defb $08,$08,$04,$16,"LOAD",0
file_operation_save_panel:
    defb $08,$08,$04,$16,"SAVE",0
file_operation_catalog_panel:
    defb $08,$08,$04,$16,"CAT!",0

filename_dialog_initial_answer:
    defb "Y",0
filename_dialog_stream:
    defb "   Enter file name: ",$0D
    defb "      ",$22,"       ",$22,$20,0

busy_message_stream:
    defb $C1,$02,$08,"Busy..",0

  ; CAT builds its ten-character BASIC n$ value here. Seven wildcards form
  ; the base field and XXX is overwritten by the requested/current extension.
catalog_wildcard_workspace:
catalog_base_wildcards:
    defb "???????"  ; seven-character base-name wildcard
catalog_extension_workspace:
    defb "XXX"
catalog_wildcard_padding:
    defb "   "

about_panel_descriptor:
    defb $0A,$12,$05,$1C," ABOUT ",0
    defb $20,$CF,0

  ; Indexed word dispatch: A selects a little-endian target in the table at DE.
  ; Tagged dispatch scans {key,target} records at HL; key zero is the default.
  ; Both forms tail-jump, preserving the caller's return address.
dispatch_word_table_impl:
    ld l,a
    ld h,$00
    add hl,hl
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)

dispatch_de_target:
    ex de,hl
    jp (hl)

dispatch_tagged_table_impl:
    ld c,a

scan_next_tagged_dispatch_record:
    ld a,(hl)
    inc hl
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    and a
    jr z,dispatch_de_target
    cp c
    jr z,dispatch_de_target
    jr scan_next_tagged_dispatch_record

  ; BC supplies the two descriptor bytes used as the common LOAD/SAVE/CAT
  ; panel origin.  All three dialogues must move together.
set_file_operation_panel_origin_impl:
    ld l,b
    ld h,c
    ld (file_operation_load_panel),hl          ; store file operation load panel
    ld (file_operation_save_panel),hl          ; store file operation save panel
    ld (file_operation_catalog_panel),hl       ; store file operation catalog panel
framework_return:
    ret
