  ; TextMachine 3.0D — shared framework core
  ; Address range: $88D7-$A027 (5969 bytes)
  ;
  ; This module is the machinery beneath the application command set.  It has
  ; three cooperating layers:
  ;
  ; * modal fields, compact panel streams and normalized keyboard input;
  ; * Spectrum bitmap addressing, 64-column overview and 32-column WYSIWYG
  ;   rasterization, cursor overlays and viewport movement;
  ; * the active-line transaction which decodes one compact document line into
  ;   64 character/style cells, edits it, encodes it and splices it back safely.
  ;
  ; The application normally enters through the public framework vectors or the
  ; internal jump bank.  Register contracts are stated at substantial entry
  ; points; small labels inside a transaction describe phases rather than pretend
  ; to be independent routines.  All executable bytes remain ordinary Z80
  ; mnemonics and every storage region is typed at its owning label.

org $88D7




rom_last_key equ $5C08
rom_flags2 equ $5C6A
page_parameter_text_field equ $AE04
fixed_field_key_reader_operand equ $899E
character_cell_font_base_operand equ $8CEF
character_cell_row_count_operand equ $8D02
character_cell_merge_opcode equ $8D08

rom_wait_for_key_release equ $2D28
rom_decode_key equ $1F3A
rom_pixel_address equ $22B0

serialized_document_length:
    defb $01,$00

  ; Block endpoints use an impossible high line number to mean “no selection”.
no_block_line_sentinel equ $8000


  ; DOCUMENT HAND-OFF, MODAL FIELDS AND DECIMAL CONVERSION
  ; The first framework services prepare serialized file transfers and provide
  ; the small in-place editors used by menus, selectors and page parameters.

  ; Successful document LOAD enters here after the BASIC bridge has installed the
  ; new TMF image.  A block selection is deliberately session-local, so both
  ; endpoints are reset before the ordinary editor redraw path resumes.
loaded_document_entry:
    call reset_block_boundaries                ; clear both block endpoints
    jp textmachine_redraw_editor

  ; Publish the common no-selection sentinel to both inclusive block endpoints.
  ; Keeping the two fields identical lets every block command reject an undefined
  ; selection with one unsigned line-number comparison.
reset_block_boundaries:
    ld hl,no_block_line_sentinel               ; point HL at the sentinel representing no active block
    ld (block_start_pointer),hl                ; store the updated selected block start
    ld (block_end_pointer),hl                  ; store the updated selected block end
    ret

  ; Materialise the live editor state which is not edited directly inside the TMF
  ; arena, then describe one contiguous SAVE/CAT transaction.  Vertical markers
  ; are copied back to the header; the ruler, pictures, page geometry and
  ; header/footer cells already live there.  On return DE is the transfer base,
  ; BC is its byte count and HL identifies the document filename object.
prepare_document_transfer_metadata:
    ld hl,vertical_marker_1  ; live Set #1..#4 values
    ld de,vertical_text_markers  ; persistent marker slots in TMF header
    ld bc,$0008  ; four little-endian line numbers
    ldir  ; snapshot the live markers
    ld de,vertical_text_markers  ; beginning of the serialized file image
    call measure_document_span_from_de  ; measure through the current document end
    ld (tmf_total_file_length),hl  ; publish total file length for later LOAD
    ld hl,(last_document_line_index)  ; final logical line index
    ld (tmf_saved_document_position),hl  ; persist it beside the file length
    ld hl,document_filename_record  ; document filename record (TMF)
    ret  ; DE points to serialized state; BC and HL hold its length

  ; Input DE is the first byte of a serialized transfer.  Return its distance to
  ; document_end in both HL and BC, because the machine-code and BASIC sides use
  ; different register pairs for the same byte count.
measure_document_span_from_de:
    ld hl,(document_end)  ; one byte beyond the compact stream
    and a  ; subtraction without an incoming borrow
    sbc hl,de  ; total bytes from caller's base to document_end
    ld b,h  ; mirror the result into BC for SAVE
    ld c,l
    ret

  ; Blank the ten-character page-parameter display field, then fall through to
  ; the shared RAMTOP validation continuation used by the surrounding menu code.
  ; The four preserved bytes after the jump are data belonging to that caller.
clear_page_parameter_field:
    ld hl,page_parameter_text_field            ; select page parameter text field
    ld b,$0A

clear_next_page_parameter_cell:
    ld (hl),$20
    inc hl
    djnz clear_next_page_parameter_cell
    jp validate_and_set_ramtop
    defb $5C,$C3,$C2,$04

  ; Edit a selector field using twelve-row glyphs and the command-key namespace.
  ; The key callback is patched only for the duration of the field transaction;
  ; ordinary eight-row UI rendering and the normal key reader are restored before return.
edit_selector_impl:
    call select_twelve_row_ui_glyphs
    ld hl,read_command_key_impl                ; select command-key reader callback
    ld (fixed_field_key_reader_operand),hl                                ; install the selector-aware key callback
    call edit_fixed_width_field_impl
    ld hl,read_key_preserving_ix_impl          ; select ordinary key-reader callback
    ld (fixed_field_key_reader_operand),hl                                ; restore the ordinary fixed-field key callback
    call select_eight_row_ui_glyphs
    ret

  ; Edit one unsigned word through a fixed-width decimal field.
  ;
  ; Input: A = field width (one to five), HL -> little-endian word; BC/D/IX are
  ; supplied by the modal-field caller.  The value is formatted into scratch,
  ; printable input is restricted to digits, and the accepted text is parsed and
  ; written back.  Widths above five are rejected without touching the value.
edit_numeric_field_impl:
    cp $06                                       ; only one- to five-digit fields fit the shared workspace
    ret nc
    push hl
    push af
    push bc
    ld ix,numeric_edit_workspace               ; select numeric-field text workspace as the working area
    ld e,(hl)                                  ; take the low byte of the existing numeric value
    inc hl                                     ; advance to the high byte
    ld d,(hl)                                  ; complete the little-endian value in DE
    ex de,hl
    call format_unsigned_decimal_impl          ; format unsigned decimal
    pop bc
    pop de
    push de
    dec d                                        ; convert the supplied width to its final zero-based column
    ld ix,numeric_edit_workspace               ; select numeric-field text workspace as the working area
    ld hl,accept_numeric_field_key             ; select numeric-field acceptance callback
    ld (fixed_field_key_reader_operand),hl     ; store fixed field key reader operand
    call edit_fixed_width_field_impl
    ld hl,read_key_preserving_ix_impl          ; select ordinary key-reader callback
    ld (fixed_field_key_reader_operand),hl     ; store fixed field key reader operand
    pop af
    ld ix,numeric_edit_workspace               ; select numeric-field text workspace as the working area
    call parse_unsigned_decimal_impl           ; parse unsigned decimal
    ex de,hl
    pop hl
    ld (hl),e                                  ; write back the parsed low byte
    inc hl                                     ; advance to the high-byte field
    ld (hl),d                                  ; write back the parsed high byte
    ret

  ; Generic in-place editor for a short fixed field.
  ;
  ; BC describes its screen origin/geometry, D is the final zero-based column and
  ; IX addresses mutable storage.  E tracks the cursor relative to the field; a
  ; separate byte records whether storage changed.  ENTER returns the modification
  ; flag with Z set, while EDIT returns the same flag with NZ set, so callers can
  ; distinguish acceptance from cancellation without losing already typed bytes.
edit_fixed_width_field_impl:
    ld (fixed_width_field_screen_position),bc  ; retain field dimensions for every redraw
    ld (fixed_width_field_storage_pointer),ix  ; retain the first storage byte
    xor a
    ld (fixed_width_field_modified_flag),a  ; no mutation yet
    ld e,$00  ; cursor starts at the first cell

redraw_fixed_width_field:
    ld bc,(fixed_width_field_screen_position)  ; restore screen origin and width
    ld (text_stream_cursor_column),bc  ; publish the framework draw cursor
    ld b,d
    ld c,$00  ; display-column counter
    inc b  ; D is the final index, not the count
    ld hl,(fixed_width_field_storage_pointer)  ; draw from the record's first byte

draw_fixed_width_field_cell:
    call select_normal_text_mode  ; position the next character cell
    ld a,c
    cp e
    call z,select_inverse_text_mode  ; mark the logical cursor cell
    ld a,(hl)
    call draw_character_impl  ; render the stored character
    inc hl
    inc c
    djnz draw_fixed_width_field_cell
    call select_normal_text_mode  ; leave the framework cursor consistent
    call read_key_preserving_ix_impl  ; read a normalized editing key
    cp $A0
    jr nc,handle_extended_fixed_width_key  ; only the dedicated clear-field key is valid here
    cp $20
    jr nc,store_fixed_width_character  ; printable byte overwrites the current cell
    cp $08
    jr z,move_fixed_width_cursor_left  ; cursor left
    cp $09
    jr z,advance_fixed_width_cursor  ; cursor right
    cp $0C
    jr z,erase_previous_fixed_width_character  ; erase the cell to the left
    cp $0D
    jr z,finish_fixed_width_field_edit  ; ENTER accepts
    cp $07  ; EDIT cancels; other controls are ignored
    jr nz,redraw_fixed_width_field
    cp $00  ; force NZ as the caller's cancel result

finish_fixed_width_field_edit:
    ld a,(fixed_width_field_modified_flag)  ; return whether storage was mutated
    ld ix,(fixed_width_field_storage_pointer)  ; restore the record base, not the cursor byte
    ret  ; Z/NZ still distinguishes accept/cancel

store_fixed_width_character:
    ld (ix+0),a  ; overwrite in place

advance_fixed_width_cursor:
    ld a,d
    cp e  ; stop at the last editable cell
    jr z,mark_fixed_width_field_modified
    inc e
    inc ix  ; keep storage and screen cursor together
    jr mark_fixed_width_field_modified

erase_previous_fixed_width_character:
    call step_fixed_width_cursor_left  ; move left unless already at column zero
    ld (ix+0),$20  ; erase with the field's space convention

mark_fixed_width_field_modified:
    ld a,$FF
    ld (fixed_width_field_modified_flag),a  ; persist mutation across redraws
    jr redraw_fixed_width_field

move_fixed_width_cursor_left:
    call step_fixed_width_cursor_left          ; move the field cursor left with edge clamping
    jr redraw_fixed_width_field

step_fixed_width_cursor_left:
    ld a,e
    and a
    ret z  ; left edge is clamped
    dec ix
    dec e
    ret

handle_extended_fixed_width_key:
    cp $C9  ; dedicated clear-field command
    jr nz,redraw_fixed_width_field  ; ignore other extended keys
    ld hl,(fixed_width_field_storage_pointer)  ; clear from the record base
    ld b,d
    inc b  ; D is the final index

clear_fixed_width_field_cell:
    ld (hl),$20
    inc hl
    djnz clear_fixed_width_field_cell
    jr mark_fixed_width_field_modified  ; mark mutation; cursor column is retained

  ; Scale the unsigned accumulator by ten as 8x + 2x.  Arithmetic deliberately
  ; wraps at sixteen bits, matching the parser's native word-sized result.
multiply_hl_by_ten:
    add hl,hl                                  ; form two times the accumulated value
    ld d,h                                     ; save the doubled value
    ld e,l                                     ; complete the saved two-times term
    add hl,hl                                  ; extend the accumulator to four times
    add hl,hl                                  ; extend the accumulator to eight times
    add hl,de                                  ; add the saved two-times term to obtain ten times
    ret

  ; Parse A characters at IX into an unsigned word in HL.  Spaces and other
  ; non-digits are skipped, allowing the formatter's right-aligned field to be
  ; parsed without a separate left-trim pass.
parse_unsigned_decimal_impl:
    ld b,a
    ld hl,$0000

parse_next_decimal_digit:
    ld a,(ix+0)
    inc ix
    sub $30
    cp $0A
    jr nc,finish_decimal_digit_iteration
    call multiply_hl_by_ten
    ld e,a
    ld d,$00
    add hl,de

finish_decimal_digit_iteration:
    djnz parse_next_decimal_digit
    ret

  ; Unsigned restoring division used by decimal formatting.
  ; Input HL = dividend, DE = divisor.  Output BC = quotient and HL = remainder.
  ; The divisor is normalized left until its high bit reaches carry, then one
  ; quotient bit is accumulated for each normalization step.
divide_unsigned_16_impl:
    xor a
    ld b,a
    ld c,a
    ex de,hl                                     ; place the divisor in HL and dividend in DE for normalization

normalise_dividend_high_bit:
    add hl,hl
    inc a
    ret z
    jr nc,normalise_dividend_high_bit
    rr h
    rr l
    ex de,hl

divide_next_unsigned_bit:
    and a
    sbc hl,de
    ccf
    jr c,accumulate_unsigned_quotient_bit
    add hl,de
    and a

accumulate_unsigned_quotient_bit:
    rl c
    rl b
    srl d
    rr e
    dec a
    jr nz,divide_next_unsigned_bit
    ret

  ; Format unsigned HL into A right-aligned cells beginning at IX.  The field is
  ; blanked first; repeated division by ten then writes least-significant digits
  ; from right to left and stops as soon as the remaining quotient is zero.
format_unsigned_decimal_impl:
    ld b,a

blank_next_decimal_output_cell:
    ld (ix+0),$20
    inc ix
    djnz blank_next_decimal_output_cell
    ld b,a
    dec ix

emit_next_decimal_digit_from_right:
    ld de,$000A
    push bc
    call divide_unsigned_16_impl               ; divide unsigned 16
    ld a,$30
    add a l
    ld (ix+0),a
    dec ix
    ld l,c
    ld h,b
    pop bc
    ld a,h
    or l
    ret z
    djnz emit_next_decimal_digit_from_right
    ret

  ; Fixed-field key filter for decimal parameters.  Control and extended keys are
  ; preserved for cursor/edit handling; printable bytes other than '0'..'9' are
  ; converted to zero so the editor ignores them.
accept_numeric_field_key:
    call read_key_preserving_ix_impl           ; read a normalized key without losing IX
    cp $21
    ret c
    cp $A0
    ret nc
    cp $30
    jr c,reject_numeric_field_key
    cp $3A
    ret c

reject_numeric_field_key:
    xor a
    ret


  ; COMPACT PANEL STREAMS AND NORMALIZED KEYBOARD INPUT
  ; Panels share one bytecode-like text stream.  The same input layer then
  ; normalizes Spectrum ROM keys into the editor's private command and diacritic
  ; namespace.

  ; Repaint the mutable keyboard-mode portion of the top status row while
  ; preserving the caller's general registers and IX.  The packed 64-column
  ; status renderer consumes two four-pixel glyphs for every bitmap byte.
redraw_keyboard_status_impl:
    push bc
    push de
    push hl
    push af
    push ix
    ld ix,keyboard_caps_status_field           ; select keyboard caps status field
    ld b,$00
    call draw_keyboard_status_glyphs

  ; Shared stacked epilogue.  Entry may begin here, one label later, or two labels
  ; later according to which prefix of IX/AF/HL/DE/BC the caller saved.
restore_ix_af_hl_de_bc_impl:
    pop ix

restore_af_hl_de_bc_impl:
    pop af

restore_hl_de_bc_impl:
    pop hl
    pop de
    pop bc
    ret

increment_compact_stream_item_count:
    inc (hl)
    ret

  ; Draw the modal panel described by IX and retain the compact text stream at HL.
  ; A second pass counts selectable-item markers before any navigation begins;
  ; IXH is initialized to the first item and the stream can then be rendered with
  ; the selected item inverted.
draw_panel_and_scan_stream_impl:
    push hl
    ld (active_compact_stream_pointer),hl        ; retain the stream start for the later render pass
    call draw_panel_impl                       ; draw panel
    pop de
    ld hl,compact_stream_item_count            ; point HL at compact stream item count
    ld (hl),$00

scan_compact_stream_item_markers:
    ld a,(de)
    inc de
    cp $D6
    call z,increment_compact_stream_item_count
    cp $06
    call z,increment_compact_stream_item_count
    and a
    jr nz,scan_compact_stream_item_markers
    ld ixh,$00
    ret

  ; Interpret a zero-terminated compact panel stream at HL.
  ; IXL is the current item number and IXH the selected item.  Printable bytes are
  ; drawn; control bytes change inverse mode, position, row or item index.  Stream
  ; coordinates remain local to the panel until draw_character_impl adds the origin.
render_text_stream_impl:
    ld ixl,$00                                   ; begin at compact-stream item zero
    ld de,$0000                                  ; start at local row and column zero
    ld (text_stream_cursor_column),de          ; store text stream cursor column
    call select_normal_text_mode               ; restore ordinary character rendering

continue_text_stream_impl:
    ld a,(hl)
    inc hl
    and a
    ret z
    cp $C9
    jr z,compact_stream_enable_inverse
    cp $CF
    jr z,compact_stream_disable_inverse
    cp $0D
    jr z,compact_stream_newline
    cp $C1
    jr z,compact_stream_set_cursor_offset
    cp $D6
    jr z,compact_stream_update_selection_mode
    cp $CE
    jr z,compact_stream_advance_item_index
    cp $06
    jr z,compact_stream_spaced_item_boundary
    call draw_character_impl                   ; draw the character with the current text mode
    jr continue_text_stream_impl

compact_stream_enable_inverse:
    call select_inverse_text_mode              ; highlight the logical cursor cell
    jr continue_text_stream_impl

compact_stream_disable_inverse:
    call select_normal_text_mode               ; restore ordinary character rendering
    jr continue_text_stream_impl

