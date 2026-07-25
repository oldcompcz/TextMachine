; TextMachine 3.0D — generic printer and illustration-printing slot
; Address range: $B66C-$BB7F (1,300 bytes)
; The shared compositor builds one $0600-byte physical Dline at $7600:
; 24 raster rows × 64 bytes, representing two 8×12 logical text lines.
; Styled text is rendered first; an intersecting ScreenMachine slice then
; overwrites its reserved rectangle before the mechanism-specific emitter runs.
; Only statically proved instruction starts are promoted to mnemonics.
; The 3.0D manual and TMINSTAL define the configuration block at $BB68.

org $B66C



rom_open_channel equ $1601

; Install the selected low-level byte transmitter as Spectrum channel 3.
; The installer passes the module base on the stack; the routine derives
; its live output entry and patches the channel descriptor in CHANS.

install_channel_three_output:
    push bc
    ld a,$88
    out ($7F),a                                ; program the Didaktik 8255 control register
    ld a,$07
    out ($7F),a                                ; leave the Centronics STROBE line inactive
    pop hl
    ld bc,$001A
    add hl,bc
    ex de,hl
    ld bc,$000F
    ld hl,($5C4F)
    add hl,bc
    ld (hl),e
    inc hl
    ld (hl),d
    ret

didaktik_centronics_output_byte:
    ld b,a

wait_for_centronics_ready_or_break:
    ld a,$FE
    in a,($FE)                                 ; keep BREAK active while BUSY is asserted
    rra
    jr c,wait_for_centronics_busy_clear
    rst $08
    ld (de),a

wait_for_centronics_busy_clear:
    in a,($5F)                                 ; poll Centronics BUSY on port C bit 7
    bit 7,a
    jr nz,wait_for_centronics_ready_or_break
    ld a,b
    out ($1F),a                                ; latch the byte on the Centronics data port
    ld a,$06
    out ($7F),a                                ; program the Didaktik 8255 control register
    nop
    ld a,$07
    out ($7F),a
    ret

generic_driver_reserved:
; Reserved so model-specific printer overlays can replace the generic
; transmitter without moving the stable printer-slot ABI that follows.
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00

printer_control_sequence_buffer:
; Installer-populated, length-prefixed printer control sequences share
; this bounded workspace. Individual offsets are described by the
; configuration fields at the end of the slot.
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00

; Fixed printer-slot ABI.  The main editor calls only these vectors, so
; BT-100 and GAMACENTRUM overlays can replace the entire slot unchanged.

print_continuous_entry:
    jp print_continuous_document

print_single_sheets_entry:
    jp print_single_sheets

emit_end_crlf_entry:
    jp emit_blank_plane_group_terminator

printer_noop_entry:
    ret
    defb $00,$00

emit_transformed_raster_byte_entry:
    jp transform_and_send_printer_byte

open_printer_entry:
    jp open_printer_channel

close_printer_entry:
    jp close_printer_and_restore_machine

transpose_and_emit_print_band_entry:
    jp transpose_and_emit_24_row_band

illustration_filename_cache:
    defb $31,$32,$33,$34,$35,$36,$37,$38,$39,$30,$53,$43,$52,$30

remaining_logical_lines:
    defb $00

remaining_logical_lines_high:
    defb $00

print_job_active_flag:
    defb $00

print_selected_block_entry:
    jp print_selected_block_transaction

advance_de_one_print_row:
    ex de,hl
    call add_print_row_stride_to_hl
    ex de,hl
    ret

add_print_row_stride_to_hl:
    push de
    ld de,$0040
    add hl,de
    pop de
    ret

; Transpose one 64-byte raster row into eight serial pin-plane streams.
; B7F7 counts source rows until a complete 7/8-pin group is ready; B7F8
; accumulates whether any generated plane byte is nonzero. An all-blank
; group follows the driver's blank-line control path without losing
; the same pass/close discipline.
; After enough source chunks have filled one printer-head group, control
; jumps directly to the configured pass emitter.

transpose_64_byte_chunk_to_pin_planes:
    ld hl,$FDE8
    ld c,$40
    xor a
    ex af,af'

transpose_next_source_byte:
    ld b,$08
    ld a,(de)

