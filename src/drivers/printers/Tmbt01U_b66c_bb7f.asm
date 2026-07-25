; TextMachine 3.0D — BT-100 / alternate interface
; Address range: $B66C-$BB7F (1300 bytes)
; Historical module Tmbt01U; exact load range $B66C-$BB7F.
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
bt100_timing_delay                             equ $B797
illustration_filename_cache                    equ $B7B0
remaining_logical_lines                        equ $B7BE
saved_print_stack                              equ $B7C0
empty_decoded_line                             equ $B84F
decoded_line_layout_flags                      equ $B857
current_band_line_pointer                      equ $B88C
illustration_source_offset_table               equ $B88E
current_illustration_scanline_pointer          equ $B89C
current_print_line_number                      equ $B99A
formatted_page_number_tens                     equ $BA4D
formatted_page_number_units                    equ $BA4E
running_page_and_skip_word                     equ $BA4F
bt100_high_then_low_wait_entry                 equ $BAAE
bt100_alternate_wait_overlap_entry             equ $BAB9
bt100_selected_rotation_opcode                 equ $BB42
bt100_bit_wait_call_operand                    equ $BB45
page_header_to_text_space                      equ $BE08
page_text_to_footer_space                      equ $BE09
page_double_lines                              equ $BE0A
page_first_number                              equ $BE0B
page_inter_page_skip                           equ $BE0C
page_header_line                               equ $BE0D
page_footer_line                               equ $BE8D
transposed_pin_plane_buffer                    equ $FDE8
; End semantic aliases.

tmbt01u_configure_bt100_timing_delay:
    jp tmbt01u_conditional_overlay_probe_entry
    defb $00,$04,$04,$04,$04,$00,$04,$00,$00,$AA,$AE,$0A,$0A,$0E,$0A,$00
    defb $00,$4A,$E2,$84,$E4,$28,$EA,$40,$00,$42,$A2,$44,$60,$A0,$60,$00
    defb $00,$28,$44,$44,$44,$44,$28,$00,$00,$00,$A4,$44,$EE,$44,$A4,$00
    defb $00,$00,$00,$00,$0E,$40,$40,$80,$00,$02,$02,$04,$04,$68,$68,$00
    defb $00,$44,$AC,$A4,$A4,$A4,$4E,$00,$00,$4C,$A2,$24,$42,$8A,$E4,$00
    defb $00,$2E,$68,$AC,$A2,$EA,$24,$00,$00,$6E,$82,$C4,$A4,$A4,$44,$00
    defb $00,$44,$AA,$4A,$A6,$A2,$4C,$00,$00,$00,$04,$40,$00,$04,$44,$08
    defb $00,$00,$20,$4E,$80,$4E,$20,$00,$00,$04,$8A,$42,$24,$40,$84,$00
    defb $00,$44,$AA,$EA,$EE,$8A,$6A,$00,$00,$C4,$AA,$C8,$A8,$AA,$C4,$00
    defb $00,$CE,$A8,$AC,$A8,$A8,$CE,$00,$00,$EE,$8A,$C8,$8E,$8A,$8E,$00
    defb $00,$AE,$A4,$E4,$A4,$A4,$AE,$00,$00,$2A,$2A,$2C,$AA,$AA,$4A,$00
    defb $00,$8A,$8E,$8E,$8A,$8A,$EA,$00,$00,$CE,$AA,$AA,$AA,$AA,$AE,$00
    defb $00,$CE,$AA,$AA,$CA,$8A,$8E,$02,$00,$C6,$A8,$A4,$C2,$A2,$AC,$00
    defb $00,$EA,$4A,$4A,$4A,$4A,$4E,$00,$00,$AA,$AA,$AA,$AE,$AE,$4A,$00
    defb $00,$AA,$AA,$4A,$44,$A4,$A4,$00,$00,$E6,$24,$44,$44,$84,$E6,$00
    defb $00,$8C,$84,$44,$44,$24,$2C,$00,$00,$40,$E0,$40,$40,$40,$40,$0E
    defb $00,$20,$4E,$42,$EE,$4A,$EE,$00,$00,$80,$8E,$E8,$A8,$A8,$EE,$00
    defb $00,$20,$2E,$EA,$AE,$A8,$EE,$00,$00,$60,$4E,$EA,$4A,$4E,$42,$0E
    defb $00,$84,$80,$EC,$A4,$A4,$AE,$00,$64