compact_stream_newline:
    call pad_compact_stream_to_row_end
    jr continue_text_stream_impl

compact_stream_set_cursor_offset:
    ld d,(hl)
    inc hl
    ld e,(hl)
    inc hl
    ld (text_stream_cursor_column),de          ; store text stream cursor column
    jr continue_text_stream_impl

compact_stream_spaced_item_boundary:
    call pad_compact_stream_to_row_end

compact_stream_advance_item_index:
    inc ixl

compact_stream_update_selection_mode:
    ld a,ixl
    cp ixh
    call z,select_inverse_text_mode
    jr continue_text_stream_impl

  ; Fill the rest of the current panel row with spaces.  draw_character_impl
  ; reports row wrap through Z; the routine then restores normal rendering so an
  ; inverse item cannot bleed into the next stream element.
pad_compact_stream_to_row_end:
    ld a,$20
    call draw_character_impl                   ; draw the character with the current text mode
    jr nz,pad_compact_stream_to_row_end
    jp select_normal_text_mode

  ; Read one decoded Spectrum key through the ROM input path, then normalize the
  ; four shift-sensitive editor chords which the ROM otherwise reports as ENTER
  ; or SPACE.  The routine deliberately leaves interrupts enabled and preserves
  ; BC/DE/HL.  Returned editor codes are: CS+SPACE=$01, SS+SPACE=$02,
  ; CS+ENTER=$1A and SS+ENTER=$1B.
read_key_impl:
    push bc
    push de
    push hl
    ld iy,rom_system_variables                    ; restore the ROM system-variable base expected by input routines
    ei
    xor a
    call rom_wait_for_key_release                                   ; wait for the ROM keyboard state to settle
    call rom_decode_key                                   ; decode the current key into the ROM key byte
    ld b,$64                                     ; hold the feedback border pulse long enough to be visible
    ld a,(key_feedback_border_colour)          ; read key feedback border colour
    ld c,a

emit_key_feedback:
    ld a,r
    and $F8
    or c
    out ($FE),a
    djnz emit_key_feedback
    ld a,(rom_last_key)                        ; read ROM last key
    ld d,a
    cp $20
    jr z,normalize_shifted_space
    cp $0D
    jr z,normalize_shifted_enter

return_rom_key:
    ld a,d

return_decoded_key:
    jp restore_hl_de_bc_impl

normalize_shifted_enter:
    call test_caps_shift_pressed
    jr z,return_caps_shift_enter
    call test_symbol_shift_pressed
    jr nz,return_rom_key
    ld a,$1B
    jr return_decoded_key

return_caps_shift_enter:
    ld a,$1A
    jr return_decoded_key

normalize_shifted_space:
    call test_caps_shift_pressed
    jr z,return_caps_shift_space
    call test_symbol_shift_pressed
    jr nz,return_rom_key
    ld a,$02
    jr return_decoded_key

return_caps_shift_space:
    ld a,$01
    jr return_decoded_key

test_caps_shift_pressed:
    ld a,$FE
    in a,($FE)
    bit 0,a                                      ; active-low result: Z means CAPS SHIFT is pressed
    ret

test_symbol_shift_pressed:
    ld a,$7F
    in a,($FE)
    bit 1,a                                      ; active-low result: Z means SYMBOL SHIFT is pressed
    ret

  ; Toggle the ROM's persistent CAPS state, choose the corresponding five-cell
  ; label and repaint only the affected part of the status row.
toggle_caps_lock:
    ld a,(rom_flags2)                          ; inspect ROM flags2
    xor $08
    ld (rom_flags2),a                          ; publish ROM flags2
    and $08
    ld de,keyboard_caps_status_field           ; select keyboard caps status field
    ld hl,blank_mode_label                     ; select blank mode label
    jr z,refresh_caps_status_and_continue
    ld hl,caps_mode_label                      ; select caps mode label

refresh_caps_status_and_continue:
    call copy_mode_label_and_redraw_status

read_key_with_caps_toggle:
    call read_key_impl                         ; read key
    cp $06
    jr z,toggle_caps_lock
    ret

  ; IX-preserving wrapper around the CAPS-aware reader.  Modal editors keep their
  ; live storage pointer in IX, so this is a distinct framework service rather
  ; than a convention repeated at every call site.
read_key_preserving_ix_impl:
    push bc
    push de
    push hl
    push ix
    call read_key_with_caps_toggle

restore_ix_after_key_read:
    pop ix
    jp restore_hl_de_bc_impl

  ; Copy one five-character CAPS/GRAPH label into the mutable status template and
  ; repaint the packed top-row span immediately, without rebuilding the document viewport.
copy_mode_label_and_redraw_status:
    ld bc,$0005
    ldir                                       ; copy the complete prepared byte span
    ld b,$0C
    ld hl,$4000
    ld ix,keyboard_caps_status_field           ; select keyboard caps status field
    jp render_next_64_column_status_byte

  ; Toggle GRAPH by exchanging the blank and GRAPH labels.  The next command-key
  ; read will select the matching punctuation or Czech/Slovak translation table.
toggle_graph_keyboard_mode:
    ld de,keyboard_graph_status_field          ; select keyboard graph status field
    ld a,(de)
    cp $20
    ld hl,graph_mode_label                     ; select graph mode label
    jr z,refresh_graph_status_and_continue
    ld hl,blank_mode_label                     ; select blank mode label

refresh_graph_status_and_continue:
    call copy_mode_label_and_redraw_status
    jr read_next_command_key

  ; Build the editor's character namespace on top of read_key.  CS+9 ($0F)
  ; toggles GRAPH mode, the active pair table maps Spectrum token codes to ASCII
  ; punctuation or TextMachine's $80-$9F diacritics, and CAPS selects the odd
  ; member of each lower/upper diacritic pair.  Control keys pass through unchanged.
read_command_key_impl:
    push bc
    push de
    push hl
    push ix

read_next_command_key:
    call read_key_preserving_ix_impl           ; read a normalized key without losing IX
    cp $0F
    jr z,toggle_graph_keyboard_mode
    ld d,a
    ld a,(keyboard_graph_status_field)         ; read keyboard graph status field
    cp $20
    ld hl,normal_command_translation_table     ; point HL at normal command translation table
    jr z,scan_command_translation_table
    ld hl,graph_command_translation_table      ; point HL at graph command translation table

scan_command_translation_table:
    ld a,(hl)                                    ; read the raw key code of the next translation pair
    inc hl
    cp d
    ld a,(hl)
    jr z,apply_caps_to_diacritic_pair
    inc hl
    cp $24                                       ; a repeated '$' pair terminates the table
    jr nz,scan_command_translation_table
    ld a,d

apply_caps_to_diacritic_pair:
    cp $80
    jr c,return_normalized_command_key
    cp $A0
    jr nc,return_normalized_command_key
    bit 0,a
    jr nz,return_normalized_command_key
    ld d,a
    ld a,(keyboard_caps_status_field)          ; read keyboard caps status field
    cp $43
    ld a,d
    jr nz,return_normalized_command_key
    inc a

return_normalized_command_key:
    jp restore_ix_after_key_read


  ; PANEL GEOMETRY AND SPECTRUM BITMAP PRIMITIVES
  ; Local panel coordinates are translated only at draw time.  The low-level
  ; raster code hides the Spectrum's split bitmap layout from every higher-level
  ; caller.

  ; Emit one character into the compact panel/text-stream cursor.  The panel
  ; origin is added only at draw time, so streams use local row/column coordinates.
  ; Reaching panel_width wraps to local column zero on the next row.
draw_character_impl:
    push hl
    push bc
    ld hl,(text_stream_cursor_column)          ; load text stream cursor column
    ld bc,(panel_origin_column)                ; load panel origin column
    push af
    ld a,h
    add a b
    inc a
    ld b,a
    ld a,l
    add a c
    inc a
    ld c,a
    pop af
    call draw_character_cell                         ; merge the selected glyph cell into the panel bitmap
    inc l
    ld (text_stream_cursor_column),hl          ; store text stream cursor column
    ld a,(panel_width)                         ; read panel width
    cp l
    jr nz,finish_draw_character
    ld l,$00
    inc h
    ld (text_stream_cursor_column),hl          ; store text stream cursor column
    cp a

finish_draw_character:
    pop bc
    pop hl
    ret

  ; Consume the compact panel descriptor addressed by IX and publish its origin
  ; and inner dimensions for the frame and stream renderers.  IX is left at the
  ; zero-terminated title which follows the geometry bytes.
decode_panel_descriptor:
    ld ixh,(ix+0)
    inc ix
    ld ixl,(ix+0)
    inc ix
    ld (panel_origin_column),hl                ; store panel origin column
    ld b,h
    ld c,l
    ld ixh,(ix+0)
    inc ix
    ld ixl,(ix+0)
    inc ix
    ld (panel_width),hl                        ; store panel width
    ret

  ; Draw a framed modal panel from a six-byte descriptor followed by a zero-
  ; terminated title.  The descriptor stores origin row/column and inner
  ; height/width; box glyphs $A0-$A8 come from the resident UI font.
draw_panel_impl:
    call decode_panel_descriptor
    ld hl,$A0A2                                  ; top-left and top-right frame glyphs
    ld d,$A1                                     ; horizontal glyph for the top border
    call draw_panel_border_row
    ld a,(panel_height)                        ; read panel height
    ld hl,$A3A3                                  ; vertical frame glyph at both ends of a middle row
    ld d,$20

draw_panel_middle_rows:
    push af
    call draw_panel_border_row
    pop af
    dec a
    jr nz,draw_panel_middle_rows
    ld hl,$A4A6
    ld d,$A5
    call draw_panel_border_row
    ld e,$00
    push ix

measure_panel_title:
    ld a,(ix+0)
    and a
    jr z,position_panel_title
    inc e
    inc ix
    jr measure_panel_title

position_panel_title:
    ld bc,(panel_origin_column)                ; load panel origin column
    ld a,(panel_width)                         ; read panel width
    sub e
    srl a
    add a c
    ld c,a
    ld a,$A7
    call draw_panel_cell_and_advance                 ; emit one panel cell and advance the compact layout cursor
    pop ix

draw_panel_title:
    ld a,(ix+0)
    and a
    jr z,finish_panel_title
    call draw_panel_cell_and_advance                 ; emit one panel cell and advance the compact layout cursor
    inc ix
    jr draw_panel_title

finish_panel_title:
    ld a,$A8
    jp draw_character_cell

draw_panel_border_row:
    push bc
    ld a,(panel_width)                         ; read panel width
    ld e,a
    ld a,h
    call draw_panel_cell_and_advance                 ; emit one panel cell and advance the compact layout cursor

fill_panel_border_row:
    ld a,d
    call draw_panel_cell_and_advance                 ; emit one panel cell and advance the compact layout cursor
    dec e
    jr nz,fill_panel_border_row
    ld a,l
    call draw_character_cell                         ; merge the selected glyph cell into the panel bitmap
    pop bc
    inc b
    ret

draw_panel_cell_and_advance:
    call draw_character_cell                         ; merge the selected glyph cell into the panel bitmap
    inc c
    ret

  ; Convert pixel coordinates B=y, C=x to the ZX Spectrum bitmap byte address.
  ; The computation mirrors the hardware's 010TTSSS LLLCCCCC layout: thirds and
  ; scanline bits enter H, character-row bits and x/8 enter L.
spectrum_bitmap_address_impl:
    ld a,b
    and $18
    add a $40
    ld h,a
    ld a,b
    rrca
    rrca
    rrca
    and $E0
    ld l,a
    ld a,c
    rrca
    and $1F
    or l
    ld l,a
    ret

select_normal_text_mode:
    xor a                                        ; patch a NOP into the half-cell raster

set_character_cell_xor_opcode:
    ld (character_cell_merge_opcode),a         ; store character cell merge opcode
    ret

select_inverse_text_mode:
    ld a,$2F                                     ; patch CPL into the half-cell raster
    jr set_character_cell_xor_opcode

select_eight_row_ui_glyphs:
    ld hl,$7B82
    ld a,$08

set_character_cell_font_geometry:
    ld (character_cell_font_base_operand),hl   ; store character cell font base operand
    ld (character_cell_row_count_operand),a    ; store the updated character cell row count operand
    ret

select_twelve_row_ui_glyphs:
    ld a,$0C
    ld hl,$7B80
    jr set_character_cell_font_geometry

  ; Draw one half-width UI glyph.
  ; Input A = glyph code, B = pixel row, C = four-pixel column.  Column parity
  ; selects the high or low nibble of the destination byte.  The self-modified
  ; NOP/CPL slot supplies normal or inverse drawing without a second raster loop.
draw_character_cell:
    push bc
    push de
    push hl
    push af
    push bc
    ld de,$7B82
    call glyph_address_from_character
    pop bc
    ex de,hl
    call spectrum_bitmap_address_impl
    bit 0,c                                      ; column parity selects which four-pixel half is replaced
    ld c,$0F                                     ; odd columns occupy the low nibble
    jr nz,start_half_cell_raster
    ld c,$F0                                     ; even columns occupy the high nibble

start_half_cell_raster:
    ld b,$08

blend_half_cell_scanline:
    ld a,c
    cpl
    and (hl)
    ld (hl),a
    ld a,(de)
    nop
    inc de
    and c
    or (hl)
    ld (hl),a
    inc h
    ld a,h
    and $07
    jr z,cross_bitmap_character_band

continue_half_cell_raster:
    djnz blend_half_cell_scanline
    jp restore_af_hl_de_bc_impl

cross_bitmap_character_band:
    ld a,l
    add a $20
    ld l,a
    jr c,continue_half_cell_raster
    ld a,h
    sub $08
    ld h,a
    jr continue_half_cell_raster

  ; Resolve a logical 8-pixel UI row through the ROM pixel-address helper and
  ; cache the result for cursor/overlay operations.
screen_address_8px_rows_impl:
    push bc
    ld c,$00
    ld a,b
    add a a
    add a a
    add a a
    ld b,a
    jr resolve_screen_row_address

  ; Resolve a logical TextMachine row, whose vertical pitch is twelve pixels,
  ; and cache its top scanline address for later cursor XOR operations.
screen_address_12px_rows_impl:
    push bc
    ld a,b
    add a a
    add a a
    ld b,a
    add a a
    add a b
    ld b,a
    ld c,$00

resolve_screen_row_address:
    call rom_pixel_address
    pop bc
    ld (cached_screen_row_address),hl          ; store cached screen row address
    ret

fetch_next_stream_character:
    ld a,(ix+0)
    inc ix

  ; Convert character code A to a twelve-byte glyph address by adding A*12 to
  ; the bias in DE.  Both the UI/status packers and the styled document renderer
  ; use this common multiplication.
glyph_address_from_character:
    ld l,a
    ld h,$00
    add hl,hl
    add hl,hl
    ld c,l
    ld b,h
    add hl,hl
    add hl,bc
    add hl,de
    ret


  ; TEXT RASTERIZATION, CURSORS AND BITMAP MOVEMENT
  ; The 64-column path packs two half-width glyphs per bitmap byte; the WYSIWYG
  ; path uses the shared styled 8x12 renderer.  Cursors and page/ruler marks are
  ; reversible XOR overlays.

  ; Render one complete eight-scanline 64-column status row.  IX walks raw
  ; character bytes, two per screen byte; unlike document rows there are no style
  ; bytes between characters.
draw_keyboard_status_glyphs:
    call screen_address_8px_rows_impl                ; resolve the first Spectrum scanline of this eight-row UI cell
    ld b,$20

render_next_64_column_status_byte:
    push hl
    exx
    ld de,$7B82
    call fetch_next_stream_character                 ; consume the next glyph code from the compact text stream
    push hl
    call fetch_next_stream_character                 ; consume the next glyph code from the compact text stream
    pop de
    ld c,$F0
    exx
    ld c,$00
    call pack_four_glyph_rows_into_nibbles           ; pack two four-pixel glyph halves into one bitmap byte
    call pack_four_glyph_rows_into_nibbles           ; pack two four-pixel glyph halves into one bitmap byte
    pop hl
    inc l
    djnz render_next_64_column_status_byte
    ret

  ; Render one complete 64-column document row.  Two 4-pixel glyphs are packed
  ; into each Spectrum byte; IX therefore consumes two character/style pairs for
  ; every screen column and advances by one complete 128-byte cache row.
render_64_column_text_row:
    call screen_address_12px_rows_impl               ; resolve the first Spectrum scanline of this twelve-row text cell
    ld b,$20

render_next_64_column_text_byte:
    push hl
    exx
    ld de,$7B80
    call fetch_next_stream_character                 ; consume the next glyph code from the compact text stream
    inc ix
    push hl
    call fetch_next_stream_character                 ; consume the next glyph code from the compact text stream
    inc ix
    pop de
    ld c,$F0
    exx
    ld c,$00
    bit 7,(ix-3)
    jr z,apply_left_half_inverse
    ld c,$F0

apply_left_half_inverse:
    bit 7,(ix-1)
    jr z,emit_packed_text_byte
    ld a,$0F
    or c
    ld c,a

emit_packed_text_byte:
    call pack_four_glyph_rows_into_nibbles           ; pack two four-pixel glyph halves into one bitmap byte
    call pack_four_glyph_rows_into_nibbles           ; pack two four-pixel glyph halves into one bitmap byte
    call pack_four_glyph_rows_into_nibbles
    pop hl
    inc hl
    djnz render_next_64_column_text_byte
    ret

  ; Pack four successive raster rows from two half-width glyphs into one screen
  ; byte per row.  EXX keeps the two source pointers separate from the destination
  ; pointer and inversion mask used in the main register set.
