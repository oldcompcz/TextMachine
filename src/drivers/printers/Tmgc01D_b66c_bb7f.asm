; TextMachine 3.0D — GAMACENTRUM 01 / Didaktik
; Address range: $B66C-$BB7F (1300 bytes)
; Historical module Tmgc01D; exact load range $B66C-$BB7F.
; The editor-facing contract is one $0600-byte Dline at $7600: 24 raster rows
; of 64 bytes, formed from two styled 8x12 text lines after picture overlay.
; BT-100 modules serialize this band for their mechanism; GAMACENTRUM modules
; transpose it into pin-plane streams. The installation-time entry at $B66C
; is separate from the resident editor ABI, which begins at $B798.
; Only entry-reachable instructions are promoted to mnemonics; all other
; bytes remain explicit data, so the source remains byte exact.

org $B66C



; Semantic aliases for shared editor services and overlay-local state.
rom_open_channel                               equ $1601
screen_bitmap_base                             equ $4000
print_band_upper_line                          equ $7600
print_band_lower_line                          equ $7900
scratch_scanline_backup                        equ $7C9C
read_key                                       equ $850F
format_unsigned_decimal                        equ $8527
prepare_load_operation                         equ $8539
next_bitmap_scanline                           equ $856F
render_styled_character                        equ $8575
decode_line_and_classify_layout                equ $90E5
document_start                                 equ $9162
last_document_line_index                       equ $9166
edit_line_buffer                               equ $917F
header_footer_buffer_end                       equ $91FD
viewport_line_pointer                          equ $9389
block_start_pointer                            equ $9462
block_end_pointer                              equ $9464
current_illustration_record_pointer            equ $94FF
validate_defined_block                         equ $A0A0
move_viewport_to_line                          equ $A0AF
clear_block_selection                          equ $A98B
finish_print_job_and_return_to_editor          equ $A98E
primary_scan_pointer_cell                      equ $B66C
primary_scan_bit_mask                          equ $B66E
secondary_scan_pointer_cell                    equ $B66F
secondary_scan_bit_mask                        equ $B671
illustration_filename_cache                    equ $B7B0
remaining_logical_lines                        equ $B7BE
remaining_logical_lines_high                   equ $B7BF
print_job_active_flag                          equ $B7C0
pin_rows_until_plane_group_emit                equ $B7F7
pin_plane_nonzero_accumulator                  equ $B7F8
empty_decoded_line                             equ $B850
decoded_line_layout_flags                      equ $B858
current_band_line_pointer                      equ $B88D
illustration_source_offset_table               equ $B88F
current_illustration_scanline_pointer          equ $B89D
current_print_line_number                      equ $B992
formatted_page_number_tens                     equ $BAE4
formatted_page_number_units                    equ $BAE5
running_page_and_skip_word                     equ $BAE6
printer_pinit_pointer                          equ $BB68
printer_line_graphics_begin_pointer            equ $BB6A
printer_left_graphics_margin                   equ $BB6C
printer_graphics_width                         equ $BB6E
printer_right_graphics_margin                  equ $BB70
printer_carriage_return_pointer                equ $BB72
printer_line_feed_pointer                      equ $BB74
printer_end_crlf_pointer                       equ $BB76
printer_pin_count                              equ $BB78
printer_rotate_seed                            equ $BB79
printer_forced_bits                            equ $BB7A
printer_xor_mask                               equ $BB7B
printer_duplicate_byte_flag                    equ $BB7C
printer_pass_count                             equ $BB7D
printer_close_pointer                          equ $BB7E
page_header_to_text_space                      equ $BE08
page_text_to_footer_space                      equ $BE09
page_double_lines                              equ $BE0A
page_first_number                              equ $BE0B
page_inter_page_skip                           equ $BE0C
page_header_line                               equ $BE0D
page_footer_line                               equ $BE8D
transposed_pin_plane_buffer                    equ $FDE8
; End semantic aliases.