transpose_next_source_bit:
    rla                                        ; move the next source pixel into carry
    rl (hl)                                    ; append that pixel to the current pin plane
    ex af,af'
    or (hl)
    ex af,af'
    inc hl
    djnz transpose_next_source_bit
    inc de
    dec c
    jr nz,transpose_next_source_byte
    ex af,af'
    ld (pin_plane_nonzero_accumulator),a   ; publish whether the completed pin-plane group contains any set bit
    ld a,(pin_rows_until_plane_group_emit) ; count one source raster row toward the configured 7/8-pin group
    dec a
    ld (pin_rows_until_plane_group_emit),a     ; store rows still needed for the current pin-plane group
    jp z,emit_next_pin_plane_group
    ret

pin_rows_until_plane_group_emit:
    defb $00

pin_plane_nonzero_accumulator:
    defb $00

; Preserve the scratch-screen bytes while one styled glyph is rendered
; through the display renderer, then restore them after extracting the
; twelve raster rows into the linear printer band.

save_twelve_scratch_scanlines:
    call prepare_scratch_scanline_transfer           ; set source and destination pointers for one twelve-row scratch copy

save_next_scratch_scanline:
    ld a,(hl)
    ld (de),a
    inc de
    call next_bitmap_scanline                        ; advance the raster pointer without changing its byte column
    djnz save_next_scratch_scanline
    ret

restore_twelve_scratch_scanlines:
    call prepare_scratch_scanline_transfer           ; set source and destination pointers for one twelve-row scratch copy

restore_next_scratch_scanline:
    ld a,(de)
    ld (hl),a
    inc de
    call next_bitmap_scanline                        ; advance the raster pointer without changing its byte column
    djnz restore_next_scratch_scanline

prepare_scratch_scanline_transfer:
    ld hl,$4000
    ld de,$7C9C
    ld b,$0C
    ret

; Render one character/style cell through the shared 8x12 WYSIWYG glyph
; routine, copy its twelve non-linear Spectrum scanlines into one column
; of the linear 64-byte print band, then restore the scratch screen.

render_one_styled_cell_into_print_band:
    push bc
    push hl
    ld hl,$4000
    call render_styled_character                     ; synthesize the selected font/style row into the print or display raster
    pop de
    push de
    ld hl,$4000
    ld b,$0C

copy_rendered_cell_scanlines:
    ld a,(hl)
    ld (de),a
    call next_bitmap_scanline                        ; advance the raster pointer without changing its byte column
    call advance_de_one_print_row                    ; move the destination to the next linear printer-raster row
    djnz copy_rendered_cell_scanlines
    pop hl
    pop bc
    ret

rasterize_decoded_line_for_printing:
    push ix
    ld ix,$917F
    push hl
    call save_twelve_scratch_scanlines
    pop hl
    ld b,$40

rasterize_next_decoded_cell:
    call render_one_styled_cell_into_print_band ; rasterize one styled text cell into the print band
    inc hl
    inc ix
    inc ix
    djnz rasterize_next_decoded_cell
    pop ix
    jr restore_twelve_scratch_scanlines

empty_decoded_line:
    defb $0D,$0D

select_empty_decoded_line:
    ld ix,empty_decoded_line                   ; point IX at empty decoded line
    jr decode_next_document_line

decoded_line_layout_flags:
    defb $00

; Decode one logical document line, rasterize all 64 styled cells and,
; when the line intersects an illustration record, replace the declared
; rectangle with twelve scanlines from the cached ScreenMachine screen.

compose_text_and_illustration_line:
    push hl
    ld hl,(remaining_logical_lines)            ; load remaining logical lines in the current page
    ld a,h
    or l
    jr z,select_empty_decoded_line
    dec hl
    ld (remaining_logical_lines),hl            ; store the updated remaining logical lines in the current page

decode_next_document_line:
    ld de,(current_print_line_number)          ; load current logical print-line number
    inc de
    ld (current_print_line_number),de          ; store the updated current logical print-line number
    call editor_decode_line_and_classify_layout
    ld (decoded_line_layout_flags),a           ; publish decoded line layout flags
    pop hl
    push hl
    push ix
    ld (current_band_line_pointer),hl          ; store the updated current line inside the printer band
    call rasterize_decoded_line_for_printing         ; render text cells into the twelve-row print scratch plane
    ld a,(decoded_line_layout_flags)           ; inspect decoded line layout flags
    bit 4,a
    jr nz,load_or_reuse_illustration_screen
    bit 3,a
    jr nz,overlay_illustration_raster