tmbt01u_print_continuous_entry:
    jp tmbt01u_print_continuous_document

tmbt01u_print_single_sheets_entry:
    jp tmbt01u_print_single_sheets

tmbt01u_emit_end_crlf_entry:
    jp tmbt01u_emit_blank_plane_group_terminator

tmbt01u_printer_noop_entry:
    jp tmbt01u_bt100_noop_return

tmbt01u_emit_transformed_raster_byte_entry:
    jp tmbt01u_bt100_noop_return

tmbt01u_open_printer_entry:
    jp tmbt01u_initialise_bt100_interface

tmbt01u_close_printer_entry:
    jp tmbt01u_bt100_noop_return

tmbt01u_transpose_and_emit_print_band_entry:
    jp tmbt01u_emit_bt100_twelve_row_print_band
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$53,$43,$52,$30,$00,$00
    defb $D6

; The selected-block vector deliberately begins in the high byte of
; saved_print_stack.  Its initial zero is a NOP; the transaction stores
; SP only after that byte has already dispatched through the following JP.
tmbt01u_print_selected_block_entry:
    ld e,l
    jp tmbt01u_print_selected_block_transaction

tmbt01u_restore_preserved_print_context:
    pop ix
    pop hl
    pop de
    pop bc
    ret

tmbt01u_emit_blank_band_preserving_context:
    push bc
    push de
    push hl
    push ix
    call tmbt01u_emit_end_crlf_entry
    jr tmbt01u_restore_preserved_print_context

tmbt01u_advance_de_one_print_row:
    ex de,hl
    call tmbt01u_add_print_row_stride_to_hl
    ex de,hl
    ret

tmbt01u_add_print_row_stride_to_hl:
    push de
    ld de,$0040
    add hl,de
    pop de
    ret

tmbt01u_poll_space_and_abort_bt100_job:
    push af
    ld a,$7F
    in a,($FE)                                 ; test SPACE while preserving the printer transaction state
    bit 0,a
    jr z,tmbt01u_abort_bt100_job_and_restore_stack
    pop af
    ret

tmbt01u_abort_bt100_job_and_restore_stack:
    call tmbt01u_abort_bt100_output
    defb $ED,$7B

tmbt01u_conditional_overlay_probe_entry:
    ret nz
    or a
    ret
    defb $C3,$CB,$B7

tmbt01u_save_twelve_scratch_scanlines:
    call tmbt01u_prepare_scratch_scanline_transfer

tmbt01u_save_next_scratch_scanline:
    ld a,(hl)
    ld (de),a
    inc de
    call next_bitmap_scanline
    djnz tmbt01u_save_next_scratch_scanline
    ret

tmbt01u_restore_twelve_scratch_scanlines:
    call tmbt01u_prepare_scratch_scanline_transfer

tmbt01u_restore_next_scratch_scanline:
    ld a,(de)
    ld (hl),a
    inc de
    call next_bitmap_scanline
    djnz tmbt01u_restore_next_scratch_scanline

tmbt01u_prepare_scratch_scanline_transfer:
    ld hl,screen_bitmap_base
    ld de,scratch_scanline_backup
    ld b,$0C

tmbt01u_bt100_noop_return:
    ret

tmbt01u_render_one_styled_cell_into_print_band:
    push bc
    push hl
    ld hl,screen_bitmap_base
    call render_styled_character                     ; synthesize the selected font/style row into the print or display raster
    pop de
    push de
    ld hl,screen_bitmap_base
    ld b,$0C