; Installation-time mechanism sweep.  The finished loader does not call
; this address; the resident editor uses the fixed ABI vectors below.
tmgc01d_installation_mechanism_sweep_entry:
    nop
    nop
    nop
    nop
    nop
    nop
    ld de,$0036
    add hl,de
    ld (tmgc01d_installation_mechanism_sweep_entry),hl ; store tmgc01d installation mechanism sweep
    ld a,$10
    ld (primary_scan_bit_mask),a
    ld de,$FFE6
    add hl,de
    ld (secondary_scan_pointer_cell),hl
    ld a,$08
    ld (secondary_scan_bit_mask),a
    ld b,$CF

tmgc01d_emit_forward_primary_sweep:
    call tmgc01d_clear_carry_overlap_before_single_sheet_entry
    call tmgc01d_sample_secondary_bit_moving_left
    call nz,tmgc01d_force_nonzero_accumulator_overlap_entry
    call tmgc01d_sample_primary_bit_moving_left
    call nz,tmgc01d_single_cell_reverse_step_overlap_entry
    djnz tmgc01d_emit_forward_primary_sweep
    ld b,$16

tmgc01d_emit_forward_margin_sweep:
    call tmgc01d_clear_carry_overlap_before_single_sheet_entry
    call tmgc01d_sample_secondary_bit_moving_left
    call nz,tmgc01d_force_nonzero_accumulator_overlap_entry
    djnz tmgc01d_emit_forward_margin_sweep
    call tmgc01d_selected_block_viewport_overlap_entry
    call tmgc01d_sample_secondary_bit_moving_right
    call tmgc01d_sample_primary_bit_moving_right
    ld hl,(tmgc01d_installation_mechanism_sweep_entry) ; load tmgc01d installation mechanism sweep
    ld de,$0040
    add hl,de
    ld (tmgc01d_installation_mechanism_sweep_entry),hl ; store tmgc01d installation mechanism sweep
    ld hl,(secondary_scan_pointer_cell)
    add hl,de
    ld (secondary_scan_pointer_cell),hl
    ld b,$16

tmgc01d_emit_reverse_margin_sweep:
    call tmgc01d_finish_print_job_through_close_vector
    call tmgc01d_sample_secondary_bit_moving_right
    call nz,tmgc01d_force_nonzero_accumulator_overlap_entry
    djnz tmgc01d_emit_reverse_margin_sweep
    ld b,$CF

tmgc01d_emit_reverse_primary_sweep:
    call tmgc01d_finish_print_job_through_close_vector
    call tmgc01d_sample_secondary_bit_moving_right
    call nz,tmgc01d_force_nonzero_accumulator_overlap_entry
    call tmgc01d_sample_primary_bit_moving_right
    call nz,tmgc01d_single_cell_reverse_step_overlap_entry
    djnz tmgc01d_emit_reverse_primary_sweep
    jp tmgc01d_selected_block_viewport_overlap_entry

tmgc01d_sample_primary_bit_moving_right:
    ld hl,(tmgc01d_installation_mechanism_sweep_entry) ; load tmgc01d installation mechanism sweep
    ld a,(primary_scan_bit_mask)
    ld e,a
    and (hl)
    push af
    ld a,e
    rrca
    jr nc,tmgc01d_commit_primary_right_step
    inc hl

tmgc01d_commit_primary_right_step:
    ld (primary_scan_bit_mask),a
    ld (tmgc01d_installation_mechanism_sweep_entry),hl ; store tmgc01d installation mechanism sweep
    pop af
    ret

tmgc01d_sample_primary_bit_moving_left:
    ld hl,(tmgc01d_installation_mechanism_sweep_entry) ; load tmgc01d installation mechanism sweep
    ld a,(primary_scan_bit_mask)
    ld e,a
    and (hl)
    push af
    ld a,e
    rlca
    jr nc,tmgc01d_commit_primary_left_step
    dec hl

tmgc01d_commit_primary_left_step:
    ld (primary_scan_bit_mask),a
    ld (tmgc01d_installation_mechanism_sweep_entry),hl ; store tmgc01d installation mechanism sweep
    pop af
    ret

tmgc01d_sample_secondary_bit_moving_right:
    ld hl,(secondary_scan_pointer_cell)
    ld a,(secondary_scan_bit_mask)
    ld e,a
    and (hl)
    push af
    ld a,e
    rrca
    jr nc,tmgc01d_commit_secondary_right_step
    inc hl

tmgc01d_commit_secondary_right_step:
    ld (secondary_scan_bit_mask),a
    ld (secondary_scan_pointer_cell),hl
    pop af
    ret