finish_composed_line:
    pop ix
    pop hl
    ret

current_band_line_pointer:
    defb $00,$00

illustration_source_offset_table:
    defb $00,$40,$00,$40,$80,$48,$00,$40,$10,$40,$80,$48,$90,$48

current_illustration_scanline_pointer:
    defb $00,$00

load_or_reuse_illustration_screen:
    ld ix,($94FF)
    ld a,(ix+0)
    and a
    jr z,finish_composed_line
    dec a
    ld l,a
    ld h,$00
    add hl,hl
    ld de,illustration_source_offset_table     ; point DE at illustration source offset table
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ld (current_illustration_scanline_pointer),hl ; store the updated current illustration scanline
    ld hl,($94FF)
    ld de,$0006
    add hl,de
    ld de,illustration_filename_cache          ; select last loaded illustration filename as the working area
    ld b,$0A
    ld c,$00

compare_and_refresh_cached_filename:
    ld a,(de)
    sub (hl)
    or c
    ld c,a
    ld a,(hl)
    ld (de),a
    inc hl
    inc de
    djnz compare_and_refresh_cached_filename
    ld a,c
    and a
    jr z,overlay_illustration_raster
    ld hl,illustration_filename_cache          ; select last loaded illustration filename as the working area
    ld de,$4000
    ld bc,$1B00
    call prepare_load                                ; prepare the shared BASIC LOAD transaction

overlay_illustration_raster:
    ld ix,($94FF)
    ld e,(ix+4)
    ld d,$00
    ld hl,(current_band_line_pointer)          ; load current line inside the printer band
    add hl,de
    ex de,hl
    ld hl,(current_illustration_scanline_pointer) ; load current illustration scanline
    ld b,$0C

overlay_next_illustration_scanline:
    push hl
    push de
    push bc
    ld b,(ix+5)

copy_illustration_scanline_bytes:
    ld a,(hl)
    ld (de),a
    inc hl
    inc de
    djnz copy_illustration_scanline_bytes
    pop bc
    pop de
    pop hl
    call next_bitmap_scanline                        ; advance the raster pointer without changing its byte column
    call advance_de_one_print_row                    ; move the destination to the next linear printer-raster row
    djnz overlay_next_illustration_scanline
    ld (current_illustration_scanline_pointer),hl ; store the updated current illustration scanline
    jp finish_composed_line

; Compose one physical Dline from two consecutive 12-dot logical lines
; in the 1,536-byte band at $7600 before pin-plane transposition.

compose_two_text_lines_and_emit_band:
    ld hl,$7600
    call compose_text_and_illustration_line          ; merge one logical text line with any reserved picture slice
    ld hl,$7900
    call compose_text_and_illustration_line          ; merge one logical text line with any reserved picture slice
    jp transpose_and_emit_print_band_entry

; Walk the 24 band rows as twenty-four 64-byte chunks and transpose each
; chunk into the printer's serial pin-plane workspace.

transpose_and_emit_24_row_band:
    ld de,$7600
    ld b,$18

transpose_next_64_byte_row_chunk:
    push bc
    call transpose_64_byte_chunk_to_pin_planes ; transpose one raster row into printer pin planes
    pop bc
    djnz transpose_next_64_byte_row_chunk
    ret

emit_blank_print_bands:
    and a
    ret z
    ld b,a

emit_next_blank_band:
    push bc
    call emit_next_pin_plane_group
    pop bc
    djnz emit_next_blank_band
    ret

render_header_or_footer_band:
    push ix
    ld de,$917F
    ld bc,$0080
    ldir                                       ; copy the stored header/footer cells into the active line buffer
    ld hl,$7600
    ld de,$7601
    ld bc,$0640
    ld (hl),$00
    ldir                                       ; clear the full print-band workspace by propagating the leading zero
    call substitute_page_number_markers              ; replace the current # run with formatted page digits
    ld hl,$7600
    call rasterize_decoded_line_for_printing         ; render text cells into the twelve-row print scratch plane
    pop ix
    jp transpose_and_emit_print_band_entry

; Print one physical page: page-number substitution, header, top gap,
; configured body bands, bottom gap, footer and inter-page skip.

print_one_physical_page:
    call advance_and_format_page_number              ; increment the logical page and refresh its decimal digits
    ld hl,$BE0D
    call render_header_or_footer_band                ; expand the fixed page field and emit its twelve-row band
    ld a,($BE08)
    call emit_blank_print_bands                      ; feed the configured number of empty eight-dot bands
    ld a,($BE0A)
    ld b,a