pack_four_glyph_rows_into_nibbles:
    exx                                          ; switch to the two glyph-source pointers
    ld a,(de)
    and c
    ld b,a
    ld a,(hl)
    and $0F
    or b
    inc hl
    inc de
    exx                                          ; return to destination address and inversion mask
    xor c
    ld (hl),a
    inc h
    exx
    ld a,(de)
    and c
    ld b,a
    ld a,(hl)
    and $0F
    or b
    inc hl
    inc de
    exx
    xor c
    ld (hl),a
    inc h
    exx
    ld a,(de)
    and c
    ld b,a
    ld a,(hl)
    and $0F
    or b
    inc hl
    inc de
    exx
    xor c
    ld (hl),a
    inc h
    exx
    ld a,(de)
    and c
    ld b,a
    ld a,(hl)
    and $0F
    or b
    inc hl
    inc de
    exx
    xor c
    ld (hl),a

  ; Advance HL to the next physical Spectrum scanline at the same byte column.
  ; The common case increments H; crossing an eight-line band advances L, and a
  ; third-boundary carry selects the next bitmap third.
next_bitmap_scanline_impl:
    inc h
    ld a,h
    and $07                                      ; remain inside the current eight-scanline band when nonzero
    ret nz
    ld a,l
    add a $20                                    ; advance to the next character-row band
    ld l,a
    ret c
    ld a,h
    sub $08                                      ; fold H back after crossing within the same bitmap third
    ld h,a
    ret

  ; Render one TextMachine character/style pair into twelve Spectrum scanlines.
  ;
  ; Input:
  ; IX -> character byte followed by style byte
  ; HL -> destination byte for the glyph's top raster row
  ; Output:
  ; twelve raster bytes written through Spectrum's non-linear bitmap layout
  ; IX unchanged; caller's BC restored
  ;
  ; Style byte:
  ; bits 0-1  normal / bold / italic / bold italic
  ; bits 2-3  one of four $0600-byte font banks at $5E00,$6400,$6A00,$7000
  ; bit 4     replace the final row with an underline
  ; bit 5     begin six source rows later (INDEX-font superscript convention)
  ; bit 6     ignored by this renderer
  ; bit 7     complement every result byte (inverse and transient selection)
  ;
  ; The 32-column WYSIWYG view and printer compositor both enter here.  There is
  ; consequently one authoritative implementation of TextMachine font styling.
render_styled_character_impl:
    push bc  ; preserve the caller's loop state
    push hl  ; keep the destination while the source glyph is resolved
    ld a,(ix+1)  ; style paired with the character at IX
    ld hl,$5C80  ; slot-1 base minus $20*12, allowing direct character-code indexing
    ld de,$0600  ; one complete 128×12-byte font bank
    bit 2,a  ; low font-selector bit contributes one bank
    jr z,select_font_slot_high_bit
    add hl,de

select_font_slot_high_bit:
    bit 3,a  ; high selector bit contributes two banks
    jr z,apply_superscript_source_offset
    add hl,de
    add hl,de

  ; Superscript does not own a second font.  It starts six bytes into the chosen
  ; glyph and still reads twelve bytes.  INDEX-style fonts therefore place their
  ; visible form in the lower six rows and leave the next glyph's upper six rows
  ; blank; applying the bit to an ordinary font intentionally gives a rough crop.
apply_superscript_source_offset:
    bit 5,a
    jr z,resolve_styled_glyph_pointer
    ld de,$0006  ; skip the upper half of the glyph
    add hl,de

resolve_styled_glyph_pointer:
    ld a,(ix+0)  ; character code
    ex de,hl  ; DE becomes selected-font bias
    call glyph_address_from_character  ; HL = bias + character*12
    ex de,hl  ; DE is the source row pointer
    pop hl  ; restore destination top row
    ld a,(ix+1)  ; recover style for synthesis dispatch
    ld c,$00  ; normal raster bytes pass unchanged
    bit 7,a  ; inverse/highlight uses one XOR in every variant
    jr z,dispatch_glyph_synthesis_mode
    ld c,$FF

dispatch_glyph_synthesis_mode:
    ld b,$0C  ; every style emits exactly twelve rows
    and $03  ; low field selects the row transformation
    jp z,render_normal_glyph_row
    dec a
    jp z,render_bold_glyph_row
    dec a
    jp z,render_italic_glyph
    jp render_bold_italic_glyph

  ; At loop exit HL still addresses the twelfth row.  Underline replaces that
  ; row rather than combining with it.  C is the inversion mask, so CPL(C)
  ; yields $FF normally and $00 for inverse text.
apply_underline_and_finish_glyph:
    bit 4,(ix+1)
    jr z,finish_styled_character
    ld a,c
    cpl
    ld (hl),a

finish_styled_character:
    pop bc  ; restore the caller's row/column loop
    ret

  ; Draw one complete 32-cell WYSIWYG row.  screen_address_12px_rows converts
  ; the requested logical row to its top bitmap address; IX walks character/style
  ; pairs while HL advances horizontally one byte after each glyph.
render_32_styled_cells:
    call screen_address_12px_rows_impl               ; resolve the first Spectrum scanline of this twelve-row text cell
    ld b,$20  ; thirty-two visible columns

render_32_styled_cells_loop:
    push hl  ; preserve the common top-row address
    call render_styled_character_impl          ; render styled character
    pop hl
    inc hl  ; next bitmap byte column
    inc ix
    inc ix  ; next character/style cell
    djnz render_32_styled_cells_loop
    ret

  ; Repaint one screen column through fourteen cached logical lines.  This is the
  ; economical vertical redraw path used when a single edited column changes:
  ; IX advances by one 128-byte line buffer while the destination advances by
  ; one scanline beyond each completed 12-row glyph.
render_one_column_across_visible_lines:
    ld hl,$4060  ; top of the fourteen-line text viewport
    and $1F  ; restrict the requested byte column to 0-31
    or l
    ld l,a
    ld b,$0E  ; fourteen cached logical lines

render_visible_column_loop:
    call render_styled_character_impl          ; render styled character
    call next_bitmap_scanline_impl  ; move from this glyph's last row to the next line's top row
    ld de,$0080  ; one 64-cell character/style line
    add ix,de
    djnz render_visible_column_loop
    ret

  ; Normal and bold modes use an inlined Spectrum scanline step.  The fast path
  ; increments H within an eight-row band; on wrap it adds $20 to L and folds H
  ; back by eight, exactly matching next_bitmap_scanline_impl.
advance_normal_destination_scanline:
    inc h
    ld a,h
    and $07
    jr z,advance_normal_to_next_char_row

render_normal_glyph_row:
    ld a,(de)  ; source row is already the final raster
    xor c  ; apply inverse/highlight uniformly
    ld (hl),a
    inc de
    djnz advance_normal_destination_scanline
    jr apply_underline_and_finish_glyph

advance_normal_to_next_char_row:
    ld a,l
    add a $20
    ld l,a
    jr c,render_normal_glyph_row
    ld a,h
    sub $08
    ld h,a
    jr render_normal_glyph_row

advance_bold_destination_scanline:
    inc h
    ld a,h
    and $07
    jr z,advance_bold_to_next_char_row

  ; Bold is synthesized row by row as source OR source>>1.  No bold font bank is
  ; stored, so the effect applies identically to all four resident fonts.
render_bold_glyph_row:
    ld a,(de)
    ld (hl),a  ; temporary copy avoids another register
    srl a  ; create the one-pixel expansion
    or (hl)  ; combine with the unshifted row
    xor c
    ld (hl),a
    inc de
    djnz advance_bold_destination_scanline
    jr apply_underline_and_finish_glyph

advance_bold_to_next_char_row:
    ld a,l
    add a $20
    ld l,a
    jr c,render_bold_glyph_row
    ld a,h
    sub $08
    ld h,a
    jr render_bold_glyph_row

  ; Italic uses four fixed row zones: 2 rows shifted right by two pixels,
  ; 3 shifted right by one, 3 unchanged, and 4 shifted left by one.  The slant
  ; is therefore synthesized without an italic font copy.
render_italic_glyph:
    ld b,$02  ; top zone

render_italic_top_rows:
    ld a,(de)
    inc de
    srl a
    srl a
    xor c
    ld (hl),a
    inc h  ; first two rows cannot cross a Spectrum band
    djnz render_italic_top_rows
    ld b,$03  ; upper-middle zone

render_italic_upper_middle_rows:
    ld a,(de)
    inc de
    srl a  ; one-pixel right shift
    xor c
    ld (hl),a
    call next_bitmap_scanline_impl                   ; keep the same byte column on the following Spectrum scanline
    djnz render_italic_upper_middle_rows
    ld b,$03  ; centre zone

render_italic_centre_rows:
    ld a,(de)
    inc de
    xor c  ; no horizontal shift
    ld (hl),a
    call next_bitmap_scanline_impl                   ; keep the same byte column on the following Spectrum scanline
    djnz render_italic_centre_rows
    ld b,$03  ; first three lower rows

render_italic_lower_rows:
    ld a,(de)
    inc de
    sla a  ; one-pixel left shift
    xor c
    ld (hl),a
    call next_bitmap_scanline_impl                   ; keep the same byte column on the following Spectrum scanline
    djnz render_italic_lower_rows
    ld a,(de)  ; twelfth row uses the same lower-zone transform
    sla a
    xor c
    ld (hl),a
    jp apply_underline_and_finish_glyph

  ; Bold italic first applies the row-zone shift, then widens the shifted result
  ; by one pixel.  The temporary destination byte again holds the unexpanded row.
render_bold_italic_glyph:
    ld b,$02  ; top zone

render_bold_italic_top_rows:
    ld a,(de)
    inc de
    srl a
    srl a
    ld (hl),a  ; shifted source
    srl a  ; one more bit supplies bold expansion
    or (hl)
    xor c
    ld (hl),a
    inc h
    djnz render_bold_italic_top_rows
    ld b,$03  ; upper-middle zone

render_bold_italic_upper_middle_rows:
    ld a,(de)
    inc de
    srl a
    ld (hl),a
    srl a
    or (hl)
    xor c
    ld (hl),a
    call next_bitmap_scanline_impl                   ; keep the same byte column on the following Spectrum scanline
    djnz render_bold_italic_upper_middle_rows
    ld b,$03  ; centre zone

render_bold_italic_centre_rows:
    ld a,(de)
    inc de
    ld (hl),a
    srl a
    or (hl)
    xor c
    ld (hl),a
    call next_bitmap_scanline_impl
    djnz render_bold_italic_centre_rows
    ld b,$03  ; first three lower rows

render_bold_italic_lower_rows:
    ld a,(de)
    inc de
    sla a
    ld (hl),a  ; shifted source
    srl a  ; expansion toward the right
    or (hl)
    xor c
    ld (hl),a
    call next_bitmap_scanline_impl
    djnz render_bold_italic_lower_rows
    ld a,(de)  ; twelfth row
    sla a
    ld (hl),a
    srl a
    or (hl)
    xor c
    ld (hl),a
    jp apply_underline_and_finish_glyph

  ; In 64-column mode the cursor occupies one nibble.  Column parity selects the
  ; high or low four pixels while column/2 selects the containing screen byte.
invert_64_column_cursor_half_cell:
    ld hl,(cached_screen_row_address)          ; load cached screen row address
    ld c,$F0
    srl a
    jr nc,select_64_column_cursor_byte
    ld c,$0F

select_64_column_cursor_byte:
    and $1F
    or l
    ld l,a
    ld b,$0C

invert_64_column_cursor_scanline:
    ld a,(hl)
    xor c
    ld (hl),a
    call next_bitmap_scanline_impl
    djnz invert_64_column_cursor_scanline
    ret

  ; The 32-column WYSIWYG cursor is a full byte wide.  The cached active-row
  ; bitmap address lets the same twelve-scanline XOR erase or redraw it.
invert_32_column_cursor_full_cell:
    ld hl,(cached_screen_row_address)          ; load cached screen row address
    and $1F
    or l
    ld l,a
    ld b,$0C

invert_32_column_cursor_scanline:
    ld a,(hl)
    cpl
    ld (hl),a
    call next_bitmap_scanline_impl
    djnz invert_32_column_cursor_scanline
    ret

  ; Convert a count of twelve-pixel TextMachine rows into a scanline count.
  ; Screen scroll routines operate in physical scanlines even though their public
  ; interface is expressed in logical editor rows.
convert_logical_rows_to_scanlines:
    add a a
    add a a
    ld b,a
    add a a
    add a b
    ld b,a
    ret

  ; Move HL to the preceding Spectrum scanline, reversing the same band/third
  ; transitions handled by next_bitmap_scanline_impl.
previous_bitmap_scanline_impl:
    dec h
    ld a,h
    inc a
    and $07
    ret nz
    ld a,l
    sub $20
    ld l,a
    ret c
    ld a,h
    add a $08
    ld h,a
    ret

  ; Scroll a whole 32-byte-wide bitmap region upward.  A is a count of logical
  ; twelve-pixel TextMachine rows; converting it to scanlines keeps the copy loop
  ; independent of Spectrum's non-linear screen layout.
move_bitmap_rows_up_impl:
    call convert_logical_rows_to_scanlines
    ld de,$4060
    ld hl,$4480

copy_bitmap_scanline_up:
    push bc
    push de
    push hl
    ld bc,$0020
    ldir                                       ; copy the complete prepared byte span
    pop hl
    pop de
    pop bc
    call next_bitmap_scanline_impl
    ex de,hl
    call next_bitmap_scanline_impl
    ex de,hl
    djnz copy_bitmap_scanline_up
    ret

  ; Scroll the same region downward, traversing scanlines backwards so source
  ; bytes are never overwritten before they are copied.
move_bitmap_rows_down_impl:
    call convert_logical_rows_to_scanlines
    ld hl,$53C0
    ld de,$57E0

copy_bitmap_scanline_down:
    push bc
    push de
    push hl
    ld bc,$0020
    ldir                                       ; copy the complete prepared byte span
    pop hl
    pop de
    pop bc
    call previous_bitmap_scanline_impl
    ex de,hl
    call previous_bitmap_scanline_impl
    ex de,hl
    djnz copy_bitmap_scanline_down
    ret

  ; Shift the fourteen-line editor viewport one bitmap byte left.  The copy is
  ; horizontal within each of 168 scanlines; the vacated rightmost byte is left
  ; for the caller's redraw path.
shift_bitmap_left_one_byte_impl:
    ld hl,$4061
    ld b,$A8

shift_next_bitmap_scanline_left:
    push bc
    push hl
    ld d,h
    ld e,l
    dec de
    ld bc,$001F
    ldir                                       ; shift this 32-byte bitmap scanline one byte left in place
    pop hl
    pop bc
    call next_bitmap_scanline_impl
    djnz shift_next_bitmap_scanline_left
    ret

  ; Shift the editor viewport one bitmap byte right using LDDR so overlapping
  ; source and destination ranges remain safe.
shift_bitmap_right_one_byte_impl:
    ld hl,$407E
    ld b,$A8

shift_next_bitmap_scanline_right:
    push bc
    push hl
    ld d,h
    ld e,l
    inc de
    ld bc,$001F
    lddr                                       ; move the prepared span backward without overlap damage
    pop hl
    pop bc
    call next_bitmap_scanline_impl
    djnz shift_next_bitmap_scanline_right
    ret

  ; XOR the four-scanline marker under one 64-column text position.  Even and odd
  ; columns select opposite nibbles of the containing Spectrum byte.
draw_column_marker_impl:
    ld ix,(horizontal_ruler_pointer)           ; load horizontal ruler pointer
    ld b,$02
    push af
    call draw_keyboard_status_glyphs
    pop af
    ld c,$70
    srl a
    jr nc,position_column_marker
    ld c,$07

position_column_marker:
    ld hl,$4140
    or l
    ld l,a
    ld b,$04

invert_column_marker_scanline:
    ld a,(hl)
    xor c
    ld (hl),a
    call next_bitmap_scanline_impl
    djnz invert_column_marker_scanline
    ret

  ; Rebuild the sixteen-byte horizontal-window marker under the ruler.  Even
  ; origins align to bytes; odd origins use half-byte caps at both ends.
draw_vertical_marker_impl:
    ld b,$20
    ld hl,$4640

clear_vertical_marker_row:
    ld (hl),$00
    inc l
    djnz clear_vertical_marker_row
    srl a
    ld hl,$4640
    jr c,position_odd_vertical_marker
    or l
    ld l,a
    ld b,$10

draw_even_vertical_marker:
    ld (hl),$FF
    inc l
    djnz draw_even_vertical_marker
    ret

position_odd_vertical_marker:
    or l
    ld l,a
    ld (hl),$0F
    inc l
    ld b,$0F

draw_odd_vertical_marker:
    ld (hl),$FF
    inc l
    djnz draw_odd_vertical_marker
    ld (hl),$F0
    ret

invert_bitmap_row_pattern_impl:
    call screen_address_12px_rows_impl               ; resolve the first Spectrum scanline of this twelve-row text cell
    ld b,$20

invert_page_mark_byte:
    ld a,(hl)
    xor $CC
    ld (hl),a
    inc l
    djnz invert_page_mark_byte
    ret

  ; Zero-initialized scratch owned by transient framework operations.  No byte in
  ; this region is part of the document or TMF header, and callers must not expect
  ; its contents to survive a modal transaction.