tmbt01u_copy_rendered_cell_scanlines:
    ld a,(hl)
    ld (de),a
    call next_bitmap_scanline
    call tmbt01u_advance_de_one_print_row
    djnz tmbt01u_copy_rendered_cell_scanlines
    pop hl
    pop bc
    ret

tmbt01u_rasterize_decoded_line_for_printing:
    push ix
    ld ix,edit_line_buffer
    push hl
    call tmbt01u_save_twelve_scratch_scanlines
    pop hl
    ld b,$40

tmbt01u_rasterize_next_decoded_cell:
    call tmbt01u_render_one_styled_cell_into_print_band
    inc hl
    inc ix
    inc ix
    djnz tmbt01u_rasterize_next_decoded_cell
    pop ix
    jr tmbt01u_restore_twelve_scratch_scanlines
    defb $0D,$0D

tmbt01u_select_empty_decoded_line:
    ld ix,empty_decoded_line
    jr tmbt01u_decode_next_document_line
    defb $00

tmbt01u_compose_text_and_illustration_line:
    push hl
    ld hl,(remaining_logical_lines)
    ld a,h
    or l
    jr z,tmbt01u_select_empty_decoded_line
    dec hl
    ld (remaining_logical_lines),hl

tmbt01u_decode_next_document_line:
    ld de,(current_print_line_number)
    inc de
    ld (current_print_line_number),de
    call decode_line_and_classify_layout             ; recover both line cells and block/picture/page flags
    ld (decoded_line_layout_flags),a
    pop hl
    push hl
    push ix
    ld (current_band_line_pointer),hl
    call tmbt01u_rasterize_decoded_line_for_printing
    ld a,(decoded_line_layout_flags)
    bit 4,a
    jr nz,tmbt01u_load_or_reuse_illustration_screen
    bit 3,a
    jr nz,tmbt01u_overlay_illustration_raster

tmbt01u_finish_composed_line:
    pop ix
    pop hl
    ret
    defb $00,$79,$00,$40,$00,$40,$80,$48,$00,$40,$10,$40,$80,$48,$90,$48
    defb $00,$00

tmbt01u_load_or_reuse_illustration_screen:
    ld ix,(current_illustration_record_pointer)
    ld a,(ix+0)
    and a
    jr z,tmbt01u_finish_composed_line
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

tmbt01u_compare_and_refresh_cached_filename:
    ld a,(de)
    sub (hl)
    or c
    ld c,a
    ld a,(hl)
    ld (de),a
    inc hl
    inc de
    djnz tmbt01u_compare_and_refresh_cached_filename
    ld a,c
    and a
    jr z,tmbt01u_overlay_illustration_raster
    ld hl,illustration_filename_cache
    ld de,screen_bitmap_base
    ld bc,$1B00
    call prepare_load_operation                      ; publish the destination and maximum length for the BASIC LOAD bridge

tmbt01u_overlay_illustration_raster:
    ld ix,(current_illustration_record_pointer)
    ld e,(ix+4)
    ld d,$00
    ld hl,(current_band_line_pointer)
    add hl,de
    ex de,hl
    ld hl,(current_illustration_scanline_pointer)
    ld b,$0C

tmbt01u_overlay_next_illustration_scanline:
    push hl
    push de
    push bc
    ld b,(ix+5)

tmbt01u_copy_illustration_scanline_bytes:
    ld a,(hl)
    ld (de),a
    inc hl
    inc de
    djnz tmbt01u_copy_illustration_scanline_bytes
    pop bc
    pop de
    pop hl
    call next_bitmap_scanline
    call tmbt01u_advance_de_one_print_row
    djnz tmbt01u_overlay_next_illustration_scanline
    ld (current_illustration_scanline_pointer),hl
    jp tmbt01u_finish_composed_line

tmbt01u_compose_two_text_lines_and_emit_band:
    ld hl,print_band_upper_line
    call tmbt01u_compose_text_and_illustration_line
    ld hl,print_band_lower_line
    call tmbt01u_compose_text_and_illustration_line
    jp tmbt01u_transpose_and_emit_print_band_entry