tmgc01d_sample_secondary_bit_moving_left:
    ld hl,(secondary_scan_pointer_cell)
    ld a,(secondary_scan_bit_mask)
    ld e,a
    and (hl)
    push af
    ld a,e
    rlca
    jr nc,tmgc01d_commit_secondary_left_step
    dec hl

tmgc01d_commit_secondary_left_step:
    ld (secondary_scan_bit_mask),a
    ld (secondary_scan_pointer_cell),hl
    pop af
    ret
    defb $00,$EA,$4A,$4A,$4A,$4A,$4E,$00,$00,$AA,$AA,$AA,$AE,$AE,$4A,$00
    defb $00,$AA,$AA,$4A,$44,$A4,$A4,$00,$00,$E6,$24,$44,$44,$84,$E6,$00
    defb $00,$8C,$84,$44,$44,$24,$2C,$00,$00,$40,$E0,$40,$40,$40,$40,$0E
    defb $00,$20,$4E,$42,$EE,$4A,$EE,$00,$00,$80,$8E,$E8,$A8,$A8,$EE,$00
    defb $00,$20,$2E,$EA,$AE,$A8,$EE,$00,$00,$60,$4E,$EA,$4A,$4E,$42,$0E
    defb $00,$84,$80,$EC,$A4,$A4,$AE,$00,$C8

tmgc01d_print_continuous_entry:
    jp tmgc01d_print_continuous_document

tmgc01d_print_single_sheets_entry:
    jp tmgc01d_print_single_sheets

tmgc01d_emit_end_crlf_entry:
    jp tmgc01d_emit_blank_plane_group_terminator

tmgc01d_printer_noop_entry:
    ret
    defb $00,$00

tmgc01d_emit_transformed_raster_byte_entry:
    jp tmgc01d_transform_and_send_printer_byte

tmgc01d_open_printer_entry:
    jp tmgc01d_open_printer_channel

tmgc01d_close_printer_entry:
    jp tmgc01d_close_printer_and_restore_machine

tmgc01d_transpose_and_emit_print_band_entry:
    jp tmgc01d_transpose_and_emit_24_row_band
    defb $31,$32,$33,$34,$35,$36,$37,$38,$39,$30,$53,$43,$52,$30,$00,$00
    defb $00

tmgc01d_print_selected_block_entry:
    jp tmgc01d_print_selected_block_transaction

tmgc01d_advance_de_one_print_row:
    ex de,hl
    call tmgc01d_add_print_row_stride_to_hl
    ex de,hl
    ret

tmgc01d_add_print_row_stride_to_hl:
    push de
    ld de,$0040
    add hl,de
    pop de
    ret

tmgc01d_transpose_64_byte_chunk_to_pin_planes:
    ld hl,transposed_pin_plane_buffer
    ld c,$40
    xor a
    ex af,af'

tmgc01d_transpose_next_source_byte:
    ld b,$08
    ld a,(de)

tmgc01d_transpose_next_source_bit:
    rla
    rl (hl)
    ex af,af'
    or (hl)
    ex af,af'
    inc hl
    djnz tmgc01d_transpose_next_source_bit
    inc de
    dec c
    jr nz,tmgc01d_transpose_next_source_byte
    ex af,af'
    ld (pin_plane_nonzero_accumulator),a
    ld a,(pin_rows_until_plane_group_emit)
    dec a
    ld (pin_rows_until_plane_group_emit),a
    jp z,tmgc01d_emit_next_pin_plane_group
    ret
    defb $00,$00

tmgc01d_save_twelve_scratch_scanlines:
    call tmgc01d_prepare_scratch_scanline_transfer

tmgc01d_save_next_scratch_scanline:
    ld a,(hl)
    ld (de),a
    inc de
    call next_bitmap_scanline
    djnz tmgc01d_save_next_scratch_scanline
    ret

tmgc01d_restore_twelve_scratch_scanlines:
    call tmgc01d_prepare_scratch_scanline_transfer

tmgc01d_restore_next_scratch_scanline:
    ld a,(de)
    ld (hl),a
    inc de
    call next_bitmap_scanline
    djnz tmgc01d_restore_next_scratch_scanline