framework_zero_workspace:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00



  ; INTERNAL EDITOR ABI AND PERSISTENT FRAMEWORK STATE
  ; The jump bank separates application code from implementation layout.  The
  ; following state belongs to the editor transaction, not to the serialized
  ; text stream unless explicitly copied into the TMF header.

  ; Stable 72-entry editor service bank.  Each absolute JP tail-calls the named
  ; implementation, so callers depend on the bank order rather than the later
  ; routine layout.  Entries are grouped below by display/cell services, local
  ; editing, compact-document transactions and viewport/navigation support.
editor_internal_vectors:
editor_enter_command_loop:
    jp enter_editor_command_loop
editor_copy_conditional_field:
    jp copy_conditional_zero_terminated_field
editor_line_cell_address:
    jp line_cell_address_from_column
editor_redraw_status_panel:
    jp redraw_status_panel
editor_redraw_position_and_memory_row:
    jp redraw_position_and_memory_status_row
editor_redraw_document_viewport:
    jp redraw_document_viewport
editor_redraw_cursor_and_ruler:
    jp redraw_cursor_and_ruler_markers
editor_redraw_active_line_and_page_overlay:
    jp redraw_active_line_and_page_overlay
editor_invert_cursor:
    jp invert_cursor_for_current_video_mode
editor_refresh_active_line_cursor_and_markers:
    jp refresh_active_line_cursor_and_markers
editor_run_command_loop:
    jp editor_command_loop
editor_prepare_line_clipboard_span:
    jp prepare_line_clipboard_span
editor_store_line_in_clipboard:
    jp store_line_in_clipboard
editor_recall_line_from_clipboard:
    jp recall_line_from_clipboard
editor_cycle_style_forward:
    jp cycle_typing_style_forward
editor_cycle_style_backward:
    jp cycle_typing_style_backward
editor_take_style_from_cursor:
    jp take_typing_style_from_cursor_cell
editor_set_cursor_cell_style:
    jp set_cursor_cell_to_typing_style
editor_toggle_insert_mode:
    jp toggle_insert_mode
editor_toggle_cursor_between_margins:
    jp toggle_cursor_between_margins
editor_backspace:
    jp backspace_delete_previous_cell
editor_insert_typed_character_with_wordwrap:
    jp insert_typed_character_with_wordwrap
editor_insert_or_overwrite_character:
    jp insert_or_overwrite_typed_character
editor_move_cursor_right:
    jp move_line_cursor_right
editor_move_cursor_left:
    jp move_line_cursor_left
editor_read_ruler_cell:
    jp read_horizontal_ruler_cell
editor_move_to_next_tab:
    jp move_to_next_horizontal_tab
editor_move_to_previous_tab:
    jp move_to_previous_horizontal_tab
editor_insert_blank_at_cursor:
    jp insert_blank_cell_at_cursor
editor_delete_at_cursor:
    jp delete_cell_at_cursor
editor_rebuild_style_status:
    jp rebuild_style_status_stream
editor_decode_line_and_classify_layout:
    jp decode_line_and_classify_layout
editor_replace_serialized_line:
    jp replace_serialized_line
editor_classify_visible_page_boundaries:
    jp classify_visible_page_boundaries
editor_decode_visible_window:
    jp decode_visible_document_window
editor_decode_active_line:
    jp decode_active_document_line
editor_encode_and_commit_active_line:
    jp encode_and_commit_active_line
editor_copy_active_line_to_viewport:
    jp copy_active_line_to_viewport_cache
editor_move_cursor_down:
    jp move_cursor_down_one_line
editor_move_cursor_up:
    jp move_cursor_up_one_line
editor_delete_current_line:
    jp delete_current_line
editor_adjust_document_positions:
    jp adjust_document_positions
editor_refresh_status_and_page_fields:
    jp refresh_status_and_page_fields
editor_render_current_style_sample:
    jp render_current_style_sample
editor_write_character_at_cursor:
    jp write_character_with_current_style_at_cursor
editor_write_character_at_column:
    jp write_character_with_current_style_at_column
editor_write_character_and_style_at_column:
    jp write_character_and_style_at_column
editor_read_character_and_style_at_cursor:
    jp read_character_and_style_at_cursor
editor_read_character_and_style_at_column:
    jp read_character_and_style_at_column
editor_load_cursor_and_viewport:
    jp load_cursor_and_viewport
editor_viewport_cell_address:
    jp viewport_cache_pointer_for_column
editor_restore_line_transfer_buffer:
    jp restore_line_transfer_buffer
editor_move_cells_to_transfer_buffer:
    jp move_cells_to_line_transfer_buffer
editor_prepare_cell_shift_span:
    jp prepare_cell_shift_span
editor_classify_printable_character:
    jp classify_printable_character
editor_divide_line_number_into_page:
    jp divide_line_number_into_page
editor_rebuild_active_line_decorations:
    jp rebuild_active_line_decorations
editor_clear_active_picture_span:
    jp clear_active_picture_span
editor_clear_line_transfer_buffer:
    jp clear_line_transfer_buffer
editor_clear_active_line_buffer:
    jp clear_active_line_buffer
editor_decode_serialized_line:
    jp decode_serialized_line
editor_encode_active_line:
    jp encode_active_line
editor_advance_serialized_line:
    jp advance_serialized_line_cursor
editor_retreat_serialized_line:
    jp retreat_serialized_line_cursor
editor_insert_blank_line_after_current:
    jp insert_blank_line_after_current
editor_adjust_positions_forward:
    jp adjust_document_positions_forward
editor_adjust_positions_backward:
    jp adjust_document_positions_backward
editor_ensure_cursor_visible:
    jp ensure_cursor_is_visible
editor_insert_blank_at_column:
    jp insert_blank_cell_at_column
editor_delete_at_column:
    jp delete_cell_at_column
editor_refresh_cursor_column_status:
    jp refresh_cursor_column_status
editor_paint_ruler_margin_attributes:
    jp paint_ruler_margin_attributes


  ; Persistent editor state, work buffers, panel streams and status text.
  ; Field names are assigned only where independent read/write paths agree.

  ; Document and active-line transaction state.
  ; The document remains compact; one selected line is decoded into 64
  ; character/style cells, edited, encoded in a work buffer and spliced back
  ; only after the replacement is complete.

document_capacity_end:
    defw $FDE8

document_start:
    defw initial_document_stream

document_end:
    defw $BF0F

last_document_line_index:
    defw $0000

replacement_span_start:
    defw serialized_line_work_buffer

replacement_span_end:
    defw $9281

document_splice_start:
    defw initial_document_stream

document_splice_end:
    defw $BF0F

expanded_document_end:
    defw $BF50

replacement_span_length:
    defw $0001

original_span_length:
    defw $0001

document_tail_length:
    defw $0000

editor_attribute:
    defb $38

editor_attribute_secondary:
    defb $30

left_margin_column:
    defb $00

right_margin_column:
    defb $3F

active_line_layout_flags:
    defb $02

active_illustration_record_pointer:
    defw illustration_records

  ; Active line: 64 cells, each character byte followed by one style byte.
  ; Style bit 7 is transient display inversion and is removed before serialization.

edit_line_buffer:
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00

  ; Persistent SS+Q/SS+E line clipboard with the same 64 x 2-byte shape.
  ; Only the inclusive span between the active margins is transferred.

line_clipboard_buffer:
    defb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    defb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    defb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    defb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    defb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    defb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    defb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    defb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20

  ; One-byte empty serialized line used by structural insert/delete paths.

line_buffer_sentinel:
    defb $0D

  ; Scratch serialization buffer. The installed bytes are preserved for parity,
  ; but the first encode replaces them with a complete $0D-terminated line.

serialized_line_work_buffer:
    defb $0D,$0D,$8E,$84,$90,$86,$8E,$84,$90,$86,$8E,$0D,$0D,$84,$8E,$86
    defb $90,$84,$8E,$86,$90,$86,$8E,$86,$86,$8E,$86,$8E,$86,$8E,$86,$90
    defb $84,$8E,$86,$BF,$8E,$86,$BF,$84,$8E,$86,$BF,$90,$BF,$86,$8E,$84
    defb $BF,$86,$8E,$84,$90,$86,$8E,$90,$BF,$8E,$84,$90,$86,$0D,$8E,$43
    defb $0D,$0D,$47,$90,$72,$2E,$6D,$75,$0D,$42,$0D,$41,$42,$0D,$9A,$75
    defb $0D,$54,$30,$42,$4F,$4C,$44,$20,$20,$20,$20,$20,$20,$46,$4E,$54
    defb $30,$49,$4E,$44,$45,$58,$20,$20,$20,$20,$20,$46,$4E,$54,$30,$52
    defb $4F,$4D,$20,$20,$20,$20,$20,$20,$20,$46,$4E,$54,$30,$00,$00,$01

insert_mode_panel_stream:
    defb $01,$49,$6E,$73,$65,$72,$74,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$56,$00,$49,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

editor_descriptor_pointer:
    defw $A1D4
    defb $01

current_line_column:
    defb $00

document_cursor:
    defw $0000

active_line_stream_start:
    defw initial_document_stream

active_line_stream_end:
    defw $BF0F

viewport_document_start:
    defw $0000

viewport_line_pointer:
    defw initial_document_stream

line_layout_flags:
    defb $02,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

horizontal_window_origin:
    defb $00

  ; Runtime page length in 12-dot editor lines.  The Print menu rebuilds it as
  ; `Dlines * 2`; page status, viewport classification and Pagemarks all consume
  ; this derived byte rather than reading the saved 24-dot-band count directly.
logical_lines_per_page:
    defb $3C  ; default 30 Dlines × 2

  ; The style sample is itself a character/style pair.  Rendering IX=$939B
  ; therefore draws an ``A`` using the exact style currently selected for typing.
style_sample_character:
style_panel_descriptor:
    defb "A"  ; sample glyph shown in the upper-right status area
current_style_byte:
    defb $00  ; bits 0-5 are persistent style; bits 6-7 are transient/reserved

  ; Each font slot has a fourteen-byte filename record: ten editable/display
  ; bytes followed by the fixed FNT extension and a zero terminator.  The first
  ; seven base-name bytes are copied to BASIC n$ during LOAD/SAVE/CAT.
font_1_filename_object:
    defb "Normal    ","FNT","0"  ; slot 1; unused tail byte is historically ASCII 0
font_2_filename_object:
    defb "Bold      ","FNT",0  ; slot 2 resident raster bank
font_3_filename_object:
    defb "Index     ","FNT",0  ; slot 3 resident raster bank
font_4_filename_object:
    defb "Clasic    ","FNT",0  ; slot 4 resident raster bank

insert_mode_flag:
    defb $FF

video_32_column_mode_flag:
    defb $00

page_marks_enabled_flag:
    defb $FF

word_wrap_flag:
    defb $FF  ; low byte / flag

insert_mode_label:
    defb $49,$6E,$73,$65,$72,$74,$00  ; "Insert" stream; word accesses overlap its first byte

  ; Temporary 64-cell transfer buffer used by Split and Wordwrap.
  ; Moving cells here blanks their former positions in the active line.

line_transfer_buffer:
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00
    defb $20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00,$20,$00

illustration_table_pointer:
    defw illustration_records

block_start_pointer:
    defw no_block_line_sentinel

block_end_pointer:
    defw no_block_line_sentinel

vertical_marker_1:
    defw $0000

vertical_marker_2:
    defw $0000

vertical_marker_3:
    defw $0000

vertical_marker_4:
    defw $0000

reform_generated_block_start:
    defw $0000

reform_generated_block_end_exclusive:
    defw $0000

status_line_template:
    defb $43,$75,$72,$73,$6F,$72,$3A

status_cursor_field:
    defb $20,$20,$30,$2C

status_cursor_column:
    defb $20,$30,$20,$20,$50,$61,$67,$65,$3A

status_page_field:
    defb $20,$30,$20,$50,$61,$67,$65,$6C,$69,$6E,$65,$3A

status_page_line_field:
    defb $20,$30,$20,$20,$20,$4C,$65,$6E,$67,$74,$68,$3A

status_length_field:
    defb $20,$20,$20,$20,$31,$20,$46,$72,$65,$65,$3A

status_free_field:
    defb $31,$36,$30,$38,$39,$20,$20,$20,$20,$20,$20,$41,$4C,$55,$50,$44
    defb $4F,$55,$4C,$55,$52,$44,$4C,$44,$52,$72,$61,$72,$6F,$72,$65,$6E
    defb $65,$70,$6F,$63,$68,$76,$79,$6B,$61,$6F,$76,$6E,$6F,$73,$74,$69
    defb $74,$61,$7A,$69,$6B,$6E,$79,$6E,$69,$74,$65,$65,$6E,$74,$69,$63
    defb $65,$6A,$65,$69,$6E,$86,$90,$6D,$82,$70,$88,$6E,$90,$6E,$82,$61
    defb $86,$88,$90,$86,$65,$00

current_illustration_record_pointer:
    defw illustration_records

command_table_pointer:
    defw editor_command_table

command_fallback_pointer:
    defw enter_extended_mode

command_error_pointer:
    defw show_out_of_memory_error



  ; ACTIVE-LINE DISPLAY AND CELL ACCESS SERVICES
  ; These helpers connect the decoded 64-cell line, status rows, ruler
  ; attributes and the two viewport renderers.  Character and style bytes always
  ; travel as a pair.

decode_style_control_into_d:
    jp apply_serialized_style_control

  ; Copy a zero-terminated field from HL to DE.  Bit 0 of A selects the source
  ; characters; when clear, equal-length spaces are written instead.  Toggle
  ; commands use this to install or erase a status label through one path.
copy_conditional_zero_terminated_field:
    ld c,a

copy_next_conditional_field_character:
    ld a,(hl)
    and a
    ret z
    bit 0,c
    jr nz,store_next_conditional_field_character
    ld a,$20

store_next_conditional_field_character:
    ld (de),a
    inc hl
    inc de
    jr copy_next_conditional_field_character

  ; Translate a zero-based text column into the corresponding two-byte cell
  ; inside edit_line_buffer. All interactive mutation preserves character/style pairs.

line_cell_address_from_column:
    ld de,edit_line_buffer  ; cell address = edit_line_buffer + column*2
    ld l,a
    ld h,$00
    add hl,hl
    add hl,de

return_from_command:
    ret

update_toggle_status_label:
    call copy_conditional_zero_terminated_field      ; copy the optional status text only when its flag is active
    jp redraw_status_panel

redraw_position_and_memory_status_row:
    ld ix,status_line_template                 ; point IX at status line template
    ld b,$01
    call render_64_column_status_row_service         ; draw the status text with paired four-pixel glyphs
    jr render_current_style_sample

  ; Redraw the first editor row, rebuild its mode labels, then render the sample
  ; ``A`` at the far right through the same style engine used for document text.
redraw_status_panel:
    call redraw_keyboard_status

render_current_style_sample:
    push af  ; the status refresh preserves its caller's result flags/value
    ld ix,style_sample_character  ; character byte followed immediately by current_style_byte
    ld hl,$401F  ; rightmost byte column of the top bitmap row
    call render_styled_character                     ; synthesize the selected font/style row into the print or display raster
    pop af
    ret

  ; Write the pending character in C at the cursor and apply the current style.
  ; The existing transient inversion bit is preserved while the saved style bits are replaced.

write_character_with_current_style_at_cursor:
    ld a,(current_style_byte)                  ; read current style byte
    ld b,a

write_character_with_current_style_at_column:
    ld a,(current_line_column)                 ; fetch current line column

write_character_and_style_at_column:
    call line_cell_address_from_column               ; translate the logical column into its character/style cell pair
    ld (hl),c  ; store the character byte
    inc hl
    ld a,(hl)
    and $80  ; retain only transient inverse/highlight state
    ld (hl),a
    ld a,b
    and $7F  ; saved style never includes the transient bit
    or (hl)
    ld (hl),a
    dec hl
    ret

  ; Read the complete character/style cell at the current cursor column.

read_character_and_style_at_cursor:
    ld a,(current_line_column)                 ; fetch current line column

read_character_and_style_at_column:
    call line_cell_address_from_column               ; translate the logical column into its character/style cell pair
    ld c,(hl)
    inc hl
    ld b,(hl)
    dec hl
    ret

  ; Derive the selected line's on-screen row from document_cursor minus
  ; viewport_document_start.  B is returned with the two-row status/ruler offset
  ; already added, ready for the 12-pixel row-address services.
load_cursor_and_viewport:
    ld hl,(document_cursor)                    ; load active document-line pointer
    ld de,(viewport_document_start)            ; load first document line visible in the viewport
    and a
    sbc hl,de
    ld b,l
    inc b
    inc b
    ret

  ; Rebuild the ruler's 32 attribute cells from the active left and right
  ; margins.  The editable span receives the normal editor attribute; cells
  ; outside it receive the secondary attribute.  Odd margin columns are rounded
  ; to the containing half-width attribute cell.
paint_ruler_margin_attributes:
    ld de,left_margin_column                   ; select left margin column
    ld a,(de)
    res 0,a                                      ; align the left margin to its containing attribute cell
    ld (de),a
    ld hl,$5840
    ld c,a
    srl a
    and a
    jr z,paint_editable_ruler_span
    ld b,a
    ld a,(editor_attribute_secondary)          ; read editor attribute secondary

paint_left_ruler_margin:
    ld (hl),a
    inc hl
    djnz paint_left_ruler_margin