print_next_body_band:
    push bc
    call compose_two_text_lines_and_emit_band
    pop bc
    ld a,(print_job_active_flag)               ; inspect print-job active flag
    and a
    ret z
    djnz print_next_body_band
    ld a,($BE09)
    call emit_blank_print_bands                      ; feed the configured number of empty eight-dot bands
    ld hl,$BE8D
    call render_header_or_footer_band                ; expand the fixed page field and emit its twelve-row band
    ld a,($BE0C)
    or a
    jp z,emit_next_pin_plane_group
    jp emit_blank_print_bands

current_print_line_number:
    defb $00,$00

initialise_document_print_job:
    call relocate_wrapped_machine_stack              ; move the live stack away from the printer's scratch workspace

prepare_common_print_state:
    ld hl,($9166)
    inc hl
    ld (remaining_logical_lines),hl            ; store the updated remaining logical lines in the current page
    ld hl,illustration_filename_cache          ; select last loaded illustration filename as the working area
    ld b,$0A

clear_illustration_filename_cache:
    ld (hl),$00
    inc hl
    djnz clear_illustration_filename_cache
    ld hl,$FFFF
    ld a,l
    ld (print_job_active_flag),a               ; publish print-job active flag
    ld (current_print_line_number),hl          ; store the updated current logical print-line number
    ld hl,($BE0B)
    dec hl
    ld (running_page_and_skip_word),hl         ; store running page and skip word
    ld ix,($9162)
    call open_printer_entry                    ; open printer

reset_pin_plane_pass_state:
    ld a,(printer_pin_count)                   ; fetch configured printer pin count
    ld (pin_rows_until_plane_group_emit),a     ; store rows still needed for the current pin-plane group
    xor a
    ld (pin_plane_nonzero_accumulator),a       ; store nonblank pin-plane accumulator
    ret

; Move the wrapped $FF00-$FFFF machine stack to $7C00-$7CFF so $FDE8
; and the upper memory can be used as the printer transposition buffer.

relocate_wrapped_machine_stack:
    ld de,$7CFF
    ld hl,$FFFF
    ld bc,$0100
    lddr                                       ; move the prepared span backward without overlap damage
    ld hl,$7D00
    add hl,sp
    ld sp,hl
    ret

; Emit one completed printer-head group. Blank groups take the compact
; spacing path; nonblank groups execute the configured one/two/three
; passes with identical margin and line-finalisation sequencing.

emit_next_pin_plane_group:
    ld a,(pin_plane_nonzero_accumulator)       ; read nonblank pin-plane accumulator
    or a                                   ; zero means the completed plane group is entirely blank
    jr nz,emit_configured_printer_passes
    call reset_pin_plane_pass_state                  ; rewind the transposed raster pointers for another overprint pass

emit_blank_plane_group_terminator:
    ld hl,(printer_end_crlf_pointer)           ; load printer end CR/LF pointer
    call emit_length_prefixed_control_sequence       ; send the selected printer command string through channel 3

; SPACE is sampled on keyboard row $7FFE.  Abort is cooperative: clear
; the remaining-line word and active flag, then let normal loop exits
; reach the common close path that restores stack and channel state.

poll_space_to_abort_printing:
    ld a,$7F
    in a,($FE)                             ; SPACE row; bit 0 is active low
    rra
    ret c
    xor a
    ld (remaining_logical_lines),a             ; store the updated remaining logical lines in the current page
    ld (remaining_logical_lines_high),a        ; store the updated high byte of the remaining-line count
    ld (print_job_active_flag),a               ; publish print-job active flag
    ret

emit_configured_printer_passes:
    push de
    ld a,(printer_pass_count)                  ; fetch configured printer pass count
    ld d,a

emit_next_printer_pass:
    call poll_space_to_abort_printing          ; honour the cooperative SPACE abort request
    jr nc,finish_configured_printer_passes
    ld hl,(printer_line_graphics_begin_pointer) ; load printer line graphics begin pointer
    call emit_length_prefixed_control_sequence       ; send the selected printer command string through channel 3
    ld hl,(printer_left_graphics_margin)       ; load printer left graphics margin
    call emit_zero_padding                           ; send the configured left or right blank graphics bytes
    ld hl,$FDE8
    ld bc,(printer_graphics_width)             ; load printer graphics width