tmgc01d_prepare_scratch_scanline_transfer:
    ld hl,screen_bitmap_base
    ld de,scratch_scanline_backup
    ld b,$0C
    ret

tmgc01d_render_one_styled_cell_into_print_band:
    push bc
    push hl
    ld hl,screen_bitmap_base
    call render_styled_character
    pop de
    push de
    ld hl,screen_bitmap_base
    ld b,$0C

tmgc01d_copy_rendered_cell_scanlines:
    ld a,(hl)
    ld (de),a
    call next_bitmap_scanline
    call tmgc01d_advance_de_one_print_row
    djnz tmgc01d_copy_rendered_cell_scanlines
    pop hl
    pop bc
    ret

tmgc01d_rasterize_decoded_line_for_printing:
    push ix
    ld ix,edit_line_buffer
    push hl
    call tmgc01d_save_twelve_scratch_scanlines
    pop hl
    ld b,$40

tmgc01d_rasterize_next_decoded_cell:
    call tmgc01d_render_one_styled_cell_into_print_band
    inc hl
    inc ix
    inc ix
    djnz tmgc01d_rasterize_next_decoded_cell
    pop ix
    jr tmgc01d_restore_twelve_scratch_scanlines
    defb $0D,$0D

tmgc01d_select_empty_decoded_line:
    ld ix,empty_decoded_line
    jr tmgc01d_decode_next_document_line
    defb $00

tmgc01d_compose_text_and_illustration_line:
    push hl
    ld hl,(remaining_logical_lines)
    ld a,h
    or l
    jr z,tmgc01d_select_empty_decoded_line
    dec hl
    ld (remaining_logical_lines),hl

tmgc01d_decode_next_document_line:
    ld de,(current_print_line_number)
    inc de
    ld (current_print_line_number),de
    call decode_line_and_classify_layout
    ld (decoded_line_layout_flags),a
    pop hl
    push hl
    push ix
    ld (current_band_line_pointer),hl
    call tmgc01d_rasterize_decoded_line_for_printing
    ld a,(decoded_line_layout_flags)
    bit 4,a
    jr nz,tmgc01d_load_or_reuse_illustration_screen
    bit 3,a
    jr nz,tmgc01d_overlay_illustration_raster

tmgc01d_finish_composed_line:
    pop ix
    pop hl
    ret
    defb $00,$00,$00,$40,$00,$40,$80,$48,$00,$40,$10,$40,$80,$48,$90,$48
    defb $00,$00

tmgc01d_load_or_reuse_illustration_screen:
    ld ix,(current_illustration_record_pointer)
    ld a,(ix+0)
    and a
    jr z,tmgc01d_finish_composed_line
    dec a
    ld l,a
    ld h,$00
    add hl,hl
    ld de,illustration_source_offset_table
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ld (current_illustration_scanline_pointer),hl
    ld hl,(current_illustration_record_pointer)
    ld de,$0006
    add hl,de
    ld de,illustration_filename_cache
    ld b,$0A
    ld c,$00

tmgc01d_compare_and_refresh_cached_filename:
    ld a,(de)
    sub (hl)
    or c
    ld c,a
    ld a,(hl)
    ld (de),a
    inc hl
    inc de
    djnz tmgc01d_compare_and_refresh_cached_filename
    ld a,c
    and a
    jr z,tmgc01d_overlay_illustration_raster
    ld hl,illustration_filename_cache
    ld de,screen_bitmap_base
    ld bc,$1B00
    call prepare_load_operation                      ; publish the destination and maximum length for the BASIC LOAD bridge

tmgc01d_overlay_illustration_raster:
    ld ix,(current_illustration_record_pointer)
    ld e,(ix+4)
    ld d,$00
    ld hl,(current_band_line_pointer)
    add hl,de
    ex de,hl
    ld hl,(current_illustration_scanline_pointer)
    ld b,$0C

tmgc01d_overlay_next_illustration_scanline:
    push hl
    push de
    push bc
    ld b,(ix+5)