paint_editable_ruler_span:
    inc de
    ld a,(de)
    res 0,a
    inc a
    ld (de),a
    ld b,a
    sub c
    srl a
    inc a
    ld c,b
    ld b,a
    ld a,(editor_attribute)                    ; read editor colour attribute

paint_editable_ruler_attributes:
    ld (hl),a
    inc hl
    djnz paint_editable_ruler_attributes
    ld a,$3F
    sub c
    srl a
    ret z
    ld b,a
    ld a,(editor_attribute_secondary)          ; read editor attribute secondary

paint_right_ruler_margin:
    ld (hl),a
    inc hl
    djnz paint_right_ruler_margin
    ret

  ; Repaint the whole text window in the selected video mode, then restore ruler
  ; attributes and transient page-boundary overlays.  The decoded fourteen-line
  ; cache is the sole text source; compact document bytes are never rendered directly.
redraw_document_viewport:
    call paint_ruler_margin_attributes               ; mark active margins and tab stops in the ruler row
    call test_32_column_video_mode                   ; select the WYSIWYG or 64-column rendering path
    jr z,render_64_column_viewport

  ; Paint the 32 visible WYSIWYG columns as vertical slices through all fourteen
  ; cached lines.  This ordering reuses the one-column renderer and makes a later
  ; one-byte horizontal scroll cheap to repair.
render_32_column_viewport:
    ld a,(horizontal_window_origin)            ; read horizontal window origin
    call viewport_cache_pointer_for_column           ; resolve the visible cache cell for this logical column
    ld b,$20
    ld a,$00

render_next_32_column_screen_column:
    push bc
    push ix
    push af
    call render_32_column_vertical_slice_service     ; paint the styled WYSIWYG slice for this logical line
    pop af
    pop ix
    pop bc
    inc a
    inc ix
    inc ix
    djnz render_next_32_column_screen_column
    call expand_ruler_attributes_for_32_column_view  ; stretch ruler cells to match the double-width viewport

  ; Pagemarks are a display overlay, never document content.  The fourteen-byte
  ; viewport classification cache carries bit 1 for each exact page start.  When
  ; enabled, those rows are XORed with $CC, producing a reversible dashed rule;
  ; disabling Pagemarks leaves both the decoded cells and compact stream untouched.
apply_page_boundary_overlay:
    call test_page_marks_enabled  ; test the persistent Pagemarks toggle
    ret z  ; no bitmap mutation when disabled
    ld hl,line_layout_flags  ; first visible-line classification byte
    ld b,$02  ; bitmap row index corresponding to visible line zero

scan_next_visible_page_mark:
    push bc  ; preserve bitmap row index
    push hl  ; preserve classification cursor
    ld a,(hl)
    bit 1,a  ; exact page-start flag from the divider
    jr z,advance_visible_page_mark_scan  ; ordinary line needs no overlay
    call invert_bitmap_row_pattern  ; XOR $CC across the complete 32-byte screen row

advance_visible_page_mark_scan:
    pop hl
    pop bc
    inc hl  ; next of fourteen visible classification bytes
    inc b  ; next logical text row on screen
    ld a,b
    cp $10  ; rows 2..15 cover the fourteen-line editor window
    jr c,scan_next_visible_page_mark
    ret

  ; Paint all fourteen cached lines in overview mode, copy the ruler attribute
  ; row through the text area and finally apply Pagemarks as an XOR overlay.
render_64_column_viewport:
    ld ix,visible_line_cache                   ; select fourteen-line display cache as the working area
    ld b,$02

render_next_64_column_document_row:
    push bc
    call render_64_column_text_row_service           ; draw the complete logical line with the half-width overview font
    pop bc
    inc b
    ld a,b
    cp $10
    jr nz,render_next_64_column_document_row
    ld hl,$5840
    ld de,$5860
    ld b,$15
    call copy_attribute_rows
    jr apply_page_boundary_overlay

copy_attribute_rows:
    push bc
    push hl
    ld bc,$0020
    ldir                                       ; copy the complete prepared byte span
    pop hl
    pop bc
    djnz copy_attribute_rows
    ret

  ; Expand sixteen half-width ruler attributes into thirty-two WYSIWYG cells at
  ; the current horizontal origin.  An odd origin needs one unpaired cell at each
  ; edge; an even origin duplicates every source attribute exactly twice.
expand_ruler_attributes_for_32_column_view:
    ld a,(horizontal_window_origin)            ; read horizontal window origin
    srl a
    push af
    ld l,a
    ld h,$00
    ld de,$5840
    add hl,de
    ld de,$5860
    pop af
    jr c,expand_odd_origin_ruler_attributes
    ld b,$10
    call duplicate_attribute_cell

copy_remaining_attribute_rows:
    ld hl,$5860
    ld b,$14
    jp copy_attribute_rows

expand_odd_origin_ruler_attributes:
    ldi
    ld b,$0F
    call duplicate_attribute_cell
    ldi
    jr copy_remaining_attribute_rows

duplicate_attribute_cell:
    ld a,(hl)
    ld (de),a
    inc de
    ld (de),a
    inc de
    inc hl
    djnz duplicate_attribute_cell
    ret

viewport_cache_pointer_for_column:
    add a a                                      ; convert a text column to a character/style byte offset
    ld ixl,a
    ld ixh,$00
    ld de,visible_line_cache                   ; select fourteen-line display cache as the working area
    add ix,de
    ret

test_32_column_video_mode:
    ld a,(video_32_column_mode_flag)           ; inspect 32-column WYSIWYG mode
    and a
    ret

scroll_32_column_window_left_if_needed:
    sub (hl)
    neg
    dec a
    jr nz,place_cursor_at_left_window_edge
    call apply_page_boundary_overlay                 ; add the transient page-break marker after line rendering
    call shift_bitmap_right_one_byte
    ld hl,horizontal_window_origin             ; select horizontal window origin
    dec (hl)
    ld a,(hl)
    call viewport_cache_pointer_for_column           ; resolve the visible cache cell for this logical column
    ld a,$00
    call render_32_column_vertical_slice_service     ; paint the styled WYSIWYG slice for this logical line
    call apply_page_boundary_overlay                 ; add the transient page-break marker after line rendering
    call expand_ruler_attributes_for_32_column_view  ; stretch ruler cells to match the double-width viewport
    jr redraw_active_line_in_32_column_mode

place_cursor_at_left_window_edge:
    ld a,(current_line_column)                 ; fetch current line column
    ld (horizontal_window_origin),a            ; store horizontal window origin
    call render_32_column_viewport
    jr redraw_active_line_in_32_column_mode

scroll_32_column_window_right_if_needed:
    sub b
    neg
    dec a
    jr nz,place_cursor_at_right_window_edge
    call apply_page_boundary_overlay                 ; add the transient page-break marker after line rendering
    call shift_bitmap_left_one_byte
    ld hl,horizontal_window_origin             ; select horizontal window origin
    inc (hl)
    ld a,(hl)
    add a $1F
    call viewport_cache_pointer_for_column           ; resolve the visible cache cell for this logical column
    ld a,$1F
    call render_32_column_vertical_slice_service     ; paint the styled WYSIWYG slice for this logical line
    call expand_ruler_attributes_for_32_column_view  ; stretch ruler cells to match the double-width viewport
    call apply_page_boundary_overlay                 ; add the transient page-break marker after line rendering
    jr redraw_active_line_in_32_column_mode

place_cursor_at_right_window_edge:
    ld a,(current_line_column)                 ; fetch current line column
    sub $1F
    ld (horizontal_window_origin),a            ; store horizontal window origin
    call render_32_column_viewport
    jr redraw_active_line_in_32_column_mode

test_page_marks_enabled:
    ld a,(page_marks_enabled_flag)  ; Pagemarks flag: $FF enabled, $00 disabled
    and a
    ret

  ; Keep current_line_column inside the 32-column horizontal window.  A one-cell
  ; escape shifts the existing bitmap and paints only the exposed slice; a larger
  ; jump recentres by redrawing the complete viewport.
keep_cursor_inside_32_column_window:
    ld hl,horizontal_window_origin             ; select horizontal window origin
    ld a,(current_line_column)                 ; fetch current line column
    cp (hl)
    jr c,scroll_32_column_window_left_if_needed
    ld b,a
    ld a,(hl)
    add a $1F
    cp b
    jr c,scroll_32_column_window_right_if_needed

redraw_active_line_in_32_column_mode:
    call load_cursor_and_viewport                    ; reload the cursor and viewport anchors before changing the active line
    ld a,(horizontal_window_origin)            ; read horizontal window origin
    call line_cell_address_from_column               ; translate the logical column into its character/style cell pair
    push hl
    pop ix
    jp render_32_column_text_row_service

invert_32_column_cursor:
    ld a,(current_line_column)                 ; fetch current line column
    ld hl,horizontal_window_origin             ; select horizontal window origin
    sub (hl)
    jp invert_32_column_cursor_service

redraw_active_line_in_64_column_mode:
    call load_cursor_and_viewport                    ; reload the cursor and viewport anchors before changing the active line
    ld ix,edit_line_buffer                     ; select expanded 64-cell edit buffer as the working area
    jp render_64_column_text_row_service

invert_64_column_cursor:
    ld a,(current_line_column)                 ; fetch current line column
    jp invert_64_column_cursor_service

  ; Reapply the transient column marker, decimal cursor field and horizontal
  ; window marker after a cursor or viewport change.
redraw_cursor_and_ruler_markers:
    ld a,(current_line_column)                 ; fetch current line column
    call draw_column_marker
    call refresh_cursor_column_status                ; redraw the two-character column display after horizontal movement
    call test_32_column_video_mode                   ; select the WYSIWYG or 64-column rendering path
    ret z
    ld a,(horizontal_window_origin)            ; read horizontal window origin
    jp draw_vertical_marker

refresh_cursor_column_status:
    ld hl,(current_line_column)                ; load current line column
    ld h,$00
    ld ix,status_cursor_column                 ; select status cursor column
    ld a,$02                                     ; the cursor-column field is always two decimal cells
    call format_unsigned_decimal                     ; write the value into its fixed-width decimal field
    ld a,(status_cursor_column)                ; read status cursor column
    ld bc,$010B
    call draw_ui_character_cell_service
    ld a,(status_cursor_column+1)
    inc c
    jp draw_ui_character_cell_service

  ; Repaint the selected decoded line in the current video mode and, when that
  ; line is an exact page start, reapply the reversible dashed Pagemark.
redraw_active_line_and_page_overlay:
    call test_32_column_video_mode                   ; select the WYSIWYG or 64-column rendering path
    push af
    call nz,keep_cursor_inside_32_column_window
    pop af
    call z,redraw_active_line_in_64_column_mode
    call test_page_marks_enabled
    ret z
    ld a,(active_line_layout_flags)            ; inspect transient line-decoration flags
    bit 1,a
    ret z
    call load_cursor_and_viewport                    ; reload the cursor and viewport anchors before changing the active line
    jp invert_bitmap_row_pattern

invert_cursor_for_current_video_mode:
    call test_32_column_video_mode                   ; select the WYSIWYG or 64-column rendering path
    jp nz,invert_32_column_cursor
    jp invert_64_column_cursor

refresh_active_line_cursor_and_markers:
    call redraw_active_line_and_page_overlay
    call invert_cursor_for_current_video_mode        ; XOR the cursor shape appropriate to the active viewport
    jp redraw_cursor_and_ruler_markers


  ; INTERACTIVE COMMAND LOOP AND LOCAL LINE EDITING
  ; Each loop rebuilds transient decoration, paints the cursor, reads one
  ; normalized key and dispatches either a printable character or an editor
  ; command.

  ; Establish a coherent editor screen before accepting input: decode the visible
  ; window, paint it, rebuild status text, refresh numeric fields and decode the
  ; selected compact line into the active 64-cell buffer.
enter_editor_command_loop:
    call decode_visible_document_window              ; expand the lines needed by the current viewport
    call redraw_document_viewport                    ; rasterize the current document window into the editor screen
    call rebuild_style_status_stream
    call redraw_status_panel                         ; rebuild the mode and style presentation after the state change
    call refresh_status_fields                       ; format all dynamic values in the information row
    call decode_active_document_line                 ; expand the compact line into editable character/style cells

  ; One interactive iteration.  Transient block/picture decoration and cursor
  ; overlays are rebuilt before input.  Printable bytes go directly to the
  ; Wordwrap path; all other keys are looked up in the mutable command table.
editor_command_loop:
    call rebuild_active_line_decorations             ; restore cursor, block and page overlays after redrawing
    call refresh_active_line_cursor_and_markers      ; redraw the active line and its transient overlays
    call read_command_key
    call classify_printable_character                ; separate printable cells from style and line-control bytes
    jr nz,dispatch_editor_command
    call insert_typed_character_with_wordwrap        ; insert the key and transfer an overflowing word when necessary
    jr editor_command_loop

  ; Dispatch the normalized non-printable key through command_table_pointer.
  ; Modal sub-editors can replace that pointer temporarily while reusing the same
  ; cursor, redraw and input loop.
dispatch_editor_command:
    ld hl,(command_table_pointer)              ; load active command-dispatch table
    call dispatch_tagged_table                   ; look up the key and tail-call its three-byte binding
    jr editor_command_loop

  ; Key-command dispatch records: one key byte followed by a little-endian
  ; handler address.  Key zero supplies the default return handler.
editor_command_table:
command_binding_00:
    defb $08
    defw move_line_cursor_left
command_binding_01:
    defb $09
    defw move_line_cursor_right
command_binding_02:
    defb $0C
    defw backspace_delete_previous_cell
command_binding_03:
    defb $07
    defw toggle_cursor_between_margins
command_binding_04:
    defb $04
    defw insert_blank_cell_at_cursor
command_binding_05:
    defb $05
    defw delete_cell_at_cursor
command_binding_06:
    defb $AC
    defw toggle_insert_mode
command_binding_07:
    defb $CB
    defw cycle_typing_style_forward
command_binding_08:
    defb $CC
    defw cycle_typing_style_backward
command_binding_09:
    defb $E2
    defw take_typing_style_from_cursor_cell
command_binding_10:
    defb $CD
    defw set_cursor_cell_to_typing_style
command_binding_11:
    defb $01
    defw move_to_next_horizontal_tab
command_binding_12:
    defb $02
    defw move_to_previous_horizontal_tab
command_binding_13:
    defb $C7
    defw store_line_in_clipboard
command_binding_14:
    defb $C8
    defw recall_line_from_clipboard
command_binding_15:
    defb $0B
    defw move_cursor_up_one_line
command_binding_16:
    defb $0A
    defw move_cursor_down_one_line
command_binding_17:
    defb $0D
    defw insert_blank_line_after_current
command_binding_18:
    defb $1A
    defw insert_blank_line_before_current
command_binding_19:
    defb $1B
    defw split_line_at_cursor
command_binding_20:
    defb $C9
    defw delete_current_line
command_binding_21:
    defb $0E
    defw dispatch_command_fallback
command_binding_22:
    defb $00
    defw return_from_command


return_from_unhandled_command:
    pop hl
    ret

dispatch_command_fallback:
    ld hl,(command_fallback_pointer)           ; load command fallback pointer
    jp (hl)

  ; Derive one margin-limited line-clipboard transfer.
  ; BC is the byte count; DE and HL address matching cells in the active line and clipboard.

  ; Convert the inclusive active-margin span into a byte count and matching
  ; pointers in edit_line_buffer and line_clipboard_buffer.  Clipboard operations
  ; therefore preserve complete character/style cells and ignore text outside the margins.
prepare_line_clipboard_span:
    ld a,(right_margin_column)                 ; read right margin column
    ld hl,left_margin_column                   ; select left margin column
    sub (hl)
    inc a  ; clipboard span includes both margin columns
    add a a  ; convert cells to bytes
    ld c,a
    ld b,$00
    ld a,(hl)
    call line_cell_address_from_column               ; translate the logical column into its character/style cell pair
    ex de,hl
    ld hl,$0080
    add hl,de
    ret

store_line_in_clipboard:
    call clear_active_picture_span                   ; remove picture reservation flags before rebuilding the line
    call prepare_line_clipboard_span
    ex de,hl
    ldir                                       ; save the complete 64-cell character/style line in the clipboard
    ret

recall_line_from_clipboard:
    call prepare_line_clipboard_span
    ldir                                       ; restore the complete 64-cell line from the clipboard
    ret

  ; GRAPH-mode SS+F/SS+G provide a quick cycle through the 32 combinations
  ; represented by bits 0-4.  Superscript and transient high bits are preserved.
cycle_typing_style_forward:
    ld hl,current_style_byte                   ; select current style byte
    ld a,(hl)
    inc a

wrap_cycled_style_low_field:
    and $1F  ; wrap bold/italic/font/underline as a five-bit counter

merge_cycled_style_with_high_field:
    ld b,a
    ld a,(hl)
    and $E0  ; retain superscript, reserved and transient bits
    or b
    ld (hl),a
    call rebuild_style_status_stream
    jp redraw_status_panel

cycle_typing_style_backward:
    ld hl,current_style_byte                   ; select current style byte
    ld a,(hl)
    dec a
    jr wrap_cycled_style_low_field

  ; GRAPH-mode SS+A samples the cell beneath the cursor.  The historical merge
  ; preserves the current high field while importing all six persistent bits;
  ; thus sampled superscript can be set, while an already active superscript is
  ; not cleared by a non-superscript cell.