tmbt01u_emit_bt100_twelve_row_print_band:
    push ix
    ld ix,print_band_upper_line
    ld b,$0C

tmbt01u_emit_next_bt100_raster_row:
    push ix
    push bc
    call tmbt01u_emit_bt100_raster_row
    pop bc
    pop ix
    ld de,$0080
    add ix,de
    djnz tmbt01u_emit_next_bt100_raster_row
    pop ix
    ret

tmbt01u_emit_blank_bt100_bands:
    and a
    ret z
    ld b,a

tmbt01u_emit_next_blank_bt100_band:
    call tmbt01u_emit_blank_band_preserving_context
    djnz tmbt01u_emit_next_blank_bt100_band
    ret

tmbt01u_render_header_or_footer_band:
    push ix
    ld de,edit_line_buffer
    ld bc,$0080
    ldir                                       ; copy the stored header/footer cells into the editable line buffer
    ld hl,print_band_upper_line
    ld de,$7601
    ld bc,$0640
    ld (hl),$00
    ldir                                       ; clear the complete print-band workspace by propagating the zero byte
    call tmbt01u_substitute_page_number_markers
    ld hl,print_band_upper_line
    call tmbt01u_rasterize_decoded_line_for_printing
    pop ix
    jp tmbt01u_transpose_and_emit_print_band_entry

tmbt01u_print_one_physical_page:
    di                                         ; protect the timing-critical printer transaction
    call tmbt01u_wait_for_bt100_ready_or_abort
    call tmbt01u_advance_and_format_page_number
    ld hl,page_header_line
    call tmbt01u_render_header_or_footer_band
    ld a,(page_header_to_text_space)
    call tmbt01u_emit_blank_bt100_bands
    ld a,(page_double_lines)
    ld b,a

tmbt01u_print_next_body_band:
    push bc
    call tmbt01u_compose_two_text_lines_and_emit_band
    pop bc
    djnz tmbt01u_print_next_body_band
    ld a,(page_text_to_footer_space)
    call tmbt01u_emit_blank_bt100_bands
    ld hl,page_footer_line
    call tmbt01u_render_header_or_footer_band
    ld a,(page_inter_page_skip)
    call tmbt01u_emit_blank_bt100_bands
    ei                                         ; restore interrupts after the printer transaction
    ret
    defb $0D,$00

tmbt01u_initialise_document_print_job:
    ld hl,(last_document_line_index)
    inc hl
    ld (remaining_logical_lines),hl
    ld hl,illustration_filename_cache
    ld b,$0A

tmbt01u_clear_illustration_filename_cache:
    ld (hl),$00
    inc hl
    djnz tmbt01u_clear_illustration_filename_cache
    ld hl,$FFFF
    ld (current_print_line_number),hl
    ld hl,(page_first_number)
    dec hl
    ld (running_page_and_skip_word),hl
    ld ix,(document_start)
    jp tmbt01u_open_printer_entry

tmbt01u_print_selected_block_transaction:
    ld (saved_print_stack),sp
    call validate_defined_block
    ret c
    call tmbt01u_initialise_document_print_job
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
    ld ix,(viewport_line_pointer)
    call tmbt01u_print_continuous_page_loop
    pop de
    pop hl
    ld (block_start_pointer),de
    ld (block_end_pointer),hl
    jp finish_print_job_and_return_to_editor

tmbt01u_print_continuous_document:
    ld (saved_print_stack),sp
    call tmbt01u_initialise_document_print_job

tmbt01u_print_continuous_page_loop:
    call tmbt01u_print_one_physical_page
    ld hl,(remaining_logical_lines)
    ld a,h
    or l
    jr nz,tmbt01u_print_continuous_page_loop
    jp tmbt01u_close_printer_entry

tmbt01u_print_single_sheets:
    ld (saved_print_stack),sp
    call tmbt01u_initialise_document_print_job