tmgc01d_copy_illustration_scanline_bytes:
    ld a,(hl)
    ld (de),a
    inc hl
    inc de
    djnz tmgc01d_copy_illustration_scanline_bytes
    pop bc
    pop de
    pop hl
    call next_bitmap_scanline
    call tmgc01d_advance_de_one_print_row
    djnz tmgc01d_overlay_next_illustration_scanline
    ld (current_illustration_scanline_pointer),hl
    jp tmgc01d_finish_composed_line

tmgc01d_compose_two_text_lines_and_emit_band:
    ld hl,print_band_upper_line
    call tmgc01d_compose_text_and_illustration_line
    ld hl,print_band_lower_line
    call tmgc01d_compose_text_and_illustration_line
    jp tmgc01d_transpose_and_emit_print_band_entry

tmgc01d_transpose_and_emit_24_row_band:
    ld de,print_band_upper_line
    ld b,$18

tmgc01d_transpose_next_64_byte_row_chunk:
    push bc
    call tmgc01d_transpose_64_byte_chunk_to_pin_planes
    pop bc
    djnz tmgc01d_transpose_next_64_byte_row_chunk
    ret

tmgc01d_emit_blank_print_bands:
    and a
    ret z
    ld b,a

tmgc01d_emit_next_blank_band:
    push bc
    call tmgc01d_emit_next_pin_plane_group
    pop bc
    djnz tmgc01d_emit_next_blank_band
    ret

tmgc01d_render_header_or_footer_band:
    push ix
    ld de,edit_line_buffer
    ld bc,$0080
    ldir                                       ; copy the stored header/footer cells into the editable line buffer
    ld hl,print_band_upper_line
    ld de,$7601
    ld bc,$0640
    ld (hl),$00
    ldir                                       ; clear the complete print-band workspace by propagating the zero byte
    call tmgc01d_substitute_page_number_markers
    ld hl,print_band_upper_line
    call tmgc01d_rasterize_decoded_line_for_printing
    pop ix
    jp tmgc01d_transpose_and_emit_print_band_entry

tmgc01d_print_one_physical_page:
    call tmgc01d_advance_and_format_page_number
    ld hl,page_header_line
    call tmgc01d_render_header_or_footer_band
    ld a,(page_header_to_text_space)
    call tmgc01d_emit_blank_print_bands
    ld a,(page_double_lines)
    ld b,a

tmgc01d_print_next_body_band:
    push bc
    call tmgc01d_compose_two_text_lines_and_emit_band
    pop bc
    ld a,(print_job_active_flag)
    and a
    ret z
    djnz tmgc01d_print_next_body_band
    ld a,(page_text_to_footer_space)
    call tmgc01d_emit_blank_print_bands
    ld hl,page_footer_line
    call tmgc01d_render_header_or_footer_band
    ld a,(page_inter_page_skip)
    or a
    jp z,tmgc01d_emit_next_pin_plane_group
    jp tmgc01d_emit_blank_print_bands
    defb $00,$00

tmgc01d_initialise_document_print_job:
    call tmgc01d_relocate_wrapped_machine_stack

tmgc01d_prepare_common_print_state:
    ld hl,(last_document_line_index)
    inc hl
    ld (remaining_logical_lines),hl
    ld hl,illustration_filename_cache
    ld b,$0A

tmgc01d_clear_illustration_filename_cache:
    ld (hl),$00
    inc hl
    djnz tmgc01d_clear_illustration_filename_cache
    ld hl,$FFFF
    ld a,l
    ld (print_job_active_flag),a
    ld (current_print_line_number),hl
    ld hl,(page_first_number)
    dec hl
    ld (running_page_and_skip_word),hl
    ld ix,(document_start)
    call tmgc01d_open_printer_entry

tmgc01d_reset_pin_plane_pass_state:
    ld a,(printer_pin_count)
    ld (pin_rows_until_plane_group_emit),a
    xor a
    ld (pin_plane_nonzero_accumulator),a
    ret

tmgc01d_relocate_wrapped_machine_stack:
    ld de,$7CFF
    ld hl,$FFFF
    ld bc,$0100
    lddr                                       ; move the prepared span backward without overlap damage
    ld hl,$7D00
    add hl,sp
    ld sp,hl
    ret

tmgc01d_emit_next_pin_plane_group:
    ld a,(pin_plane_nonzero_accumulator)
    or a
    jr nz,tmgc01d_emit_configured_printer_passes
    call tmgc01d_reset_pin_plane_pass_state