take_typing_style_from_cursor_cell:
    call read_character_and_style_at_cursor          ; load the current cell for style-sensitive editing
    ld a,b  ; sampled style
    ld hl,current_style_byte                   ; select current style byte
    and $3F  ; remove inverse and reserved bit
    jr merge_cycled_style_with_high_field

  ; GRAPH-mode SS+D rewrites the current cell with current_style_byte and then
  ; advances exactly as an ordinary cursor-right command.
set_cursor_cell_to_typing_style:
    call read_character_and_style_at_cursor  ; preserve its character in C
    call write_character_with_current_style_at_cursor  ; replace only the persistent style field
    jp move_line_cursor_right

  ; Complement the insert flag, update its five-cell status label and repaint the
  ; top status row.  The flag uses zero/ones semantics so CPL is the complete toggle.
toggle_insert_mode:
    ld a,(insert_mode_flag)                    ; inspect insert mode flag
    cpl                                          ; toggle between zero and all-ones state
    ld (insert_mode_flag),a                    ; publish insert mode flag
    ld de,insert_status_field                  ; select insert status field
    ld hl,insert_mode_label                    ; select insert mode label
    jp update_toggle_status_label

  ; EDIT alternates the cursor between the active left and right margins.  When
  ; invoked elsewhere it first jumps to the left margin; a second invocation at
  ; that exact column jumps to the right margin.
toggle_cursor_between_margins:
    ld hl,current_line_column                  ; point HL at current line column
    ld a,(left_margin_column)                  ; read left margin column
    cp (hl)
    ld (hl),a
    ret nz
    ld a,(right_margin_column)                 ; read right margin column
    ld (hl),a
    ret

  ; Move left and blank the reached cell.  In overwrite mode the gap remains;
  ; in Insert mode the normal delete helper closes it and blanks the right margin.
backspace_delete_previous_cell:
    call move_line_cursor_left
    ret z
    ld bc,$0020
    call write_character_and_style_at_column
    ld a,(insert_mode_flag)                    ; inspect insert mode flag
    and a
    call nz,delete_cell_at_cursor                    ; close the current cell gap and preserve the line terminator
    ret

  ; Extend a wrapped word left over an isolated one-letter Czech preposition.
  ; Lowercase a, i, u and o are deliberately excluded from this typographic rule.

include_single_letter_preposition_in_wrapped_word:
    push hl
    pop ix
    ld a,$20
    cp (ix-2)
    jp z,transfer_wrapped_word_to_new_line
    cp (ix-4)
    jp nz,transfer_wrapped_word_to_new_line
    ld a,(ix-2)
    cp $61
    jp z,transfer_wrapped_word_to_new_line
    cp $69
    jp z,transfer_wrapped_word_to_new_line
    cp $75
    jp z,transfer_wrapped_word_to_new_line
    cp $6F
    jp z,transfer_wrapped_word_to_new_line
    ld a,b
    add a $03
    cp c
    jp nc,transfer_wrapped_word_to_new_line
    dec hl
    dec hl
    dec hl
    dec hl
    inc b
    inc b
    jp transfer_wrapped_word_to_new_line

  ; Process one printable key in C. Away from an occupied right margin, control
  ; falls into normal insert/overwrite. Otherwise the final word is transferred
  ; to a new serialized line before the pending character is applied.

insert_typed_character_with_wordwrap:
    push af
    call clear_active_picture_span                   ; remove picture reservation flags before rebuilding the line
    pop af
    ld c,a
    ld a,(word_wrap_flag)                      ; inspect Wordwrap state
    and a
    jr z,insert_or_overwrite_typed_character
    ld a,(current_line_column)                 ; fetch current line column
    ld hl,right_margin_column                  ; select right margin column
    cp (hl)
    jr nz,insert_or_overwrite_typed_character
    ld a,c
    cp $20
    jp z,insert_blank_line_after_current  ; a typed space at the full margin starts a blank following line
    push bc
    call clear_line_transfer_buffer                  ; reset the staging area before moving line cells
    ld a,(right_margin_column)                 ; read right margin column
    dec a
    call line_cell_address_from_column
    ld bc,(left_margin_column)                 ; load left margin column
    sub c
    ld c,a
    ld b,$00

scan_backward_for_wrapped_word:
    ld a,(hl)  ; walk backward through character bytes
    cp $20
    jr z,include_single_letter_preposition_in_wrapped_word
    dec hl
    dec hl
    inc b
    ld a,b
    cp c
    jr c,scan_backward_for_wrapped_word
    ld b,$00

transfer_wrapped_word_to_new_line:
    inc hl  ; HL now addresses the first cell moved to the new line
    inc hl
    push bc
    push hl
    ld hl,(left_margin_column)                 ; load left margin column
    ld h,$00
    add hl,hl
    ld de,line_transfer_buffer                 ; select line transfer buffer as the working area
    add hl,de
    ex de,hl
    pop hl
    ld a,b
    and a
    call nz,copy_line_cells
    call insert_blank_line_after_current             ; open one serialized line slot below the current line
    call restore_line_transfer_buffer                ; copy the staged cells back into the active line
    pop bc
    ld a,(left_margin_column)                  ; read left margin column
    add a b
    ld d,a
    ld (current_line_column),a                 ; store the updated current line column
    pop bc
    ld a,c
    cp $20
    ret z

  ; Apply one printable character in C.  Insert mode first opens a safe blank
  ; cell; overwrite mode writes directly.  The routine returns NZ when insertion
  ; could not proceed because the right-margin cell was occupied.
insert_or_overwrite_typed_character:
    ld a,(insert_mode_flag)                    ; inspect insert mode flag
    and a
    push bc
    call nz,insert_blank_cell_at_cursor              ; open one editable cell at the cursor position
    pop bc
    ret nz                                       ; propagate a full-right-margin insertion failure
    call write_character_with_current_style_at_cursor ; store the glyph together with the active typing style

move_line_cursor_right:
    ld a,(current_line_column)                 ; fetch current line column
    cp $3F
    ret z
    inc a
    ld (current_line_column),a                 ; store the updated current line column
    ret

  ; Restore all 64 character/style cells after Split or Wordwrap used the
  ; transfer buffer as temporary ownership of a line suffix.
restore_line_transfer_buffer:
    ld hl,line_transfer_buffer                 ; select line transfer buffer as the working area
    ld de,edit_line_buffer                     ; select expanded 64-cell edit buffer as the working area
    ld bc,$0080
    ldir                                       ; copy the complete prepared byte span
    ret

  ; Move B complete cells from HL to DE while blanking their old positions.
  ; Transient inverse is stripped from the saved style, then active decorations
  ; are reconstructed around the now-shorter line.
move_cells_to_line_transfer_buffer:
    ld a,(hl)
    ld (de),a
    ld (hl),$20
    inc hl
    inc de
    ld a,(hl)
    res 7,a  ; clipboard/transfer storage drops transient inversion
    ld (de),a
    ld (hl),$00
    inc hl
    inc de
    djnz move_cells_to_line_transfer_buffer
    jp rebuild_active_line_decorations

move_line_cursor_left:
    ld a,(current_line_column)                 ; fetch current line column
    and a
    ret z
    dec a
    ld (current_line_column),a                 ; store the updated current line column
    cp $C8                                       ; successful movement returns NZ without loading a separate flag
    ret

  ; Test a candidate column against an explicit margin and the two ruler glyphs
  ; which represent tab stops.  Z is returned for any accepted stopping point.
test_cursor_against_bound_or_ruler_stop:
    cp (hl)
    ret z
    call read_horizontal_ruler_cell                  ; inspect the tab or margin marker under the current column
    cp $AA
    ret z
    cp $AB
    ret

read_horizontal_ruler_cell:
    ld l,a
    ld h,$00
    ld de,(horizontal_ruler_pointer)           ; load horizontal ruler pointer
    add hl,de
    ld a,(hl)
    ret

move_to_next_horizontal_tab:
    call move_line_cursor_right
    ld hl,right_margin_column                  ; select right margin column
    call test_cursor_against_bound_or_ruler_stop
    ret z
    jr move_to_next_horizontal_tab

move_to_previous_horizontal_tab:
    call move_line_cursor_left
    ld hl,left_margin_column                   ; select left margin column
    call test_cursor_against_bound_or_ruler_stop
    ret z
    jr move_to_previous_horizontal_tab

  ; Prepare a two-byte-cell shift bounded by the active right margin.
  ; DE identifies the target cell, HL the final margin cell and BC the byte distance.

prepare_cell_shift_span:
    ld c,a
    call line_cell_address_from_column
    push hl
    ld a,(right_margin_column)                 ; read right margin column
    ld b,a
    sub c
    jr nc,prepare_nonempty_cell_shift
    ld c,$00
    jr finish_cell_shift_setup

prepare_nonempty_cell_shift:
    add a a
    ld c,a
    ld a,b
    ld b,$00
    call line_cell_address_from_column

finish_cell_shift_setup:
    pop de
    ret

  ; Insert one blank character/style cell. The operation succeeds only when the
  ; last cell inside the right margin is blank, so LDDR cannot discard text.

insert_blank_cell_at_cursor:
    ld a,(current_line_column)                 ; fetch current line column

insert_blank_cell_at_column:
    call prepare_cell_shift_span                     ; derive the byte span affected by the insert/delete operation
    ld a,(hl)  ; insertion is safe only when the final margin cell is blank
    cp $20
    ret nz
    ld a,c
    and a
    jr z,return_cell_shift_failure
    push de
    ld d,h
    ld e,l
    dec hl
    inc de
    lddr  ; open one two-byte cell from right to left

blank_vacated_cell_and_succeed:
    pop hl
    ld (hl),$20
    inc hl
    ld (hl),$00
    cp a
    ret

return_cell_shift_failure:
    push bc
    ld b,a
    xor a
    cp $01
    ld a,b
    pop bc
    ret

  ; Delete one character/style cell, close the gap with LDIR and blank the
  ; vacated final cell inside the right margin.

delete_cell_at_cursor:
    ld a,(current_line_column)                 ; fetch current line column

delete_cell_at_column:
    call prepare_cell_shift_span                     ; derive the byte span affected by the insert/delete operation
    ld a,c
    and a
    ret z
    push hl
    ld h,d
    ld l,e
    inc hl
    inc hl
    ldir  ; close one two-byte cell from left to right
    jr blank_vacated_cell_and_succeed

classify_printable_character:
    cp $20
    jr c,return_cell_shift_failure
    cp $A0
    jr nc,return_cell_shift_failure
    cp a
    ret

append_two_status_spaces:
    ld a,$20
    jr append_doubled_status_glyph

append_doubled_status_glyph_and_advance:
    call append_doubled_status_glyph
    call advance_nonblank_status_glyph_code

append_doubled_status_glyph:
    call append_status_stream_character

append_status_stream_character:
    ld (de),a
    inc de
    ret

advance_nonblank_status_glyph_code:
    cp $20
    ret z
    inc a
    ret


  ; STATUS, PAGE AND LAYOUT CLASSIFICATION
  ; Status text is rebuilt from live state.  Page, block and illustration flags
  ; classify decoded lines but never become document bytes.

  ; Reconstruct the mutable style/font segment of the first status row from
  ; current_style_byte and the selected font filename object.  Effect indicators
  ; are emitted as compact UI glyphs and the sample 'A' is redrawn separately.
rebuild_style_status_stream:
    ld a,(current_style_byte)                  ; read current style byte
    ld b,a  ; retain one coherent snapshot throughout the update
    ld de,style_effect_status_field            ; select style effect status field
    bit 4,b
    ld a,$20
    jr z,emit_bold_status_marker
    ld a,$B1

emit_bold_status_marker:
    call append_doubled_status_glyph_and_advance     ; append the two half-width copies used by the status font
    call advance_nonblank_status_glyph_code
    call append_doubled_status_glyph_and_advance     ; append the two half-width copies used by the status font
    call append_two_status_spaces
    bit 0,b
    ld a,$20
    jr z,emit_underline_status_marker
    ld a,$B5

emit_underline_status_marker:
    call append_doubled_status_glyph_and_advance     ; append the two half-width copies used by the status font
    call append_two_status_spaces
    bit 1,b
    ld a,$20
    jr z,emit_italic_status_marker
    ld a,$B7

emit_italic_status_marker:
    call append_doubled_status_glyph_and_advance     ; append the two half-width copies used by the status font
    ld a,$20
    ld (de),a
    inc de
    bit 5,b
    ld a,$20
    jr z,emit_superscript_and_font_status
    ld a,$5E

emit_superscript_and_font_status:
    ld (de),a
    inc de
    ld a,$20
    ld (de),a
    inc de
    ld a,b
    rrca
    rrca
    and $03
    add a $31
    ld (de),a
    inc de
    ld a,$3A
    ld (de),a
    inc de
    ld a,b
    ld hl,font_1_filename_object  ; first filename object; each subsequent slot is 14 bytes
    ld bc,$000E
    bit 2,a
    jr z,apply_font_index_high_bit
    add hl,bc

apply_font_index_high_bit:
    bit 3,a
    jr z,copy_current_font_name_to_status
    add hl,bc
    add hl,bc

copy_current_font_name_to_status:
    ld bc,$000A
    ldir                                       ; copy the complete prepared byte span
    ret

divide_cursor_line_into_page:
    ld de,(document_cursor)                    ; load active document-line pointer

  ; Divide zero-based logical line HL by logical_lines_per_page.  Return quotient
  ; in BC and remainder in HL while restoring DE; Z remains set only on an exact
  ; page boundary, which is the Pagemarks classification contract.
divide_line_number_into_page:
    ld hl,(logical_lines_per_page)  ; derived logical page length = Dlines × 2
    ld h,$00  ; page length is intentionally an eight-bit runtime value
    ex de,hl  ; HL=line number, DE=divisor for the shared divider
    push de  ; preserve the original line number now held in DE
    call divide_unsigned_16  ; BC=page quotient, HL=Pageline remainder
    ld a,h
    or l  ; Z iff this line is the first line of a physical page
    pop de  ; restore input line number
    ret
layout_classification_flags:
    defb $02  ; bit 0 transient decoration, 1 page start, 2 block, 3 picture continuation, 4 picture start

  ; Decode the compact line at IX into edit_line_buffer, then classify its
  ; zero-based line number in DE against page starts, active block and the 32
  ; illustration records.  The returned flags describe transient layout only.
decode_line_and_classify_layout:
    push de  ; preserve the zero-based document line number
    call decode_serialized_line  ; expand the compact stream into 64 character/style cells
    pop de
    push de  ; the following tests all classify the same logical line
    call divide_line_number_into_page  ; Z means the line opens a physical page
    ld a,$00  ; ordinary line has no decorations
    jr nz,store_initial_layout_flags
    ld a,$02  ; bit 1: page boundary

store_initial_layout_flags:
    ld (layout_classification_flags),a         ; publish layout classification flags
    pop de  ; restore the line number for record tests
    push de
    call classify_line_against_illustrations  ; may add picture bits and inverse cells
    pop de
    ld a,(layout_classification_flags)         ; inspect layout classification flags
    ld hl,(block_start_pointer)  ; block first line
    ex de,hl  ; compare block start with the decoded line
    call compare_unsigned_hl_de                      ; set flags for the following unsigned boundary decision
    ret c  ; line is before the selected block
    ex de,hl
    ld hl,(block_end_pointer)  ; block last line
    call compare_unsigned_hl_de                      ; set flags for the following unsigned boundary decision
    ret c  ; line is after the selected block

  ; Block highlighting is transient: invert every style byte in the decoded
  ; buffer, then report both the generic-decoration and block flags.
invert_active_line_for_block:
    ld hl,$9180  ; first style byte in the active line
    ld b,$40

invert_next_active_line_cell:
    ld a,(hl)
    xor $80  ; toggle inverse without changing persistent text style
    ld (hl),a
    inc hl
    inc hl  ; advance to the next style byte
    djnz invert_next_active_line_cell
    ld a,(layout_classification_flags)         ; inspect layout classification flags
    or $05  ; bits 0 and 2: transient block decoration
    ld (layout_classification_flags),a         ; publish layout classification flags
    ret

  ; Scan fixed-size illustration records for one whose inclusive line interval
  ; contains DE.  A matching first row publishes the record and requests LOAD/name
  ; annotation; a continuation row requests only the inverse reservation rectangle.
classify_line_against_illustrations:
    ld hl,(illustration_table_pointer)  ; first 16-byte illustration record
    ld b,$20

scan_next_illustration_record:
    push de  ; preserve requested line while fields are unpacked
    push hl  ; preserve record base for publication
    ld a,(hl)  ; region selector; zero marks an unused record
    and a
    jr z,advance_illustration_record_scan
    inc hl  ; start-line low byte
    push de
    ld e,(hl)
    inc hl
    ld d,(hl)  ; DE = record start line
    inc hl
    ld c,(hl)  ; C = inclusive last-line offset
    pop hl  ; HL = requested line
    call compare_unsigned_hl_de                      ; set flags for the following unsigned boundary decision
    jr z,classify_illustration_first_line  ; exact start needs name and possible LOAD
    jr c,advance_illustration_record_scan  ; requested line precedes this picture
    and a
    sbc hl,de  ; offset from record start
    ld a,h
    and a  ; only offsets below 256 can fit the byte field
    jr nz,advance_illustration_record_scan
    ld a,c
    cp l  ; inclusive extent test
    jr nc,classify_illustration_continuation_line

advance_illustration_record_scan:
    pop hl  ; restore current record base
    ld de,$0010
    add hl,de  ; next record
    pop de  ; restore requested line
    djnz scan_next_illustration_record
    ret  ; no picture intersects this line