tmbt01u_print_single_sheet_page_loop:
    call tmbt01u_print_one_physical_page
    call read_key                                    ; wait for one normalized editor key
    ld hl,(remaining_logical_lines)
    ld a,h
    or l
    jr nz,tmbt01u_print_single_sheet_page_loop
    jp tmbt01u_close_printer_entry

tmbt01u_substitute_page_number_markers:
    ld b,$40
    ld hl,header_footer_buffer_end

tmbt01u_scan_previous_header_footer_cell:
    ld a,(hl)
    cp $23
    call z,tmbt01u_replace_hash_run_with_page_digits
    dec hl
    dec hl
    djnz tmbt01u_scan_previous_header_footer_cell
    ret

tmbt01u_replace_hash_run_with_page_digits:
    ld de,formatted_page_number_units

tmbt01u_copy_previous_page_digit:
    ld a,(de)
    ld (hl),a
    dec de
    dec hl
    dec hl
    dec b
    jr z,tmbt01u_unwind_page_marker_replacement_at_buffer_start
    ld a,(hl)
    cp $23
    jr z,tmbt01u_copy_previous_page_digit
    ret

tmbt01u_unwind_page_marker_replacement_at_buffer_start:
    pop hl
    ret
    defb $20,$31,$01,$08

tmbt01u_advance_and_format_page_number:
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

; Alternate 8255 BT-100 handshake.  Port $7F carries control pulses;
; port $5F supplies READY on bit 5, ROW-STEP acknowledgement on bit 4
; and the bit-cell phase on bit 7.
tmbt01u_initialise_bt100_interface:
    ld a,$98
    out ($7F),a                                ; configure the alternate 8255 for BT-100 handshaking
    ld a,$FF
    out ($5F),a                                ; place the alternate output latch in its idle state
    di                                         ; protect the timing-critical printer transaction
    ret

tmbt01u_wait_for_bt100_ready_or_abort:
    in a,($5F)                                 ; sample the BT-100 READY input
    and $20
    jr nz,tmbt01u_release_bt100_ready_strobe
    ld a,$06
    out ($7F),a                                ; assert the ready-request control while waiting
    call tmbt01u_poll_space_and_abort_bt100_job
    jr tmbt01u_wait_for_bt100_ready_or_abort

tmbt01u_release_bt100_ready_strobe:
    ld a,$07
    out ($7F),a                                ; release the ready-request control
    ret

tmbt01u_pulse_bt100_row_step:
    ld a,$04
    out ($7F),a                                ; assert one mechanical row-step pulse

tmbt01u_wait_for_bt100_row_step_low:
    in a,($5F)                                 ; wait for the row-step acknowledgement edge
    and $10
    jr nz,tmbt01u_wait_for_bt100_row_step_low

tmbt01u_wait_for_bt100_row_step_high:
    in a,($5F)                                 ; wait for the row-step acknowledgement edge
    and $10
    jr z,tmbt01u_wait_for_bt100_row_step_high
    ld a,$05
    out ($7F),a                                ; release the mechanical row-step pulse
    jp tmbt01u_poll_space_and_abort_bt100_job

tmbt01u_emit_blank_plane_group_terminator:
    ld b,$08

tmbt01u_emit_next_blank_plane_pulse:
    call tmbt01u_pulse_bt100_row_step
    djnz tmbt01u_emit_next_blank_plane_pulse
    ret

tmbt01u_toggle_bt100_data_strobe:
    ld a,$00
    out ($7F),a                                ; drive the data strobe low
    ld a,$01
    out ($7F),a                                ; return the data strobe high
    ret

tmbt01u_wait_for_bt100_high_then_low:
    call tmbt01u_wait_for_bt100_phase_high

tmbt01u_wait_for_bt100_phase_low:
    in a,($5F)                                 ; sample the BT-100 bit-cell phase input
    and $80
    jr nz,tmbt01u_wait_for_bt100_phase_low
    jr tmbt01u_delay_bt100_handshake
    defb $CD,$B1,$BA