tmgc01d_emit_blank_plane_group_terminator:
    ld hl,(printer_end_crlf_pointer)
    call tmgc01d_emit_length_prefixed_control_sequence

tmgc01d_poll_space_to_abort_printing:
    ld a,$7F
    in a,($FE)                                 ; test SPACE while preserving the printer transaction state
    rra
    ret c
    xor a
    ld (remaining_logical_lines),a
    ld (remaining_logical_lines_high),a
    ld (print_job_active_flag),a
    ret

tmgc01d_emit_configured_printer_passes:
    push de
    ld a,(printer_pass_count)
    ld d,a

tmgc01d_emit_next_printer_pass:
    call tmgc01d_poll_space_to_abort_printing
    jr nc,tmgc01d_finish_configured_printer_passes
    ld hl,(printer_line_graphics_begin_pointer)
    call tmgc01d_emit_length_prefixed_control_sequence
    ld hl,(printer_left_graphics_margin)
    call tmgc01d_emit_zero_padding
    ld hl,transposed_pin_plane_buffer
    ld bc,(printer_graphics_width)

tmgc01d_emit_next_transposed_byte:
    ld e,(hl)
    inc hl
    ld a,(pin_rows_until_plane_group_emit)
    inc a
    jr tmgc01d_finish_selected_pin_shift

tmgc01d_shift_byte_to_selected_pin_plane:
    sla e

tmgc01d_finish_selected_pin_shift:
    dec a
    jr nz,tmgc01d_shift_byte_to_selected_pin_plane
    ld a,e
    call tmgc01d_emit_transformed_raster_byte_entry
    dec bc
    ld a,b
    or c
    jr nz,tmgc01d_emit_next_transposed_byte
    ld hl,(printer_right_graphics_margin)
    call tmgc01d_emit_zero_padding
    ld hl,(printer_carriage_return_pointer)
    call tmgc01d_emit_length_prefixed_control_sequence
    dec d
    jr nz,tmgc01d_emit_next_printer_pass
    call tmgc01d_reset_pin_plane_pass_state
    ld hl,(printer_line_feed_pointer)
    call tmgc01d_emit_length_prefixed_control_sequence

tmgc01d_finish_configured_printer_passes:
    pop de
    ret

tmgc01d_emit_zero_padding:
    jr tmgc01d_test_zero_padding_complete

tmgc01d_emit_next_zero_padding_byte:
    xor a
    call tmgc01d_emit_transformed_raster_byte_entry
    dec hl

tmgc01d_test_zero_padding_complete:
    ld a,h
    or l
    jr nz,tmgc01d_emit_next_zero_padding_byte
    ret

tmgc01d_emit_length_prefixed_control_sequence:
    ld a,(hl)
    or a
    ret z
    push bc
    ld b,a

tmgc01d_emit_next_control_sequence_byte:
    inc hl
    ld a,(hl)
    rst $10
    djnz tmgc01d_emit_next_control_sequence_byte
    pop bc
    ret

tmgc01d_print_selected_block_transaction:
    call validate_defined_block
    ret c
    call tmgc01d_prepare_common_print_state
    ld de,(block_start_pointer)
    ld hl,(block_end_pointer)
    push hl
    push de
    and a
    sbc hl,de
    inc hl
    ld (remaining_logical_lines),hl
    ld de,(block_start_pointer)
    dec de
    ld (current_print_line_number),de
    inc de
    call move_viewport_to_line                       ; reanchor the document window at the requested line
    call clear_block_selection                       ; remove session-local block bounds before the modal operation
    defb $DD

; Sequential execution includes the preceding DD prefix and therefore loads
; IX from viewport_line_pointer.  Entering here omits the prefix and loads HL;
; the installation sweep intentionally uses that overlapping interpretation.
tmgc01d_selected_block_viewport_overlap_entry:
    ld hl,(viewport_line_pointer)
    call tmgc01d_relocate_wrapped_machine_stack
    call tmgc01d_print_continuous_page_loop
    pop de
    pop hl
    ld (block_start_pointer),de
    ld (block_end_pointer),hl
    jp finish_print_job_and_return_to_editor

tmgc01d_print_continuous_document:
    call tmgc01d_initialise_document_print_job