classify_illustration_continuation_line:
    pop hl  ; HL = matching record
    pop de  ; discard saved requested line
    ld (current_illustration_record_pointer),hl  ; publish record to screen/print callers
    ld a,(layout_classification_flags)         ; inspect layout classification flags
    or $09  ; bits 0 and 3: decorated picture continuation
    ld (layout_classification_flags),a         ; publish layout classification flags

  ; Set the transient inverse bit across the picture's declared horizontal span
  ; in the active line.  Character bytes are retained so the reservation can be
  ; removed without destroying underlying document text.
mark_illustration_rectangle_inverse:
    inc hl  ; skip selector
    inc hl  ; skip start-line low
    inc hl  ; skip start-line high
    inc hl
    ld a,(hl)  ; left text column
    inc hl
    ld b,(hl)  ; width in 8-pixel screen bytes/text cells
    inc hl  ; HL now addresses the ten-byte base name
    ld c,a  ; preserve left column for start-line annotation
    call line_cell_address_from_column  ; locate first character/style cell
    push hl  ; return the matching cell address to caller
    inc hl  ; first style byte

mark_next_illustration_cell_inverse:
    set 7,(hl)  ; reserve the cell visually for the picture
    inc hl
    inc hl  ; next style byte
    djnz mark_next_illustration_cell_inverse
    pop de  ; DE = first picture cell
    ret

classify_illustration_first_line:
    pop hl  ; HL = matching record
    pop de  ; discard saved requested line
    ld (current_illustration_record_pointer),hl  ; publish record for the printer's first-row LOAD path
    ld a,(layout_classification_flags)         ; inspect layout classification flags
    or $11  ; bits 0 and 4: decorated picture start
    ld (layout_classification_flags),a         ; publish layout classification flags

  ; The top row of a picture shows its ten-byte base name and a compact region
  ; tag inside the inverse rectangle.  These cells are editor-only decoration;
  ; clear_active_picture_span removes them before serialising the line.
annotate_illustration_first_line:
    push hl  ; retain record base for selector lookup
    call mark_illustration_rectangle_inverse  ; returns DE at the first reserved cell, HL at name
    pop hl  ; record base
    ld a,(hl)  ; region selector 1..7
    push af
    push bc  ; C still holds left column; B is exhausted by rectangle marking
    ld bc,$0006
    add hl,bc  ; first filename byte
    call write_blank_annotation_cell  ; one-cell inset before the displayed name
    ld b,$0A

write_illustration_name_cell:
    ld a,(hl)
    ld (de),a  ; write character while preserving the inverse style byte
    inc hl
    inc de
    inc de  ; next character cell
    djnz write_illustration_name_cell
    call write_blank_annotation_cell  ; separate name from region tag
    call write_blank_annotation_cell
    pop bc  ; recover left column
    ld a,c
    and $01  ; choose one of two tag alignments for odd/even starts
    add a c
    add a $0C  ; tag begins after the 10-character name and padding
    call line_cell_address_from_column  ; HL = tag destination cell
    pop af  ; A = selector
    ld c,a  ; retain selector across display-mode test
    call test_32_column_video_mode  ; 32-column WYSIWYG mode uses a one-glyph tag
    jr nz,write_illustration_region_pair  ; 64-column mode can show the explicit two-byte marker
    ld a,c
    add a $B9  ; selector-specific compact UI glyph
    ld (hl),a
    inc hl
    inc hl
    ld (hl),a  ; repeat marker across two text columns
    inc hl
    inc hl
    ex de,hl  ; continue with one trailing blank cell

write_blank_annotation_cell:
    ld a,$20
    ld (de),a  ; blank the character, retaining inverse style
    inc de
    inc de
    ret

write_illustration_region_pair:
    ex de,hl  ; DE = tag destination
    ld l,c
    ld h,$00
    add hl,hl  ; two bytes per selector
    ld bc,$94B2  ; region-tag table
    add hl,bc
    ldi  ; first tag character
    inc de  ; skip style byte
    ldi  ; second tag character
    inc de
    jp write_blank_annotation_cell  ; trailing inset

  ; Rebuild every transient decoration after editing changed the active cells.
  ; First clear all inverse bits, then reapply the picture rectangle/name and block
  ; inversion described by the saved classification byte.  None of these display
  ; marks is allowed to leak into the serialized document stream.
rebuild_active_line_decorations:
    ld a,(active_line_layout_flags)  ; active line's saved classification flags
    rrca  ; bit 0 says whether any transient decoration exists
    ret nc
    ld hl,$9180  ; first style byte
    ld b,$40

clear_next_transient_inverse_bit:
    res 7,(hl)  ; remove picture/block display inversion
    inc hl
    inc hl
    djnz clear_next_transient_inverse_bit
    bit 2,a  ; original bit 3 after RRCA: picture continuation
    ld hl,(active_illustration_record_pointer)  ; matching record
    call nz,mark_illustration_rectangle_inverse  ; redraw a picture continuation rectangle
    ld a,(active_line_layout_flags)            ; inspect transient line-decoration flags
    bit 4,a  ; picture start includes filename/region annotation
    ld hl,(active_illustration_record_pointer) ; load active illustration record pointer
    call nz,annotate_illustration_first_line  ; redraw rectangle, name and region on its first row
    ld a,(active_line_layout_flags)            ; inspect transient line-decoration flags
    bit 2,a  ; block inversion is self-inverse
    call nz,invert_active_line_for_block
    ret

  ; Clear the temporary transfer buffer or the active line as 64 blank cells.

  ; Initialize either transfer workspace or active line as 64 blank cells.  D is
  ; the style byte written beside every space, allowing callers to choose plain
  ; zero style or continue a decoded style run.
clear_line_transfer_buffer:
    ld hl,line_transfer_buffer                 ; select line transfer buffer as the working area
    jr clear_64_cell_buffer

clear_active_line_buffer:
    ld hl,edit_line_buffer                     ; select expanded 64-cell edit buffer as the working area

clear_64_cell_buffer:
    ld b,$40
    ld d,$00

append_blank_cells:
    ld (hl),$20
    inc hl
    ld (hl),d
    inc hl
    djnz append_blank_cells
    ret

  ; Decode one compact $0D-terminated document line into 64 editable cells.
  ; Literal characters, style controls, compact spaces and dictionary pairs all
  ; become ordinary character/style cells governed by the current style in D.


  ; COMPACT LINE CODEC AND DOCUMENT SPLICE ENGINE
  ; A selected line is expanded for editing, then re-encoded without trailing
  ; blanks.  Replacement is staged completely before the compact document tail
  ; is moved.

decode_serialized_line:
    call clear_active_line_buffer  ; start from a completely blank editable line
    ld hl,edit_line_buffer                     ; select expanded 64-cell edit buffer as the working area
    ld d,$00

decode_next_serialized_token:
    ld a,(ix+0)
    inc ix  ; consume one serialized token
    cp $0D  ; $0D closes the logical line
    ret z
    call classify_printable_character                ; separate printable cells from style and line-control bytes
    jr nz,decode_serialized_control_or_compact_token
    ld (hl),a
    inc hl
    ld (hl),d
    inc hl
    jr decode_next_serialized_token

decode_serialized_control_or_compact_token:
    cp $20  ; control bytes below $20 alter style; higher tokens encode runs/pairs
    jr nc,decode_space_run_or_dictionary_pair
    call apply_serialized_style_control
    jr decode_next_serialized_token

  ; Merge one compact style-control token into D, the current decoded style.
  ; Tokens below $10 replace the high nibble; $10-$1F replace the low nibble.
  ; Character cells receive the resulting byte until another control appears.
apply_serialized_style_control:
    cp $10
    jr c,apply_high_style_control
    and $0F
    ld e,a
    ld a,d
    and $F0
    or e
    ld d,a
    ret

apply_high_style_control:
    and $03
    rlca
    rlca
    rlca
    rlca
    ld e,a
    ld a,d
    and $0F
    or e
    ld d,a
    ret

decode_space_run_or_dictionary_pair:
    cp $BE  ; $BE-$FF are compact space runs; $A0-$BD are dictionary pairs
    jr c,expand_dictionary_pair
    sub $BE                                      ; decode the compact run length directly
    ld b,a
    call append_blank_cells
    jr decode_next_serialized_token

expand_dictionary_pair:
    sub $A0
    add a a                                      ; each dictionary token selects one two-character pair
    push hl
    ld l,a
    ld h,$00
    ld bc,$94C2
    add hl,bc
    ld b,(hl)
    inc hl
    ld c,(hl)
    pop hl
    ld (hl),b
    inc hl
    ld (hl),d
    inc hl
    ld (hl),c
    inc hl
    ld (hl),d
    inc hl
    jr decode_next_serialized_token

  ; Stage the canonical empty line: a single terminator in the serialization
  ; workspace.  HL returns one byte beyond it, matching the normal encoder contract.
prepare_empty_serialized_line:
    ld hl,serialized_line_work_buffer          ; select serialized line work buffer as the working area
    ld (hl),$0D
    inc hl
    ret

  ; Before encoding a picture-start line, remove the editor-only filename and
  ; region annotation from the reserved cells.  The persistent illustration record
  ; carries that metadata separately in the TMF header.
clear_active_picture_span:
    ld a,(active_line_layout_flags)            ; inspect transient line-decoration flags
    bit 4,a
    ret z
    ld ix,(active_illustration_record_pointer) ; load active illustration record pointer
    ld a,(ix+4)
    call line_cell_address_from_column
    ld b,(ix+5)

clear_picture_cells:
    ld (hl),$20
    inc hl
    inc hl
    djnz clear_picture_cells
    ret

  ; Encode the active 64-cell line into serialized_line_work_buffer.
  ; Trailing blank cells are omitted; style changes are emitted only when needed
  ; and runs of spaces are collapsed before the final $0D terminator.

encode_active_line:
    call clear_active_picture_span                   ; remove picture reservation flags before rebuilding the line
    ld ix,$91FD                                  ; begin at the final character cell for trailing-blank trimming
    ld b,$40

find_last_nonblank_cell:
    ld a,(ix+0)  ; scan backward over blank, non-picture cells
    cp $20
    jr nz,emit_active_cells_with_style_changes
    bit 4,(ix+1)
    jr nz,emit_active_cells_with_style_changes
    dec b
    jr z,prepare_empty_serialized_line
    dec ix
    dec ix
    jr find_last_nonblank_cell

emit_active_cells_with_style_changes:
    ld ix,edit_line_buffer  ; second pass emits only the significant cells
    ld hl,serialized_line_work_buffer          ; select serialized line work buffer as the working area
    ld de,$0000
    ld c,e

encode_next_active_cell:
    ld a,(ix+1)
    and $30  ; high style field
    cp e
    call nz,emit_high_style_change
    ld a,(ix+1)
    and $0F  ; low style field
    cp d
    call nz,emit_low_style_change
    ld a,(ix+0)
    ld (hl),a
    inc ix
    inc ix
    inc hl
    inc c
    djnz encode_next_active_cell
    ld ix,serialized_line_work_buffer  ; compact the temporary literal stream in place
    ld hl,serialized_line_work_buffer          ; select serialized line work buffer as the working area
    ld b,c
    ld d,$00

compress_encoded_space_runs:
    ld a,(ix+0)
    inc ix
    cp $20
    jr nz,flush_space_run_and_literal
    inc d
    jr finish_encoded_line

flush_space_run_and_literal:
    ld e,a
    call emit_pending_space_run
    ld (hl),e
    inc hl
    ld d,$00

finish_encoded_line:
    djnz compress_encoded_space_runs
    call emit_pending_space_run
    ld (hl),$0D
    inc hl
    ret

emit_pending_space_run:
    ld a,d
    and a
    ret z
    add a $BE  ; space count N becomes token $BE+N
    ld (hl),a
    inc hl
    ret

emit_high_style_change:
    ld e,a
    rrca
    rrca
    rrca
    rrca
    add a $04
    ld (hl),a
    inc hl
    inc c
    ret

emit_low_style_change:
    ld d,a
    add a $10
    ld (hl),a
    inc hl
    inc c
    ret

  ; Compare unsigned HL with DE without changing either operand.  Carry/zero are
  ; those of HL-DE and feed line, capacity and interval tests throughout the splice engine.
compare_unsigned_hl_de:
    push hl
    and a
    sbc hl,de
    pop hl
    ret

  ; Replace one old serialized span with a complete prepared replacement.
  ; A shorter line moves the document tail down with LDIR; a longer line checks
  ; capacity and moves the tail upward with LDDR before copying the new bytes.

  ; Replace the staged old serialized span with the complete staged replacement.
  ; Shrinking uses LDIR; growth first checks document_capacity_end and then moves
  ; the tail upward with LDDR.  document_end changes only after space is secured,
  ; so an out-of-memory exit leaves the original compact document intact.
replace_serialized_line:
    ld hl,(document_end)                       ; load end of the compact document stream
    ld de,(document_splice_end)                ; load document splice end
    and a
    sbc hl,de
    ld (document_tail_length),hl               ; store the updated document tail length
    ld hl,(replacement_span_end)               ; load replacement span end
    ld de,(replacement_span_start)             ; load replacement span start
    and a
    sbc hl,de
    ld (replacement_span_length),hl              ; remember the complete prepared replacement size
    push hl
    ld hl,(document_splice_end)                ; load document splice end
    ld de,(document_splice_start)              ; load document splice start
    and a
    sbc hl,de
    ld (original_span_length),hl                 ; remember how many compact bytes will be replaced
    pop de
    call compare_unsigned_hl_de                      ; set flags for the following unsigned boundary decision
    jr c,grow_document_for_replacement  ; old span shorter than replacement: grow the document
    jr z,copy_replacement_span  ; equal lengths need no tail movement
    and a
    sbc hl,de
    push hl
    ex de,hl
    ld hl,(document_splice_end)                ; load document splice end
    push hl
    and a
    sbc hl,de
    ex de,hl
    pop hl
    ld bc,(document_tail_length)               ; load document tail length
    ld a,b
    or c
    jr z,finish_shrinking_document
    ldir  ; shorter replacement: move the tail down

finish_shrinking_document:
    pop de
    ld hl,(document_end)                       ; load end of the compact document stream
    and a
    sbc hl,de
    ld (document_end),hl                       ; store end of the compact document stream
    jr copy_replacement_span

grow_document_for_replacement:
    ex de,hl
    and a
    sbc hl,de
    ex de,hl
    ld hl,(document_end)                       ; load end of the compact document stream
    add hl,de
    jr c,handle_document_capacity_failure
    ld (expanded_document_end),hl              ; store expanded document end
    ld de,(document_capacity_end)              ; load document capacity end
    call compare_unsigned_hl_de  ; new end must remain strictly below the capacity boundary
    jr nc,handle_document_capacity_failure
    ld bc,(document_tail_length)               ; load document tail length
    ld de,(expanded_document_end)              ; load expanded document end
    ld hl,(document_end)                       ; load end of the compact document stream
    ld (document_end),de                       ; store end of the compact document stream
    dec hl
    dec de
    ld a,b
    or c
    jr z,copy_replacement_span
    lddr  ; longer replacement: move the tail upward from its end

copy_replacement_span:
    ld bc,(replacement_span_length)            ; load replacement span length
    ld hl,(replacement_span_start)             ; load replacement span start
    ld de,(document_splice_start)              ; load document splice start
    ld a,b
    or c
    ret z
    ldir  ; copy the fully prepared replacement into its final span
    ret

handle_document_capacity_failure:
    ld hl,(command_error_pointer)              ; load command error pointer
    jp (hl)
    defb $CF,$03

compare_line_number_to_document_end:
    ld hl,(last_document_line_index)           ; load last logical document-line index
    call compare_unsigned_hl_de
    ret

advance_line_number_if_possible:
    call compare_line_number_to_document_end
    ret z
    inc de
    ret

retreat_line_number_if_possible:
    ld a,d
    or e
    ret z
    dec de
    ret

  ; Advance or retreat IX by complete $0D-terminated logical lines.

  ; Advance IX by complete terminator-delimited logical lines, stopping safely at
  ; the final document line.  The paired line-number helper prevents the pointer
  ; and its zero-based index from diverging.
advance_serialized_line_cursor:
    call advance_line_number_if_possible
    ret z

scan_to_next_line_terminator:
    ld a,(ix+0)  ; skip bytes until the next line terminator
    inc ix
    cp $0D
    jr nz,scan_to_next_line_terminator
    ret

  ; Move IX to the preceding logical line by scanning backward to the previous
  ; terminator.  The document-start boundary is protected by the line-number guard.
retreat_serialized_line_cursor:
    call retreat_line_number_if_possible
    ret z
    dec ix

scan_backward_to_previous_line:
    dec ix  ; search backward for the preceding terminator
    ld a,(ix+0)
    cp $0D
    jr nz,scan_backward_to_previous_line
    inc ix
    ret
visible_line_layout_output_pointer:
    defw line_layout_flags+1

  ; Recompute page-start bit 1 for all fourteen visible logical lines.  Other
  ; classification bits may already describe blocks or illustrations, so this pass
  ; changes only bit 1.  The first line is viewport_document_start and each later
  ; entry advances both the logical line number and its cache byte in lockstep.
classify_visible_page_boundaries:
    ld de,(viewport_document_start)  ; first zero-based logical line in the viewport
    ld hl,line_layout_flags  ; parallel fourteen-byte layout cache
    ld b,$0E  ; fourteen visible editor lines