tmbt01u_wait_for_bt100_phase_high:
    in a,($5F)                                 ; sample the BT-100 bit-cell phase input
    and $80
    jr z,tmbt01u_wait_for_bt100_phase_high
    jr tmbt01u_delay_bt100_handshake

tmbt01u_scan_for_nonzero_raster_byte:
    ld b,$3C

tmbt01u_scan_next_raster_byte:
    ld a,(hl)
    inc hl
    and a
    ret nz
    djnz tmbt01u_scan_next_raster_byte
    ret

tmbt01u_abort_bt100_output:
    ld a,$FF
    out ($5F),a                                ; place the alternate output latch in its idle state
    ei                                         ; restore interrupts after the printer transaction
    ret

tmbt01u_wait_for_bt100_handshake_clear:
    in a,($5F)                                 ; wait until both phase-handshake inputs are inactive
    and $C0
    jr nz,tmbt01u_wait_for_bt100_handshake_clear

tmbt01u_delay_bt100_handshake:
    push bc
    ld a,(bt100_timing_delay)
    ld b,a

tmbt01u_delay_next_bt100_cycle:
    djnz tmbt01u_delay_next_bt100_cycle
    pop bc
    ret

tmbt01u_emit_bt100_raster_row:
    push ix
    pop hl
    call tmbt01u_scan_for_nonzero_raster_byte
    jr nz,tmbt01u_emit_nonblank_bt100_raster_row
    ld de,$0004
    add hl,de
    call tmbt01u_scan_for_nonzero_raster_byte
    jr nz,tmbt01u_emit_nonblank_bt100_raster_row
    call tmbt01u_pulse_bt100_row_step
    jp tmbt01u_pulse_bt100_row_step

tmbt01u_emit_nonblank_bt100_raster_row:
    ld a,$02
    out ($7F),a                                ; select the forward raster-bit transfer phase
    call tmbt01u_wait_for_bt100_handshake_clear
    push ix
    ld hl,bt100_alternate_wait_overlap_entry
    ld de,$0001
    ld a,$07
    call tmbt01u_configure_bt100_bitstream_pass
    ld a,$03
    out ($7F),a                                ; latch the forward transfer before the row step
    call tmbt01u_pulse_bt100_row_step
    ld a,$06
    out ($7F),a                                ; select the reverse raster-bit transfer phase
    call tmbt01u_wait_for_bt100_handshake_clear
    pop ix
    ld de,$007B
    add ix,de
    ld hl,tmbt01u_wait_for_bt100_high_then_low ; use a high-to-low phase transition for the reverse bit pass
    ld de,$FFFF
    ld a,$0F
    call tmbt01u_configure_bt100_bitstream_pass
    ld a,$07
    out ($7F),a                                ; release the reverse transfer phase
    jp tmbt01u_pulse_bt100_row_step

tmbt01u_configure_bt100_bitstream_pass:
    ld (bt100_bit_wait_call_operand),hl
    ld (tmbt01u_rotate_and_emit_next_bt100_bit),a ; patch RLCA/RRCA to choose forward or reverse bit order
    ld b,$3C

tmbt01u_emit_next_bt100_column:
    push bc
    ld b,$08
    ld a,(ix+0)

tmbt01u_rotate_and_emit_next_bt100_bit:
    rrca
    push af
    call tmbt01u_wait_for_bt100_high_then_low
    pop af
    push af
    call c,tmbt01u_toggle_bt100_data_strobe
    call tmbt01u_poll_space_and_abort_bt100_job
    pop af
    djnz tmbt01u_rotate_and_emit_next_bt100_bit
    add ix,de
    pop bc
    djnz tmbt01u_emit_next_bt100_column
    ret
    defb $BD,$79,$3D,$20,$05,$CD,$8F,$BD,$30,$03,$CD,$9D,$BE,$CD,$EA,$BD
    defb $2A,$09,$B9,$CD,$DA,$BD,$22,$09,$B9,$21,$0C,$B9,$35,$F0,$34,$21
    defb $A0,$5A,$11,$C0,$5A,$01,$A0,$02