emit_next_transposed_byte:
    ld e,(hl)
    inc hl
    ld a,(pin_rows_until_plane_group_emit)     ; read rows still needed for the current pin-plane group
    inc a
    jr finish_selected_pin_shift

shift_byte_to_selected_pin_plane:
    sla e

finish_selected_pin_shift:
    dec a
    jr nz,shift_byte_to_selected_pin_plane
    ld a,e
    call emit_transformed_raster_byte_entry    ; emit transformed raster byte
    dec bc
    ld a,b
    or c
    jr nz,emit_next_transposed_byte
    ld hl,(printer_right_graphics_margin)      ; load printer right graphics margin
    call emit_zero_padding                           ; send the configured left or right blank graphics bytes
    ld hl,(printer_carriage_return_pointer)    ; load printer carriage return pointer
    call emit_length_prefixed_control_sequence       ; send the selected printer command string through channel 3
    dec d
    jr nz,emit_next_printer_pass
    call reset_pin_plane_pass_state                  ; rewind the transposed raster pointers for another overprint pass
    ld hl,(printer_line_feed_pointer)          ; load printer line feed pointer
    call emit_length_prefixed_control_sequence       ; send the selected printer command string through channel 3

finish_configured_printer_passes:
    pop de
    ret

emit_zero_padding:
    jr test_zero_padding_complete

emit_next_zero_padding_byte:
    xor a
    call emit_transformed_raster_byte_entry    ; emit transformed raster byte
    dec hl

test_zero_padding_complete:
    ld a,h
    or l
    jr nz,emit_next_zero_padding_byte
    ret

; Send a length-prefixed installer control sequence. A zero length is a
; valid no-op, allowing one generic driver to cover many printers.

emit_length_prefixed_control_sequence:
    ld a,(hl)
    or a
    ret z
    push bc
    ld b,a

emit_next_control_sequence_byte:
    inc hl
    ld a,(hl)
    rst $10
    djnz emit_next_control_sequence_byte
    pop bc
    ret

; Temporarily expose the inclusive selected block as a stand-alone print
; range.  The original markers are restored even when SPACE aborts.

print_selected_block_transaction:
    call textmachine_validate_block                  ; verify the print range before entering the printer slot
    ret c
    call prepare_common_print_state
    ld de,($9462)
    ld hl,($9464)
    push hl
    push de
    and a
    sbc hl,de
    inc hl
    ld (remaining_logical_lines),hl            ; store the updated remaining logical lines in the current page
    ld de,($9462)
    dec de
    ld (current_print_line_number),de          ; store the updated current logical print-line number
    inc de
    call textmachine_move_viewport_to_line           ; restore the caller's viewport anchor after block printing
    call clear_block_selection                       ; remove session-local block bounds before the modal operation
    ld ix,($9389)
    call relocate_wrapped_machine_stack              ; move the live stack away from the printer's scratch workspace
    call print_continuous_page_loop
    pop de
    pop hl
    ld ($9462),de
    ld ($9464),hl
    jp finish_print_job_entry

print_continuous_document:
    call initialise_document_print_job               ; prepare page counters, range bounds and printer channel state

print_continuous_page_loop:
    call print_one_physical_page                     ; emit header, body, footer and inter-page feed for one sheet
    ld hl,(remaining_logical_lines)            ; load remaining logical lines in the current page
    ld a,h
    or l
    jr nz,print_continuous_page_loop
    jp close_printer_entry

print_single_sheets:
    call initialise_document_print_job               ; prepare page counters, range bounds and printer channel state

print_single_sheet_page_loop:
    call print_one_physical_page                     ; emit header, body, footer and inter-page feed for one sheet
    call read_key                                    ; wait for one normalized editor key
    ld hl,(remaining_logical_lines)            ; load remaining logical lines in the current page
    ld a,h
    or l
    jr nz,print_single_sheet_page_loop
    jp close_printer_entry

; Replace runs of # cells in the 64-cell header/footer buffer with the
; right-aligned two-digit page number prepared at $BAE4-$BAE5.

substitute_page_number_markers:
    ld b,$40
    ld hl,$91FD

scan_previous_header_footer_cell:
    ld a,(hl)
    cp $23
    call z,replace_hash_run_with_page_digits
    dec hl
    dec hl
    djnz scan_previous_header_footer_cell
    ret

