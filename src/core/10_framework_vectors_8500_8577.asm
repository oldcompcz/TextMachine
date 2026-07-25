  ; TextMachine 3.0D — shared framework service vector table
  ; Address range: $8500-$8577
  ; The names below describe proven calling contracts, not merely local opcode shapes.

org $8500

ui_draw_panel:
    jp draw_panel_impl                         ; public ABI entry: draw panel
ui_draw_panel_and_scan_stream:
    jp draw_panel_and_scan_stream_impl         ; public ABI entry: draw panel and scan stream
ui_noop:
    jp framework_return
ui_render_text_stream:
    jp render_text_stream_impl                 ; public ABI entry: render text stream
ui_continue_text_stream:
    jp continue_text_stream_impl
read_key:
    jp read_key_impl                           ; public ABI entry: read key
read_key_preserving_ix:
    jp read_key_preserving_ix_impl             ; public ABI entry: read a normalized key without losing IX
read_command_key:
    jp read_command_key_impl                   ; public ABI entry: read command key
draw_character:
    jp draw_character_impl                     ; public ABI entry: draw the character with the current text mode
edit_fixed_width_field:
    jp edit_fixed_width_field_impl
edit_selector:
    jp edit_selector_impl
edit_numeric_field:
    jp edit_numeric_field_impl
divide_unsigned_16:
    jp divide_unsigned_16_impl                 ; public ABI entry: divide unsigned 16
format_unsigned_decimal:
    jp format_unsigned_decimal_impl            ; public ABI entry: format unsigned decimal
parse_unsigned_decimal:
    jp parse_unsigned_decimal_impl             ; public ABI entry: parse unsigned decimal
request_save:
    jp request_basic_save
request_load:
    jp request_basic_load
request_catalog:
    jp request_basic_catalog
set_file_operation_panel_origin:
    jp set_file_operation_panel_origin_impl
prepare_load:
    jp prepare_load_operation                  ; public ABI entry: prepare load operation
commit_load:
    jp commit_basic_load_request               ; public ABI entry: commit BASIC load request
shift_bitmap_left_one_byte:
    jp shift_bitmap_left_one_byte_impl         ; public ABI entry: shift bitmap left one byte
shift_bitmap_right_one_byte:
    jp shift_bitmap_right_one_byte_impl        ; public ABI entry: shift bitmap right one byte
move_bitmap_rows_up:
    jp move_bitmap_rows_up_impl                ; public ABI entry: move bitmap rows up
move_bitmap_rows_down:
    jp move_bitmap_rows_down_impl              ; public ABI entry: move bitmap rows down
draw_column_marker:
    jp draw_column_marker_impl                 ; public ABI entry: draw column marker
draw_vertical_marker:
    jp draw_vertical_marker_impl               ; public ABI entry: draw vertical marker
invert_bitmap_row_pattern:
    jp invert_bitmap_row_pattern_impl          ; public ABI entry: invert bitmap row pattern
dispatch_word_table:
    jp dispatch_word_table_impl                ; public ABI entry: dispatch word table
dispatch_tagged_table:
    jp dispatch_tagged_table_impl              ; public ABI entry: dispatch tagged table
redraw_keyboard_status:
    jp redraw_keyboard_status_impl
restore_ix_af_hl_de_bc:
    jp restore_ix_af_hl_de_bc_impl             ; public ABI entry: restore IX AF HL DE BC
restore_af_hl_de_bc:
    jp restore_af_hl_de_bc_impl                ; public ABI entry: restore AF HL DE BC
restore_hl_de_bc:
    jp restore_hl_de_bc_impl                   ; public ABI entry: restore HL DE BC
spectrum_bitmap_address:
    jp spectrum_bitmap_address_impl
screen_address_8px_rows:
    jp screen_address_8px_rows_impl
screen_address_12px_rows:
    jp screen_address_12px_rows_impl
next_bitmap_scanline:
    jp next_bitmap_scanline_impl
previous_bitmap_scanline:
    jp previous_bitmap_scanline_impl
render_styled_character:
    jp render_styled_character_impl            ; public ABI entry: render styled character