tmgc01d_print_continuous_page_loop:
    call tmgc01d_print_one_physical_page
    ld hl,(remaining_logical_lines)
    ld a,h
    or l
    jr nz,tmgc01d_print_continuous_page_loop
    defb $C3,$AA

; This byte is the high operand of the preceding JP on the normal print path,
; but an installation-time caller enters it as OR A to clear carry.
tmgc01d_clear_carry_overlap_before_single_sheet_entry:
    or a

tmgc01d_print_single_sheets:
    call tmgc01d_initialise_document_print_job

tmgc01d_print_single_sheet_page_loop:
    call tmgc01d_print_one_physical_page
    call read_key                                    ; wait for one normalized editor key
    ld hl,(remaining_logical_lines)
    ld a,h
    or l
    jr nz,tmgc01d_print_single_sheet_page_loop

tmgc01d_finish_print_job_through_close_vector:
    jp tmgc01d_close_printer_entry

tmgc01d_substitute_page_number_markers:
    ld b,$40
    ld hl,header_footer_buffer_end
    ld a,(hl)
    cp $23
    call z,tmgc01d_replace_hash_run_with_page_digits
    dec hl
    dec hl
    defb $10

; Normal page-marker scanning reaches these bytes as the operand and body of
; DJNZ; the installation sweep enters one byte later as OR $C9.
tmgc01d_force_nonzero_accumulator_overlap_entry:
    or $C9

tmgc01d_replace_hash_run_with_page_digits:
    ld de,formatted_page_number_units

tmgc01d_copy_previous_page_digit:
    ld a,(de)
    ld (hl),a
    dec de
    dec hl

; Alternate entry into the second DEC HL of the reverse page-marker scan.
tmgc01d_single_cell_reverse_step_overlap_entry:
    dec hl
    dec b
    jr z,tmgc01d_unwind_page_marker_replacement_at_buffer_start
    ld a,(hl)
    cp $23
    jr z,tmgc01d_copy_previous_page_digit
    ret

tmgc01d_unwind_page_marker_replacement_at_buffer_start:
    pop hl
    ret
    defb $54,$45,$00,$00

tmgc01d_advance_and_format_page_number:
    ld hl,(running_page_and_skip_word)
    inc hl
    ld (running_page_and_skip_word),hl
    ld h,$00
    push ix
    ld ix,formatted_page_number_tens
    ld a,$02
    call format_unsigned_decimal
    pop ix
    ret

tmgc01d_open_printer_channel:
    ld a,$03
    call rom_open_channel                            ; select the Spectrum output channel required by the print phase
    ld hl,(printer_pinit_pointer)
    jp tmgc01d_emit_length_prefixed_control_sequence

tmgc01d_close_printer_and_restore_machine:
    ld hl,(printer_close_pointer)
    call tmgc01d_emit_length_prefixed_control_sequence
    ld hl,$7CFF
    ld de,$FFFF
    ld bc,$0100
    lddr                                       ; move the prepared span backward without overlap damage
    ld hl,$8300
    add hl,sp
    ld sp,hl
    ld a,$02
    jp rom_open_channel

tmgc01d_transform_and_send_printer_byte:
    push bc
    ld c,a
    ld a,(printer_rotate_seed)
    or a
    jr z,tmgc01d_apply_printer_output_masks

tmgc01d_reverse_printer_byte_bits:
    rrc c
    rla
    jr nc,tmgc01d_reverse_printer_byte_bits
    ld c,a

tmgc01d_apply_printer_output_masks:
    ld a,(printer_forced_bits)
    or c
    ld c,a
    ld a,(printer_xor_mask)
    xor c
    ld c,a
    rst $10
    ld a,(printer_duplicate_byte_flag)
    or a
    jr z,tmgc01d_finish_printer_byte_output
    ld a,c
    rst $10

tmgc01d_finish_printer_byte_output:
    pop bc
    ret
    defb $01,$08,$00,$01,$0D,$01,$0A,$01,$0A,$01,$0F,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $48,$BB,$4A,$BB,$00,$00,$E0,$01,$00,$00,$4B,$BB,$4D,$BB,$4F,$BB
    defb $07,$02,$80,$00,$00,$01,$51,$BB