classify_next_visible_page_line:
    push bc  ; preserve loop count across unsigned division
    push de  ; preserve current line number
    push hl  ; preserve current cache entry
    call divide_line_number_into_page  ; Z means remainder zero: physical page start
    pop hl
    pop de
    pop bc
    set 1,(hl)  ; optimistic page-start mark
    jr z,advance_visible_page_classification  ; retain it only for an exact boundary
    res 1,(hl)  ; ordinary line within the current page

advance_visible_page_classification:
    inc hl  ; next cache byte
    inc de  ; next logical document line
    djnz classify_next_visible_page_line
    ret

  ; Rebuild the fourteen-line viewport cache from the compact document stream.
  ; Each line is decoded into a 128-byte cache slot and receives one layout flag byte.


  ; VIEWPORT, NAVIGATION AND STRUCTURAL EDITS
  ; The final layer keeps the fourteen-line cache, selected line, persistent
  ; line-relative positions and screen viewport synchronized across insert,
  ; delete, split and navigation operations.

  ; Rebuild all fourteen cache slots from viewport_document_start.  Each compact
  ; line is decoded and classified independently; unused slots after document end
  ; remain blank with zero layout flags.
decode_visible_document_window:
    ld hl,line_layout_flags                    ; point HL at line layout flags
    ld b,$0E                                     ; the viewport owns fourteen logical line slots

clear_visible_layout_flags:
    ld (hl),$00
    inc hl
    djnz clear_visible_layout_flags
    ld bc,$0380
    ld hl,visible_line_cache                   ; select fourteen-line display cache as the working area

clear_visible_line_cache:
    ld (hl),$20
    inc hl
    ld (hl),$00
    inc hl
    dec bc
    ld a,b
    or c
    jr nz,clear_visible_line_cache
    ld hl,line_layout_flags                    ; point HL at line layout flags
    ld (visible_line_layout_output_pointer),hl ; store the updated visible line layout output pointer
    ld ix,(viewport_line_pointer)              ; load viewport line pointer
    ld hl,(viewport_document_start)            ; load first document line visible in the viewport
    ld de,visible_line_cache                   ; select fourteen-line display cache as the working area
    ld b,$0E

decode_next_visible_line:
    push hl
    push bc
    push de
    ex de,hl
    call decode_line_and_classify_layout             ; recover both line cells and block/picture/page flags
    ld hl,(visible_line_layout_output_pointer) ; load visible line layout output pointer
    ld (hl),a
    inc hl
    ld (visible_line_layout_output_pointer),hl ; store the updated visible line layout output pointer
    pop de
    ld bc,$0080
    ld hl,edit_line_buffer                     ; select expanded 64-cell edit buffer as the working area
    ldir                                       ; cache this decoded line in the fourteen-line viewport buffer
    pop bc
    pop hl
    push de
    ld de,(last_document_line_index)           ; load last logical document-line index
    call compare_unsigned_hl_de
    jr z,finish_visible_window_at_document_end
    pop de
    inc hl
    djnz decode_next_visible_line
    ret

finish_visible_window_at_document_end:
    pop de
    ret

  ; Locate the selected line relative to the viewport, decode it into the active
  ; workspace and retain its exact serialized start/end pointers for the next commit.

  ; Locate document_cursor relative to the viewport, decode that cache line into
  ; the editable buffer and retain exact serialized start/end pointers.  Those
  ; boundaries remain stable until the next commit transaction.
decode_active_document_line:
    call load_cursor_and_viewport                    ; reload the cursor and viewport anchors before changing the active line
    ld b,l
    ld ix,(viewport_line_pointer)              ; load viewport line pointer
    ld de,(viewport_document_start)            ; load first document line visible in the viewport
    ld a,b
    and a
    jr z,capture_active_line_boundaries

seek_active_line_from_viewport:
    call advance_serialized_line_cursor              ; step to the following compact document line
    djnz seek_active_line_from_viewport

capture_active_line_boundaries:
    ld (active_line_stream_start),ix  ; remember the old span start before decoding
    call decode_line_and_classify_layout             ; recover both line cells and block/picture/page flags
    ld (active_line_layout_flags),a            ; publish transient line-decoration flags
    ld hl,(current_illustration_record_pointer) ; load current illustration record pointer
    ld (active_illustration_record_pointer),hl ; store the updated active illustration record pointer
    ld (active_line_stream_end),ix  ; IX now points immediately after the line terminator
    ret

  ; Publish the active line's old serialized boundaries to the splice engine.

  ; Copy the captured old-line start/end into the generic splice fields.  This
  ; small adapter lets structural and ordinary commits share replace_serialized_line.
stage_active_line_boundaries:
    ld hl,(active_line_stream_start)           ; load active line stream start
    ld (document_splice_start),hl              ; store document splice start
    ld hl,(active_line_stream_end)             ; load active line stream end
    ld (document_splice_end),hl                ; store document splice end
    ret

  ; Ordinary line commit: encode the active cells, stage the replacement span,
  ; stage the old line span and execute the document splice transaction.

  ; Ordinary commit transaction: remove transient decoration, encode the 64 cells,
  ; stage old and new spans, and splice only after the replacement is complete.
encode_and_commit_active_line:
    call encode_active_line                          ; compress the edited cells back into the document-line format

commit_encoded_line_from_work_buffer:
    ld (replacement_span_end),hl               ; store replacement span end
    ld hl,serialized_line_work_buffer          ; select serialized line work buffer as the working area
    ld (replacement_span_start),hl             ; store replacement span start

replace_staged_active_line:
    call stage_active_line_boundaries
    jp replace_serialized_line

  ; Preserve the active 128-byte line in its viewport cache slot before navigation
  ; changes which logical line is selected.

  ; Copy the edited 128-byte cell image back to its cache slot before navigation
  ; changes the selected logical line.  This preserves a coherent screen even when
  ; the compact commit and viewport scroll are separate steps.
copy_active_line_to_viewport_cache:
    call redraw_active_line_and_page_overlay
    call load_cursor_and_viewport
    ld h,l
    ld l,$00
    srl h
    rr l
    ld de,visible_line_cache                   ; select fourteen-line display cache as the working area
    add hl,de
    ex de,hl
    ld hl,edit_line_buffer                     ; select expanded 64-cell edit buffer as the working area
    ld bc,$0080
    ldir                                       ; copy the complete prepared byte span
    ret

  ; Commit the line, move down when possible, refresh status and decode the new line.

  ; Commit the current line, advance when possible, refresh status, keep the cursor
  ; visible and decode the newly selected line.
move_cursor_down_one_line:
    call copy_active_line_to_viewport_cache          ; publish the edited cells to the visible-line cache
    call encode_and_commit_active_line               ; serialize the line and splice its replacement into the document
    call advance_cursor_line_number
    call refresh_status_and_page_fields              ; recompute cursor, page, length and free-memory values
    jp decode_active_document_line

advance_cursor_line_number:
    ld de,(document_cursor)                    ; load active document-line pointer
    call advance_line_number_if_possible
    ld (document_cursor),de                    ; store active document-line pointer
    ret

  ; Commit the line, move up when possible, refresh status and decode the new line.

  ; Symmetric upward navigation transaction: commit, retreat, refresh viewport and
  ; decode the new active line.
move_cursor_up_one_line:
    call copy_active_line_to_viewport_cache          ; publish the edited cells to the visible-line cache
    call encode_and_commit_active_line               ; serialize the line and splice its replacement into the document
    ld de,(document_cursor)                    ; load active document-line pointer
    call retreat_line_number_if_possible
    ld (document_cursor),de                    ; store active document-line pointer
    call refresh_status_and_page_fields              ; recompute cursor, page, length and free-memory values
    jp decode_active_document_line

  ; Delete the current serialized line by replacing its span with an empty span.
  ; The final remaining line is protected; persistent line-relative positions are repaired.

  ; Delete the selected logical line by replacing its serialized span with zero
  ; bytes.  The last remaining line is protected, and every persistent line-relative
  ; marker is repaired before the viewport is rebuilt.
delete_current_line:
    ld de,(document_cursor)                    ; load active document-line pointer
    call compare_line_number_to_document_end
    ret z
    ld hl,serialized_line_work_buffer  ; an empty replacement deletes the complete old line
    ld (replacement_span_start),hl             ; store replacement span start
    ld (replacement_span_end),hl               ; store replacement span end
    call replace_staged_active_line
    call adjust_document_positions_backward          ; retreat saved line references after deletion
    call decode_visible_document_window              ; expand the lines needed by the current viewport
    call redraw_document_viewport                    ; rasterize the current document window into the editor screen
    call refresh_status_fields                       ; format all dynamic values in the information row
    jp decode_active_document_line

  ; Split after the cursor. The right-hand cells travel through line_transfer_buffer,
  ; a following line is inserted and the saved tail becomes that line's contents.

  ; Move the suffix after the cursor into line_transfer_buffer, commit the shortened
  ; left line, insert a following empty line and restore the suffix there.
split_line_at_cursor:
    call clear_active_picture_span                   ; remove picture reservation flags before rebuilding the line
    call clear_line_transfer_buffer                  ; reset the staging area before moving line cells
    ld a,(current_line_column)                 ; fetch current line column
    inc a
    call line_cell_address_from_column
    ld de,line_transfer_buffer                 ; select line transfer buffer as the working area
    ld b,a
    ld a,$40
    sub b
    ld b,a
    call nz,move_cells_to_line_transfer_buffer  ; move and blank every cell right of the split
    call insert_blank_line_after_current             ; open one serialized line slot below the current line
    jp restore_line_transfer_buffer

  ; Insert a one-byte $0D line immediately before the current serialized line.

  ; Insert the canonical one-byte empty line immediately before the selected
  ; serialized span, then repair line-relative markers and select the inserted line.
insert_blank_line_before_current:
    call copy_active_line_to_viewport_cache          ; publish the edited cells to the visible-line cache
    call encode_active_line                          ; compress the edited cells back into the document-line format
    ld (replacement_span_end),hl               ; store replacement span end
    ld hl,line_buffer_sentinel                 ; select line buffer sentinel as the working area
    ld (hl),$0D
    ld (replacement_span_start),hl             ; store replacement span start
    call replace_staged_active_line
    call adjust_document_positions_forward           ; advance saved line references after insertion
    jr finish_structural_line_edit

  ; Append a second $0D to the encoded current line, creating a blank line after it.

  ; Append a second terminator to the encoded current line so the splice creates
  ; one empty logical line after it.  The new line becomes the active selection.
insert_blank_line_after_current:
    call copy_active_line_to_viewport_cache          ; publish the edited cells to the visible-line cache
    call encode_active_line                          ; compress the edited cells back into the document-line format
    ld (hl),$0D  ; the additional terminator represents the inserted blank line
    inc hl
    call commit_encoded_line_from_work_buffer
    call adjust_document_positions_forward           ; advance saved line references after insertion
    call advance_cursor_line_number

finish_structural_line_edit:
    ld a,(left_margin_column)                  ; read left margin column
    ld (current_line_column),a                 ; store the updated current line column
    call decode_active_document_line                 ; expand the compact line into editable character/style cells
    call refresh_status_fields                       ; format all dynamic values in the information row
    call load_cursor_and_viewport
    ld a,l
    cp $0E
    jp z,scroll_viewport_down_one_screen_row
    call apply_page_boundary_overlay
    call decode_visible_document_window              ; expand the lines needed by the current viewport
    call decode_active_document_line                 ; expand the compact line into editable character/style cells
    call visible_window_contains_picture_rows
    jp nz,redraw_document_viewport
    call load_cursor_and_viewport
    ld a,$0D
    sub l
    jr z,finish_structural_edit_redraw
    call move_bitmap_rows_down

finish_structural_edit_redraw:
    jp apply_page_boundary_overlay

visible_window_contains_picture_rows:
    ld de,line_layout_flags                    ; point DE at line layout flags
    ld b,$0E

scan_visible_line_flags:
    ld a,(de)
    inc de
    and $01
    ret nz
    djnz scan_visible_line_flags
    ret

adjust_document_positions_forward:
    ld hl,$0001
    jp adjust_document_positions

adjust_document_positions_backward:
    ld hl,$FFFF
    jp adjust_document_positions
document_position_delta:
    defw $FFBE

  ; Repair every persistent logical-line position after a structural edit.  Block
  ; endpoints, vertical markers, Reform bounds and illustration start/end lines are
  ; shifted only when they lie strictly after the edited position.
adjust_document_positions:
    ld (document_position_delta),hl            ; store the updated document position delta
    ld de,(last_document_line_index)           ; load last logical document-line index
    add hl,de
    ld (last_document_line_index),hl           ; store the updated last logical document-line index
    ld hl,block_start_pointer                  ; load the address held by selected block start
    ld b,$08

adjust_next_named_document_position:
    call adjust_position_if_after_edit
    djnz adjust_next_named_document_position
    ld hl,(illustration_table_pointer)         ; load illustration table pointer
    inc hl
    ld b,$20

adjust_next_picture_line_position:
    call adjust_position_if_after_edit
    ld de,$000E
    add hl,de
    djnz adjust_next_picture_line_position
    ret

adjust_position_if_after_edit:
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    push hl
    ld hl,(document_cursor)                    ; load active document-line pointer
    call compare_unsigned_hl_de
    jr nc,finish_document_position_adjustment
    ex de,hl
    ld de,(document_position_delta)            ; load document position delta
    add hl,de
    ex de,hl
    pop hl
    push hl
    dec hl
    ld (hl),d
    dec hl
    ld (hl),e

finish_document_position_adjustment:
    pop hl
    ret

scroll_viewport_up_one_document_line:
    call load_viewport_anchor
    call retreat_serialized_line_cursor              ; locate the start of the preceding compact line
    jr store_viewport_anchor

scroll_viewport_down_one_document_line:
    call load_viewport_anchor
    call advance_serialized_line_cursor              ; step to the following compact document line
    jr store_viewport_anchor

load_viewport_anchor:
    ld de,(viewport_document_start)            ; load first document line visible in the viewport
    ld ix,(viewport_line_pointer)              ; load viewport line pointer
    ret

store_viewport_anchor:
    ld (viewport_document_start),de            ; store first document line visible in the viewport
    ld (viewport_line_pointer),ix              ; store the updated viewport line pointer
    ret

  ; Recompute Cursor, Page, Pageline, Length and Free from live document state,
  ; ensure the selected line is visible, then repaint the numeric status row.
refresh_status_and_page_fields:
    call ensure_cursor_is_visible                    ; move the horizontal window only when the cursor leaves it

refresh_status_fields:
    ld ix,status_cursor_field                  ; select status cursor field
    ld hl,(document_cursor)                    ; load active document-line pointer
    ld a,$03
    call format_unsigned_decimal                     ; write the value into its fixed-width decimal field
    ld ix,status_length_field                  ; select status length field
    ld hl,(document_end)                       ; load end of the compact document stream
    ld de,(document_start)                     ; load document start
    and a
    sbc hl,de
    ld a,$05
    call format_unsigned_decimal                     ; write the value into its fixed-width decimal field
    ld ix,status_free_field                    ; select status free field
    ld hl,(document_capacity_end)              ; load document capacity end
    ld de,(document_end)                       ; load end of the compact document stream
    and a
    sbc hl,de
    ld a,$05
    call format_unsigned_decimal                     ; write the value into its fixed-width decimal field
    call divide_cursor_line_into_page  ; derive zero-based page and page-line from the cursor line
    push bc
    ld ix,status_page_line_field               ; point IX at status page line field
    ld a,$02
    call format_unsigned_decimal
    pop hl
    ld ix,status_page_field                    ; select status page field
    ld a,$02
    call format_unsigned_decimal
    jp redraw_position_and_memory_status_row

  ; Compare document_cursor with the viewport anchor.  A one-line escape scrolls
  ; the decoded cache and bitmap incrementally; positions already inside the
  ; fourteen-line window return without repainting the entire view.
ensure_cursor_is_visible:
    call load_cursor_and_viewport
    ld a,h
    and a
    jr nz,handle_cursor_above_viewport
    ld a,l
    cp $0E
    ret c
    jr z,scroll_viewport_down_one_screen_row

handle_cursor_above_viewport:
    ld a,h
    cp $FF
    jr nz,cursor_already_visible
    ld a,l
    cp $FF
    jr nz,cursor_already_visible
    ld hl,$7C7F
    ld de,relocated_stack_top                  ; select relocated stack top
    ld bc,$0680
    lddr                                       ; move the prepared span backward without overlap damage
    call scroll_viewport_up_one_document_line
    call classify_visible_page_boundaries            ; refresh page-start flags for the cached viewport lines
    ld a,$0D
    jp move_bitmap_rows_down

scroll_viewport_down_one_screen_row:
    ld hl,$7680
    ld de,visible_line_cache                   ; select fourteen-line display cache as the working area
    ld bc,$0680
    ldir                                       ; discard the top cache row by shifting the remaining thirteen upward
    call scroll_viewport_down_one_document_line
    call classify_visible_page_boundaries            ; refresh page-start flags for the cached viewport lines
    ld a,$0D
    jp move_bitmap_rows_up

cursor_already_visible:
    ret

  ; Cold framework entry used by the installed loader.  It establishes the temporary
  ; startup stack, displays the banner/key delay and tail-enters the first internal
  ; editor service; normal editor calls never re-enter through this path.
framework_cold_entry:
    ld sp,$0000                                  ; startup code installs its stack through the following loader path
    call startup_banner_and_key_delay
    jp editor_enter_command_loop
    defb $00

copy_line_cells:
    inc b
    jp move_cells_to_line_transfer_buffer