replace_hash_run_with_page_digits:
    ld de,formatted_page_number_units          ; select formatted page number units

copy_previous_page_digit:
    ld a,(de)
    ld (hl),a
    dec de
    dec hl
    dec hl
    dec b
    jr z,unwind_page_marker_replacement_at_buffer_start
    ld a,(hl)
    cp $23
    jr z,copy_previous_page_digit
    ret

unwind_page_marker_replacement_at_buffer_start:
    pop hl
    ret

formatted_page_number_tens:
    defb $54

formatted_page_number_units:
    defb $45

running_page_and_skip_word:
    defb $00,$00

advance_and_format_page_number:
    ld hl,(running_page_and_skip_word)         ; load running page and skip word
    inc hl
    ld (running_page_and_skip_word),hl         ; store running page and skip word
    ld h,$00
    push ix
    ld ix,formatted_page_number_tens           ; select formatted page number tens
    ld a,$02
    call format_unsigned_decimal
    pop ix
    ret

; Open channel 3 immediately before the printer transaction. The matching
; close path at $BB0A emits PCLOSE once and restores channel 2.

open_printer_channel:
    ld a,$03
    call rom_open_channel                            ; select the Spectrum output channel required by the print phase
    ld hl,(printer_pinit_pointer)              ; load printer pinit pointer
    jp emit_length_prefixed_control_sequence

close_printer_and_restore_machine:
    ld hl,(printer_close_pointer)              ; load printer close pointer
    call emit_length_prefixed_control_sequence
    ld hl,$7CFF
    ld de,$FFFF
    ld bc,$0100
    lddr                                       ; move the prepared span backward without overlap damage
    ld hl,$8300
    add hl,sp
    ld sp,hl
    ld a,$02
    jp rom_open_channel

; Apply installer-selected byte transforms in fixed order: optional bit
; reversal, forced-one mask, XOR mask, output, optional duplicate output.

transform_and_send_printer_byte:
    push bc
    ld c,a
    ld a,(printer_rotate_seed)             ; nonzero ROTOVAT seed reverses the raster byte
    or a
    jr z,apply_printer_output_masks

reverse_printer_byte_bits:
    rrc c
    rla
    jr nc,reverse_printer_byte_bits
    ld c,a

apply_printer_output_masks:
    ld a,(printer_forced_bits)             ; force configured output bits before inversion
    or c
    ld c,a
    ld a,(printer_xor_mask)                ; apply installer XOR/negation mask
    xor c
    ld c,a
    rst $10
    ld a,(printer_duplicate_byte_flag)         ; inspect double-strike output flag
    or a
    jr z,finish_printer_byte_output
    ld a,c
    rst $10

finish_printer_byte_output:
    pop bc
    ret

empty_printer_control_sequence:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

; Installer-written generic printer configuration.
; Control strings are length-prefixed byte arrays held in the 100-byte buffer.
printer_pinit_pointer:
    defw $BB48                         ; PINIT: printer-initialisation control string
printer_line_graphics_begin_pointer:
    defw $0000                         ; LGB: begin-graphics control string
printer_left_graphics_margin:
    defw $0000                         ; LGM: left graphics margin
printer_graphics_width:
    defw $0000                         ; PGG: printed graphics width, normally 480 or 512 dots
printer_right_graphics_margin:
    defw $0000                         ; RGM: right graphics margin
printer_carriage_return_pointer:
    defw $0000                         ; FCR: carriage-return control string
printer_line_feed_pointer:
    defw $0000                         ; FLF: line-feed control string
printer_end_crlf_pointer:
    defw $0000                         ; ECRLF: end-of-line control string
printer_pin_count:
    defb $00                         ; 7/8 pins: number of graphics pins
printer_rotate_seed:
    defb $00                         ; ROTOVAT: zero disables rotation; nonzero seeds the rotate loop
printer_forced_bits:
    defb $00                         ; NASTAVIT MSB: forced output-bit mask
printer_xor_mask:
    defb $00                         ; NEGOVAT: XOR mask applied after forced bits
printer_duplicate_byte_flag:
    defb $00                         ; DVOJTISK: send each transformed byte twice when nonzero
printer_pass_count:
    defb $00                         ; 1/2/3 tisky: number of print passes
printer_close_pointer:
    defw $0000                         ; PCLOSE: printer-close control string
