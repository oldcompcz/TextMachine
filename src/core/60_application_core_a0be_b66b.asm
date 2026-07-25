  ; TextMachine 3.0D — application executive, editor and formatter core
  ; Address range: $A0BE-$B66B (5,550 bytes)
  ; Proven instructions use ordinary Z80 mnemonics. Strings, command records,
  ; mutable operands and unresolved bytes remain explicitly typed data.

org $A0BE



block_line_operation_operand equ $A361
block_line_postprocess_operand equ $A36F
block_position_delta_operand equ $A5EE
twelve_line_step_vector_operand equ $A82B
rom_key_repeat_timing equ $5C09

synthetic_loaded_document_capacity_continuation equ $B41E

saved_basic_stack:
    defw $5DE8


error_message_prefix:
    defb $CB
reform_first_line_spaces:
    defb $05  ; first-line indentation used by Reform
reform_trailing_blank_lines:
    defb $00  ; blank lines appended after the rebuilt paragraph


error_panel_descriptor:
    defb $08,$15,$03,$15
    defb "ERROR",0


error_handler_vectors:
    jp read_uppercase_command_letter
prepare_selected_line_span_entry:
    jp prepare_selected_line_span
fill_editor_attributes_entry:
    jp fill_editor_attributes


textmachine_normal_start:
    ld (saved_basic_stack),sp                  ; store saved BASIC stack
    jp framework_cold_entry

out_of_memory_message:
    defb $C1,$01,$02,$C9
    defb " Out of memory ! "
    defb $CF,0


show_out_of_memory_error:
    ld hl,out_of_memory_message                ; select out of memory message
    call show_message_and_return_to_editor     ; show the modal message and resume editing
    ld sp,(saved_basic_stack)                  ; load saved BASIC stack
    jp framework_cold_entry

show_message_and_return_to_editor:
    ld ix,error_panel_descriptor               ; select error panel descriptor
    push hl
    call initialise_editor_display             ; rebuild the editor frame before showing the message
    pop hl
    call ui_render_text_stream                 ; render the compact message stream
    call read_key                              ; wait for the next normalized key
    jp redraw_editor_after_command

clear_editor_display:
    call ui_draw_panel_and_scan_stream         ; draw the panel and process its compact stream
    jr fill_editor_attributes

initialise_editor_display:
    call ui_draw_panel                         ; draw the panel frame and contents

fill_editor_attributes:
    ld hl,$5860
    ld de,$5861
    ld bc,$029F
    ld a,(editor_attribute)                    ; read editor colour attribute
    ld (hl),a
    ldir                                       ; flood all editor attribute cells from the first prepared byte
    ret

read_uppercase_command_letter:
    call read_key                              ; wait for the next normalized key
    cp $61
    ret c
    cp $7B
    ret nc
    sub $20
    ret

format_command_table:
format_command_video:
    defb $56
    defw toggle_video_mode_from_format_menu
format_command_previous_font:
    defb $5A
    defw select_previous_font
format_command_next_font:
    defb $58
    defw select_next_font
format_command_underline:
    defb $55
    defw toggle_underline_style
format_command_bold:
    defb $42
    defw toggle_bold_style
format_command_italic:
    defb $49
    defw toggle_italic_style
format_command_centre:
    defb $43
    defw centre_selected_line
format_command_unjustify:
    defb $59
    defw remove_line_justification
format_command_justify:
    defb $4A
    defw justify_selected_line
format_command_set_style:
    defb $53
    defw stamp_current_style_across_selected_span
format_command_superscript:
    defb $5E
    defw toggle_superscript_style
format_command_return:
    defb $00
    defw return_from_format_command


format_command_prompt:
    defb $56,$2D,$56,$69,$64,$65,$6F,$20,$43,$2D,$43,$65,$6E,$74,$65,$72  ; 64-byte prompt  V-Video C-Center
    defb $20,$4A,$2D,$4A,$75,$73,$74,$69,$66,$79,$20,$59,$2D,$55,$6E,$6A  ; 64-byte prompt   J-Justify Y-Unj
    defb $75,$73,$74,$69,$66,$79,$20,$53,$2D,$53,$65,$74,$73,$74,$79,$6C  ; 64-byte prompt  ustify S-Setstyl
    defb $65,$20,$26,$20,$53,$74,$79,$6C,$65,$2D,$6B,$65,$79,$73,$20,$20  ; 64-byte prompt  e & Style-keys


compare_hl_de_preserving_hl:
    push hl
    and a
    sbc hl,de
    pop hl
    ret

toggle_video_mode_from_format_menu:
    ld a,(video_32_column_mode_flag)           ; inspect 32-column WYSIWYG mode
    cpl
    ld (video_32_column_mode_flag),a           ; publish 32-column WYSIWYG mode
    jp editor_redraw_document_viewport

temporary_editor_source_pointer:
    defw page_footer_line  ; self-modified with the selected 64-cell field


  ; Header and footer are not serialized document lines: each is a fixed array of
  ; 64 character/style pairs inside the TMF header.  This wrapper lends that array
  ; to the ordinary line editor, but isolates the modal session from document state.
  ; It snapshots the command table, cursor line and Wordwrap flag; suppresses all
  ; block/picture decoration; edits a private copy; writes all 128 bytes back; and
  ; finally reconstructs the normal editor exactly as it was before entry.
open_cursor_line_editor:
    ld (temporary_editor_source_pointer),de  ; remember the selected header/footer field
    ld de,status_line_template  ; replace the ordinary status prefix with the caller's title
    ld a,$01  ; copy the supplied zero-terminated title literally
    call editor_copy_conditional_field  ; update the status-line stream
    call editor_redraw_position_and_memory_row  ; redraw the temporary status presentation
    ld hl,visible_line_cache  ; clear all fourteen cached display lines
    ld bc,$0380  ; 14 lines × 64 character/style cells

clear_temporary_editor_screen_cells:
    ld (hl),$20  ; every temporary cell starts as an unstyled space
    inc hl
    ld (hl),$00
    inc hl
    dec bc
    ld a,b
    or c
    jr nz,clear_temporary_editor_screen_cells
    call editor_redraw_document_viewport  ; paint the cleared modal editing surface
    ld hl,(command_table_pointer)  ; preserve the normal editor command dispatcher
    push hl
    ld hl,(document_cursor)  ; preserve the real document line
    push hl
    ld a,(word_wrap_flag)  ; fixed fields must never trigger document Wordwrap
    push af
    xor a
    ld (active_line_layout_flags),a  ; no block, page or picture decoration in this modal line
    ld hl,(viewport_document_start)  ; anchor the borrowed editor to the current viewport line
    ld (document_cursor),hl                    ; store active document-line pointer
    ld hl,cursor_editor_command_table  ; ENTER exits; SS+W restores/clears through the modal table
    ld (command_table_pointer),hl              ; store the updated active command-dispatch table
    ld a,$00
    ld (word_wrap_flag),a  ; disable document-only reflow for the duration
    call restore_temporary_editor_field  ; copy the selected 128-byte field into edit_line_buffer
    call editor_run_command_loop  ; run the ordinary line-edit command loop
    ld de,(temporary_editor_source_pointer)  ; commit the complete edited character/style array
    ld hl,edit_line_buffer                     ; select expanded 64-cell edit buffer as the working area
    ld bc,$0080  ; exactly 64 cells; no compact-line encoding is involved
    ldir                                       ; commit the edited fixed field back to its original storage
    pop af
    ld (word_wrap_flag),a  ; restore document typing policy
    pop hl
    ld (document_cursor),hl  ; restore the real cursor line
    pop hl
    ld (command_table_pointer),hl  ; restore the normal command namespace
    ld hl,cursor_status_prefix                 ; select cursor status prefix
    ld de,status_line_template  ; reinstate the ordinary Cursor: prefix
    ld a,$01
    call editor_copy_conditional_field             ; replace the selected compact UI text
    jp redraw_editor_after_command  ; rebuild document cache, status and transient decorations

cursor_status_prefix:
    defb "Cursor:",0,$C9


  ; SS+W in the modal editor reloads the original field.  Because the source stays
  ; in the TMF header until final commit, this also provides cancellation/restore
  ; without maintaining a second 128-byte backup.
restore_temporary_editor_field:
    ld hl,(temporary_editor_source_pointer)    ; load temporary editor source pointer
    ld de,edit_line_buffer                     ; select expanded 64-cell edit buffer as the working area
    ld bc,$0080
    ldir                                       ; copy the complete prepared byte span
    ret

cursor_editor_command_table:
cursor_command_00:
    defb $08
    defw editor_move_cursor_left
cursor_command_01:
    defb $09
    defw editor_move_cursor_right
cursor_command_02:
    defb $0C
    defw editor_backspace
cursor_command_03:
    defb $07
    defw editor_toggle_cursor_between_margins
cursor_command_04:
    defb $04
    defw editor_insert_blank_at_cursor
cursor_command_05:
    defb $AC
    defw editor_toggle_insert_mode
cursor_command_06:
    defb $05
    defw editor_delete_at_cursor
cursor_command_07:
    defb $C9
    defw editor_clear_active_line_buffer
cursor_command_08:
    defb $1A
    defw restore_temporary_editor_field  ; key SS+W -> restore original fixed field
cursor_command_09:
    defb $CB
    defw editor_cycle_style_forward
cursor_command_10:
    defb $CC
    defw editor_cycle_style_backward
cursor_command_11:
    defb $E2
    defw editor_take_style_from_cursor
cursor_command_12:
    defb $CD
    defw editor_set_cursor_cell_style
cursor_command_13:
    defb $01
    defw editor_move_to_next_tab
cursor_command_14:
    defb $02
    defw editor_move_to_previous_tab
cursor_command_15:
    defb $C7
    defw editor_store_line_in_clipboard
cursor_command_16:
    defb $C8
    defw editor_recall_line_from_clipboard
cursor_command_17:
    defb $0D
    defw leave_cursor_line_editor
cursor_command_18:
    defb $0E
    defw run_format_command_menu
cursor_command_19:
    defb $00
    defw return_from_format_command


run_format_command_menu:
    call editor_copy_active_line_to_viewport         ; publish the active cells before repainting the editor layer
    ld ix,format_command_prompt                ; select format command prompt
    ld b,$01
    call render_64_column_status_row_service         ; draw the status text with paired four-pixel glyphs
    call editor_render_current_style_sample
    call read_uppercase_command_letter
    cp $0E
    jp z,editor_redraw_position_and_memory_row
    ld hl,format_command_table                 ; point HL at format command table
    call dispatch_tagged_table                       ; select the command handler by key, using the zero-key default if needed
    jr run_format_command_menu

leave_cursor_line_editor:
    pop hl
    ret

commit_line_and_redraw:
    call editor_encode_and_commit_active_line
    jp editor_decode_active_line

toggle_word_wrap:
    ld hl,word_wrap_flag                       ; select Wordwrap state
    ld a,(hl)
    cpl
    ld (hl),a
    ld de,wordwrap_status_field                ; select wordwrap status field
    ld hl,word_wrap_status_label               ; select word wrap status label
    call editor_copy_conditional_field             ; replace the selected compact UI text
    jp editor_redraw_status_panel

word_wrap_status_label:
    defb "Wordwrap",0


toggle_video_mode:
    ld hl,video_32_column_mode_flag            ; select 32-column WYSIWYG mode
    ld a,(hl)
    cpl
    ld (hl),a
    jp redraw_editor_after_command

set_left_margin_from_cursor:
    ld a,(current_line_column)                 ; fetch current line column
    ld hl,right_margin_column                  ; select right margin column
    cp (hl)
    ret nc
    ld (left_margin_column),a                  ; store left margin column
    jp redraw_editor_after_command

set_right_margin_from_cursor:
    ld a,(current_line_column)                 ; fetch current line column
    ld hl,left_margin_column                   ; select left margin column
    cp (hl)
    ret c
    ld (right_margin_column),a                 ; store right margin column
    jp redraw_editor_after_command

apply_style_to_selected_span_and_redraw:
    call stamp_current_style_across_selected_span
    jp commit_line_and_redraw

stamp_current_style_across_selected_span:
    ld hl,(selected_span_start_cell)           ; load selected span start cell
    ld a,(selected_span_cell_count)            ; fetch selected span cell count
    ld b,a
    ld a,(current_style_byte)                  ; read current style byte
    inc hl

stamp_style_cell_loop:
    ld (hl),a
    inc hl
    inc hl
    djnz stamp_style_cell_loop
    ret

configure_block_set_style:
    ld hl,stamp_current_style_across_selected_span ; select stamp current style across selected span
    jr configure_block_transform_without_postpass

configure_block_shift_left:
    ld hl,shift_selected_line_left_if_margin_blank ; point HL at shift selected line left if margin blank
    jr configure_block_transform_without_postpass

configure_block_shift_right:
    ld hl,shift_selected_line_right            ; point HL at shift selected line right
    jr configure_block_transform_without_postpass

configure_block_centre:
    ld hl,centre_selected_line                 ; point HL at centre selected line

configure_block_transform_without_postpass:
    ld de,return_from_format_command           ; select return from format command
    jr run_operation_across_block_lines

configure_block_unjustify:
    ld de,return_from_format_command           ; select return from format command
    jr configure_block_remove_justification_first

validate_defined_block:
    ld de,(block_end_pointer)                  ; load selected block end
    call clamp_position_to_document_length           ; limit the requested line number to the current document
    jr c,report_block_not_defined
    ld de,(block_start_pointer)                ; load selected block start
    call clamp_position_to_document_length           ; limit the requested line number to the current document
    jr c,report_block_not_defined
    ld hl,(block_end_pointer)                  ; load selected block end
    call compare_hl_de_preserving_hl                 ; compare two document positions while retaining the caller's HL value
    ret nc

report_block_not_defined:
    ld hl,block_not_defined_message            ; select block not defined message
    call show_message_and_return_to_editor     ; show the modal message and resume editing
    scf
    ret
block_not_defined_message:
    defb $C1,$01,$01,$42,$6C,$6F,$63,$6B,$20,$6E,$6F,$74,$20,$64,$65,$66
    defb $69,$6E,$65,$64,$20,$21,$00

configure_block_justify:
    ld de,justify_selected_line                ; point DE at justify selected line

configure_block_remove_justification_first:
    ld hl,remove_line_justification            ; point HL at remove line justification

run_operation_across_block_lines:
    ld (block_line_operation_operand),hl       ; store the updated block line operation operand
    ld (block_line_postprocess_operand),de     ; store the updated block line postprocess operand
    call validate_defined_block                      ; reject the command unless both block endpoints form a valid range
    ret c
    call resolve_block_start_pointer

process_next_block_line:
    push de
    ld (active_line_stream_start),ix           ; store the updated active line stream start
    call editor_decode_line_and_classify_layout      ; expand the line and recover its picture/block classification
    ld (active_line_stream_end),ix             ; store the updated active line stream end
    call centre_selected_line
    pop de
    ld hl,(block_end_pointer)                  ; load selected block end
    call compare_hl_de_preserving_hl                 ; compare two document positions while retaining the caller's HL value
    jp z,finish_block_line_operation
    push de
    call return_from_format_command
    call commit_line_and_redraw                      ; serialize the edited line before refreshing the viewport
    ld ix,(document_splice_start)              ; load document splice start
    ld de,(replacement_span_length)            ; load replacement span length
    add ix,de
    pop de
    inc de
    jr process_next_block_line

finish_block_line_operation:
    call commit_line_and_redraw                      ; serialize the edited line before refreshing the viewport
    jp go_to_block_start

resolve_block_start_pointer:
    ld de,(block_start_pointer)                ; load selected block start
    push de
    call find_line_pointer_by_index                  ; walk the compact stream to the requested logical line
    pop de
    push hl
    pop ix
    ret

apply_reform_style_control:
    push de
    ld hl,current_style_byte                   ; select current style byte
    ld d,(hl)
    call decode_style_control_into_d
    res 4,d
    ld (hl),d
    pop de
    jr process_next_reform_token

  ; Reformat the selected block transactionally. Replacement text is generated
  ; after the original, and the original is removed only after generation succeeds.
reform_selected_block:
    call validate_defined_block                      ; reject the command unless both block endpoints form a valid range
    ret c
    ld hl,(command_error_pointer)              ; load command error pointer
    ld (saved_out_of_memory_handler),hl        ; store saved out of memory handler
    ld hl,reform_out_of_memory_recovery        ; select reform out of memory recovery
    ld (command_error_pointer),hl              ; store the updated command error pointer
    ld hl,current_style_byte                   ; select current style byte
    ld a,(hl)
    push af
    ld (hl),$00
    ld de,(block_end_pointer)                  ; load selected block end
    call move_viewport_to_line_and_redraw            ; commit the new line anchor and rebuild the editor view
    call editor_insert_blank_line_after_current
    ld de,(document_cursor)                    ; load active document-line pointer
    ld (reform_generated_block_start),de       ; store reform generated block start
    inc de
    ld (reform_generated_block_end_exclusive),de ; store reform generated block end exclusive
    dec de
    call move_viewport_to_line_and_redraw            ; commit the new line anchor and rebuild the editor view
    call resolve_block_start_pointer
    ld hl,(block_end_pointer)                  ; load selected block end
    and a
    sbc hl,de
    ld b,h
    ld c,l
    inc bc
    push bc
    ld a,(ix+0)
    cp $BE
    jr c,emit_reform_first_line_indent
    inc ix

emit_reform_first_line_indent:
    ld a,(reform_first_line_spaces)            ; fetch reform first line spaces
    and a
    jr z,begin_reform_token_stream
    ld b,a

emit_next_reform_indent_space:
    call emit_reform_space
    djnz emit_next_reform_indent_space

begin_reform_token_stream:
    pop bc
    ld e,$00
    ld d,e

process_next_reform_token:
    ld a,(ix+0)
    inc ix
    call editor_classify_printable_character
    jr nz,handle_reform_literal_or_style
    push af
    ld a,d
    and a
    call nz,emit_reform_space
    pop af
    call emit_reform_character
    ld de,$0001
    jr process_next_reform_token

handle_reform_literal_or_style:
    cp $0D
    jr z,finish_reform_input_line
    cp $20
    jp c,apply_reform_style_control
    ld d,e
    jr process_next_reform_token

finish_reform_input_line:
    ld d,e
    dec bc
    xor a
    ld (current_style_byte),a                  ; store current style byte
    ld a,b
    or c
    jr nz,process_next_reform_token
    ld a,(reform_trailing_blank_lines)         ; fetch reform trailing blank lines
    and a
    jr z,replace_original_with_reformatted_block
    ld b,a
    ld a,(reform_generated_block_end_exclusive) ; read reform generated block end exclusive
    push af

append_reform_blank_line:
    push bc
    call editor_insert_blank_line_after_current
    pop bc
    djnz append_reform_blank_line
    pop af
    ld (reform_generated_block_end_exclusive),a ; store reform generated block end exclusive

replace_original_with_reformatted_block:
    call commit_line_and_redraw                      ; serialize the edited line before refreshing the viewport
    call delete_block
    call restore_reformatted_block_bounds
    call configure_block_justify
    pop af
    ld (current_style_byte),a                  ; store current style byte

restore_reform_error_handler_and_redraw:
    ld hl,(saved_out_of_memory_handler)        ; load saved out of memory handler
    ld (command_error_pointer),hl              ; store the updated command error pointer
    jp editor_redraw_status_panel

  ; Out-of-memory callback installed only during Reform. Restore the original block
  ; bounds and error hook, discard the partial replacement, then report the failure.
reform_out_of_memory_recovery:
    call restore_reformatted_block_bounds
    call delete_block
    call restore_reform_error_handler_and_redraw
    jp show_out_of_memory_error

saved_out_of_memory_handler:
    defb $00,$00

restore_reformatted_block_bounds:
    ld hl,(reform_generated_block_start)       ; load reform generated block start
    ld (block_start_pointer),hl                ; store the updated selected block start
    ld hl,(reform_generated_block_end_exclusive) ; load reform generated block end exclusive
    dec hl
    ld (block_end_pointer),hl                  ; store the updated selected block end
    ret

emit_reform_space:
    ld a,$20

emit_reform_character:
    push ix
    push bc
    push de
    ld hl,word_wrap_flag                       ; select Wordwrap state
    ld c,(hl)
    ld (hl),$01
    push bc
    push hl
    call editor_insert_typed_character_with_wordwrap
    pop hl
    pop bc
    ld (hl),c
    pop de
    pop bc
    pop ix
    ret

select_current_paragraph_as_block:
    ld de,(document_cursor)                    ; load active document-line pointer
    push de
    call find_line_pointer_by_index                  ; walk the compact stream to the requested logical line
    push hl
    pop ix
    pop de
    push de
    push hl

scan_backward_to_paragraph_start:
    call test_paragraph_start_marker
    jr z,store_paragraph_start_and_scan_forward
    ld a,d
    or e
    jr z,store_paragraph_start_and_scan_forward
    call editor_retreat_serialized_line
    jr scan_backward_to_paragraph_start

store_paragraph_start_and_scan_forward:
    ld (block_start_pointer),de                ; store the updated selected block start
    pop ix
    pop de

scan_forward_to_paragraph_end:
    ld (block_end_pointer),de                  ; store the updated selected block end
    ld hl,(last_document_line_index)           ; load last logical document-line index
    call compare_hl_de_preserving_hl                 ; compare two document positions while retaining the caller's HL value
    jr z,redraw_editor_after_command
    call editor_advance_serialized_line
    call test_paragraph_start_marker
    jr z,redraw_editor_after_command
    jr scan_forward_to_paragraph_end

test_paragraph_start_marker:
    push de
    push ix
    call editor_decode_line_and_classify_layout      ; expand the line and recover its picture/block classification
    pop ix
    pop de
    ld hl,(selected_span_start_cell)           ; load selected span start cell
    ld a,(hl)
    cp $20
    ret

set_block_begin:
    ld hl,(document_cursor)                    ; load active document-line pointer
    ld (block_start_pointer),hl                ; store the updated selected block start
    ld de,(block_end_pointer)                  ; load selected block end
    call clamp_position_to_document_length           ; limit the requested line number to the current document
    ld (block_end_pointer),de                  ; store the updated selected block end

redraw_editor_after_command:
    call editor_decode_visible_window
    call editor_redraw_document_viewport             ; rebuild the visible editor page
    call editor_decode_active_line
    jp editor_refresh_status_and_page_fields

set_block_end:
    ld hl,(document_cursor)                    ; load active document-line pointer
    ld (block_end_pointer),hl                  ; store the updated selected block end
    ld de,(block_start_pointer)                ; load selected block start
    call clamp_position_to_document_length           ; limit the requested line number to the current document
    jr nc,redraw_editor_after_command
    ld hl,$0000
    ld (block_start_pointer),hl                ; store the updated selected block start
    jr redraw_editor_after_command

go_to_first_line:
    ld hl,(document_start)                     ; load document start
    ld (viewport_line_pointer),hl              ; store the updated viewport line pointer
    ld hl,$0000
    ld (viewport_document_start),hl            ; store first document line visible in the viewport

commit_viewport_position_and_redraw:
    ld hl,(viewport_document_start)            ; load first document line visible in the viewport
    ld (document_cursor),hl                    ; store active document-line pointer
    jp redraw_editor_after_command

go_to_line_panel_descriptor:
    defb $0C,$1B,$01,$07,"Go to",0
go_to_line_value:
    defw 0

prompt_and_go_to_line:
    ld ix,go_to_line_panel_descriptor          ; point IX at go to line panel descriptor
    call initialise_editor_display             ; rebuild the editor frame before showing the message
    ld a,$03
    ld bc,$0002
    ld hl,go_to_line_value                     ; point HL at go to line value
    call edit_numeric_field                          ; run the bounded fixed-width decimal editor

go_to_requested_line:
    jr move_viewport_to_line_and_redraw

go_to_last_line:
    ld de,(last_document_line_index)           ; load last logical document-line index

move_viewport_to_line_and_redraw:
    call clamp_position_to_document_length
    ld (viewport_document_start),de            ; store first document line visible in the viewport
    call find_line_pointer_by_index                  ; walk the compact stream to the requested logical line
    ld (viewport_line_pointer),hl              ; store the updated viewport line pointer
    jr commit_viewport_position_and_redraw

clamp_position_to_document_length:
    ld hl,(last_document_line_index)           ; load last logical document-line index
    call compare_hl_de_preserving_hl                 ; compare two document positions while retaining the caller's HL value
    ret nc
    ex de,hl
    ret

find_line_pointer_by_index:
    ld hl,(document_start)                     ; load document start

scan_to_next_serialized_line:
    ld a,d
    or e
    ret z
    ld b,$FF
    ld a,$0D
    cpir                                       ; scan the bounded range for the requested byte
    dec de
    jr scan_to_next_serialized_line

resolve_block_line_pointers:
    ld de,(block_start_pointer)                ; load selected block start
    call find_line_pointer_by_index                  ; walk the compact stream to the requested logical line
    push hl
    ld de,(block_end_pointer)                  ; load selected block end
    inc de
    call find_line_pointer_by_index
    pop de
    ret

copy_block_after_cursor:
    call validate_defined_block                      ; reject the command unless both block endpoints form a valid range
    ret c
    ld hl,(document_cursor)                    ; load active document-line pointer
    ld de,(block_start_pointer)                ; load selected block start
    call compare_hl_de_preserving_hl
    jr c,adjust_copy_source_before_destination
    ld de,(block_end_pointer)                  ; load selected block end
    call compare_hl_de_preserving_hl
    ret c
    call compute_positive_block_line_delta
    call resolve_block_line_pointers                 ; convert block line numbers into compact-stream pointers

splice_copied_block_after_cursor:
    ld (replacement_span_start),de             ; store replacement span start
    ld (replacement_span_end),hl               ; store replacement span end
    ld de,(document_cursor)                    ; load active document-line pointer
    inc de
    call find_line_pointer_by_index
    ld (document_splice_start),hl              ; store document splice start
    ld (document_splice_end),hl                ; store document splice end
    call editor_replace_serialized_line
    call apply_block_position_delta
    ld de,(document_cursor)                    ; load active document-line pointer
    jp move_viewport_to_line_and_redraw

adjust_copy_source_before_destination:
    call compute_positive_block_line_delta
    call resolve_block_line_pointers                 ; convert block line numbers into compact-stream pointers
    push hl
    and a
    sbc hl,de
    ld b,h
    ld c,l
    pop hl
    add hl,bc
    ex de,hl
    add hl,bc
    ex de,hl
    jr splice_copied_block_after_cursor

compute_negative_block_line_delta:
    ld de,(block_end_pointer)                  ; load selected block end
    ld hl,(block_start_pointer)                ; load selected block start
    and a
    sbc hl,de
    dec hl
    ld (block_position_delta_operand),hl       ; store the updated block position delta operand
    ret

compute_positive_block_line_delta:
    call compute_negative_block_line_delta
    ex de,hl
    ld hl,$0000
    and a
    sbc hl,de
    ld (block_position_delta_operand),hl       ; store the updated block position delta operand
    ret

apply_block_position_delta:
    ld hl,$FFBE
    jp editor_adjust_document_positions

delete_block:
    call validate_defined_block                      ; reject the command unless both block endpoints form a valid range
    ret c
    ld ix,(illustration_table_pointer)         ; load illustration table pointer
    ld b,$20

scan_picture_records_for_deleted_block:
    ld e,(ix+1)
    ld d,(ix+2)
    ld hl,(block_end_pointer)                  ; load selected block end
    call compare_hl_de_preserving_hl
    jr c,advance_deleted_picture_scan
    ld hl,(block_start_pointer)                ; load selected block start
    ex de,hl
    call compare_hl_de_preserving_hl
    jr c,advance_deleted_picture_scan
    ld (ix+0),$00

advance_deleted_picture_scan:
    ld de,$0010
    add ix,de
    djnz scan_picture_records_for_deleted_block
    call compute_negative_block_line_delta
    ld hl,(block_start_pointer)                ; load selected block start
    ld (document_cursor),hl                    ; store active document-line pointer
    call resolve_block_line_pointers                 ; convert block line numbers into compact-stream pointers
    ld (document_splice_end),hl                ; store document splice end
    ld (document_splice_start),de              ; store document splice start
    ld (replacement_span_start),hl             ; store replacement span start
    ld (replacement_span_end),hl               ; store replacement span end
    call editor_replace_serialized_line
    call apply_block_position_delta
    ld hl,(document_start)                     ; load document start
    ld de,(document_end)                       ; load end of the compact document stream
    call compare_hl_de_preserving_hl
    jr nz,clear_block_after_delete_and_reposition
    ld (hl),$0D
    inc hl
    ld (document_end),hl                       ; store end of the compact document stream
    ld hl,$0000
    ld (last_document_line_index),hl           ; store the updated last logical document-line index

clear_block_after_delete_and_reposition:
    ld de,(block_start_pointer)                ; load selected block start
    ld hl,no_block_line_sentinel               ; point HL at the sentinel representing no active block
    ld (block_start_pointer),hl                ; store the updated selected block start
    ld (block_end_pointer),hl                  ; store the updated selected block end
    jp move_viewport_to_line_and_redraw

go_to_block_start:
    ld de,(block_start_pointer)                ; load selected block start
    jp move_viewport_to_line_and_redraw

find_prompt_descriptor:
    defb $08,$10,$01,$20,"Find",0
replace_prompt_descriptor:
    defb $0C,$10,$01,$20,"Replace",0
find_pattern_buffer:
    defb "                                "  ; 32-byte fixed-width editable field
find_pattern_length:
    defb 0
replacement_buffer:
    defb "                                "  ; 32-byte fixed-width editable field
replacement_length:
    defb 0
last_search_start_column:
    defb 0  ; 64 - find_pattern_length
saved_search_column:
    defb 0
saved_search_line:
    defw 0


prompt_find_field:
    ld ix,find_prompt_descriptor               ; select find prompt descriptor
    ld hl,find_pattern_buffer                  ; select find pattern buffer as the working area
    jp edit_search_field

prompt_replace_field:
    ld ix,replace_prompt_descriptor            ; select replace prompt descriptor
    ld hl,replacement_buffer                   ; select replacement buffer as the working area
    jp edit_search_field

trim_search_field_length:
    ld b,$20

trim_next_trailing_space:
    ld a,(hl)
    dec hl
    cp $20
    ld a,b
    ret nz
    djnz trim_next_trailing_space
    ld a,b
    ret

find_next_from_cursor:
    ld hl,(document_cursor)                    ; load active document-line pointer
    ld (saved_search_line),hl                  ; store the updated saved search line
    ld hl,(current_line_column)                ; load current line column
    ld (saved_search_column),hl                ; store saved search column
    jr search_from_saved_position

configure_find_and_replace:
    call prompt_find_field
    jp nz,redraw_editor_after_command
    call prompt_replace_field
    jp nz,redraw_editor_after_command
    call redraw_editor_after_command           ; return to the editor with transient state rebuilt
    ld hl,$0000
    ld (saved_search_line),hl                  ; store the updated saved search line
    ld a,$FF
    ld (saved_search_column),a                 ; store saved search column

search_from_saved_position:
    ld hl,find_pattern_buffer+31
    call trim_search_field_length
    ld (find_pattern_length),a                 ; store the updated find pattern length
    and a
    ret z
    ld b,a
    ld a,$40
    sub b
    ld (last_search_start_column),a            ; store last search start column
    ld hl,replacement_buffer+31
    call trim_search_field_length
    ld (replacement_length),a                  ; store the updated replacement length
    ld de,(saved_search_line)                  ; load saved search line
    call find_line_pointer_by_index
    push hl
    pop ix
    call editor_decode_line_and_classify_layout      ; expand the line and recover its picture/block classification
    ld a,(saved_search_column)                 ; read saved search column
    inc a
    ld hl,(last_search_start_column)           ; load last search start column
    cp l
    jr nc,advance_search_to_next_line
    ld (saved_search_column),a                 ; store saved search column
    call editor_line_cell_address
    ld bc,(last_search_start_column)           ; load last search start column
    sub c
    neg
    inc a
    ld b,a
    jr scan_search_candidates

advance_search_to_next_line:
    call editor_decode_line_and_classify_layout      ; expand the line and recover its picture/block classification
    xor a
    ld (saved_search_column),a                 ; store saved search column
    ld hl,edit_line_buffer                     ; select expanded 64-cell edit buffer as the working area
    ld a,(last_search_start_column)            ; read last search start column
    ld b,a

scan_search_candidates:
    ld de,find_pattern_buffer                  ; select find pattern buffer as the working area

try_next_search_column:
    push bc
    push de
    push hl
    ld a,(find_pattern_length)                 ; fetch find pattern length
    ld b,a

compare_search_pattern:
    ld a,(de)
    cp $20
    jr z,accept_search_pattern_character
    cp (hl)
    jr nz,advance_search_candidate

accept_search_pattern_character:
    inc hl
    inc hl
    inc de
    djnz compare_search_pattern
    pop hl
    pop de
    pop bc
    jr accept_search_match

advance_search_candidate:
    ld hl,saved_search_column                  ; select saved search column
    inc (hl)
    pop hl
    pop de
    pop bc
    inc hl
    inc hl
    djnz try_next_search_column
    ld hl,(saved_search_line)                  ; load saved search line
    inc hl
    ld (saved_search_line),hl                  ; store the updated saved search line
    ex de,hl
    ld hl,(last_document_line_index)           ; load last logical document-line index
    call compare_hl_de_preserving_hl
    jp nc,advance_search_to_next_line
    ld hl,$0000
    ld (saved_search_line),hl                  ; store the updated saved search line
    ld a,$01
    cp l
    ret

accept_search_match:
    ld a,(saved_search_column)                 ; read saved search column
    ld (current_line_column),a                 ; store the updated current line column
    ld de,(saved_search_line)                  ; load saved search line
    ld hl,(last_document_line_index)           ; load last logical document-line index
    call compare_hl_de_preserving_hl
    jr c,move_to_search_match
    inc de
    ld (saved_search_line),de                  ; store the updated saved search line
    dec de

move_to_search_match:
    call move_viewport_to_line_and_redraw            ; commit the new line anchor and rebuild the editor view
    cp a
    ret

replace_current_match:
    ld hl,(left_margin_column)                 ; load left margin column
    ld a,(insert_mode_flag)                    ; inspect insert mode flag
    ld bc,(word_wrap_flag)                     ; load Wordwrap state
    push hl
    push af
    push bc
    ld hl,$3F00
    ld (left_margin_column),hl                 ; store left margin column
    xor a
    ld (word_wrap_flag),a                      ; publish Wordwrap state
    inc a
    ld (insert_mode_flag),a                    ; publish insert mode flag
    ld a,(find_pattern_length)                 ; fetch find pattern length
    ld b,a

delete_matched_characters:
    push bc
    call editor_delete_at_cursor
    pop bc
    djnz delete_matched_characters
    ld a,(replacement_length)                  ; fetch replacement length
    and a
    jr z,restore_editor_state_after_replace
    ld hl,replacement_buffer                   ; select replacement buffer as the working area
    ld b,a

insert_replacement_characters:
    push bc
    push hl
    ld a,(hl)
    call editor_insert_typed_character_with_wordwrap
    pop hl
    pop bc
    inc hl
    djnz insert_replacement_characters

restore_editor_state_after_replace:
    call commit_line_and_redraw                      ; serialize the edited line before refreshing the viewport
    pop bc
    pop af
    pop hl
    ld (left_margin_column),hl                 ; store left margin column
    ld (insert_mode_flag),a                    ; publish insert mode flag
    ld (word_wrap_flag),bc                     ; publish Wordwrap state
    ret

edit_search_field:
    push hl
    call initialise_editor_display             ; rebuild the editor frame before showing the message
    ld d,$1F
    ld bc,$0000
    pop ix
    jp edit_selector

move_viewport_twelve_lines_up:
    ld hl,editor_retreat_serialized_line            ; select editor internal vector 63

move_viewport_by_twelve_lines:
    ld de,(viewport_document_start)            ; load first document line visible in the viewport
    ld ix,(viewport_line_pointer)              ; load viewport line pointer
    ld b,$0C
    ld (twelve_line_step_vector_operand),hl    ; store the updated twelve line step vector operand

move_next_of_twelve_lines:
    call editor_retreat_serialized_line
    djnz move_next_of_twelve_lines
    ld (viewport_document_start),de            ; store first document line visible in the viewport
    ld (viewport_line_pointer),ix              ; store the updated viewport line pointer
    jp commit_viewport_position_and_redraw

move_viewport_twelve_lines_down:
    ld hl,editor_advance_serialized_line            ; select editor internal vector 62
    jr move_viewport_by_twelve_lines

  ; Font selection occupies bits 2-3 of current_style_byte.  Before stepping
  ; the slot, preserve the original byte in A while reducing memory to the four
  ; effect bits that must survive the change.  Masking the new slot implements
  ; cyclic 1→2→3→4→1 and the reverse sequence without a branch table.
prepare_current_style_for_font_step:
    ld hl,current_style_byte  ; active style remains addressable for the merge below
    ld a,(hl)  ; retain the old slot number for arithmetic
    ld b,a  ; historical scratch copy; B is not otherwise consumed here
    and $33  ; keep bold/italic, underline and superscript only
    ld (hl),a  ; discard old font, reserved and inverse bits
    ld a,b  ; return the complete old style in A
    ret

select_next_font:
    call prepare_current_style_for_font_step
    add a $04  ; advance the two-bit slot field

install_selected_font_bits:
    and $0C  ; wrap and isolate bits 2-3
    or (hl)  ; merge the unchanged effect bits
    ld (hl),a  ; publish the new typing style
    jr refresh_style_display

select_previous_font:
    call prepare_current_style_for_font_step
    sub $04  ; subtraction plus mask wraps slot 1 back to slot 4
    jr install_selected_font_bits

  ; Style commands are simple XOR toggles.  They change the typing state only;
  ; existing text is altered separately by Set, Line/Set style or Block/Set style.
toggle_underline_style:
    ld a,$10  ; underline bit

toggle_current_style_bit:
    ld hl,current_style_byte                   ; select current style byte
    xor (hl)  ; invert the requested effect while retaining every other field
    ld (hl),a

refresh_style_display:
    call editor_rebuild_style_status  ; rebuild style labels and the sample glyph
    jp editor_redraw_status_panel  ; repaint the top status area and sample glyph

toggle_bold_style:
    ld a,$01  ; bold synthesis selector bit
    jr toggle_current_style_bit

toggle_italic_style:
    ld a,$02  ; italic synthesis selector bit
    jr toggle_current_style_bit

toggle_superscript_style:
    ld a,$20  ; source-row offset bit
    jr toggle_current_style_bit

selected_span_start_cell:
    defw edit_line_buffer
selected_span_end_cell:
    defw $91FD
selected_span_cell_count:
    defb $40


prepare_selected_line_span:
    ld a,(left_margin_column)                  ; read left margin column
    ld b,a
    call editor_line_cell_address
    ld (selected_span_start_cell),hl           ; store selected span start cell
    ld a,(right_margin_column)                 ; read right margin column
    call editor_line_cell_address
    ld (selected_span_end_cell),hl             ; store selected span end cell
    sub b
    inc a
    ld (selected_span_cell_count),a            ; store the updated selected span cell count
    ret

count_leading_spaces_in_selected_span:
    ld hl,(selected_span_start_cell)           ; load selected span start cell
    ld c,$00
    ld a,(selected_span_cell_count)            ; fetch selected span cell count
    ld b,a

count_next_leading_space:
    ld a,(hl)
    cp $20
    ret nz
    inc c
    inc hl
    inc hl
    djnz count_next_leading_space
    ret

count_trailing_spaces_in_selected_span:
    ld hl,(selected_span_end_cell)             ; load selected span end cell
    ld c,$00
    ld a,(selected_span_cell_count)            ; fetch selected span cell count
    ld b,a

count_previous_trailing_space:
    ld a,(hl)
    cp $20
    ret nz
    inc c
    dec hl
    dec hl
    djnz count_previous_trailing_space
    ret

centre_current_line:
    call centre_selected_line
    jp commit_line_and_redraw

unjustify_current_line:
    call remove_line_justification
    jp commit_line_and_redraw

justify_current_line:
    call remove_line_justification
    call justify_selected_line
    jp commit_line_and_redraw

centre_selected_line:
    call count_leading_spaces_in_selected_span
    ld d,c
    call count_trailing_spaces_in_selected_span
    ld a,d
    cp c
    ret z
    inc a
    cp c
    ret z
    ld a,c
    cp d
    jr c,shift_line_left_toward_centre
    call shift_selected_line_right
    jr centre_selected_line

shift_line_left_toward_centre:
    call shift_selected_line_left
    jr centre_selected_line

shift_selected_line_left_if_margin_blank:
    ld hl,(selected_span_start_cell)           ; load selected span start cell
    ld a,(hl)
    cp $20
    ret nz

shift_selected_line_left:
    ld a,(left_margin_column)                  ; read left margin column
    jp editor_delete_at_column

shift_selected_line_right:
    ld a,(left_margin_column)                  ; read left margin column
    jp editor_insert_blank_at_column

remove_line_justification:
    call count_leading_spaces_in_selected_span
    ld a,b
    and a
    ret z
    ld c,b
    ld d,h
    ld e,l

compact_next_line_cell:
    ld a,(hl)
    cp $20
    jr nz,copy_nonspace_line_cell
    call copy_character_style_cell
    dec b
    jr z,blank_remainder_after_compaction

skip_redundant_spaces:
    ld a,(hl)
    cp $20
    jr nz,copy_nonspace_line_cell
    inc hl
    inc hl
    djnz skip_redundant_spaces
    jr blank_remainder_after_compaction

copy_nonspace_line_cell:
    call copy_character_style_cell
    djnz compact_next_line_cell

blank_remainder_after_compaction:
    ld a,c
    and a
    ret z
    ex de,hl

clear_next_line_cell:
    ld (hl),$20
    inc hl
    ld (hl),$00
    inc hl
    dec c
    jr nz,clear_next_line_cell
    ret

copy_character_style_cell:
    ld (de),a
    dec c
    inc de
    inc hl
    ld a,(hl)
    ld (de),a
    inc de
    inc hl
    ret

justify_scan_column:
    defb 0


justify_selected_line:
    ld a,(left_margin_column)                  ; read left margin column
    ld (justify_scan_column),a                 ; store justify scan column
    call test_current_justify_gap
    ret nz
    ld hl,justify_scan_column                  ; select justify scan column
    inc (hl)
    call test_current_justify_gap
    ret nz

insert_spaces_until_right_margin:
    ld hl,(selected_span_end_cell)             ; load selected span end cell
    ld a,(hl)
    cp $20
    ret nz
    ld hl,justify_scan_column                  ; select justify scan column
    inc (hl)
    ld a,(hl)
    call editor_insert_blank_at_column
    call find_next_word_gap
    jr insert_spaces_until_right_margin

find_next_word_gap:
    call test_current_justify_gap
    ret z
    jr find_next_word_gap

test_current_justify_gap:
    ld a,(justify_scan_column)                 ; read justify scan column
    call editor_read_character_and_style_at_column
    ld a,c
    cp $20
    jr z,advance_justify_scan_column
    inc hl
    inc hl
    ld a,(hl)
    cp $20
    jr nz,advance_justify_scan_column
    ret

advance_justify_scan_column:
    ld hl,justify_scan_column                  ; select justify scan column
    inc (hl)
    ld a,(right_margin_column)                 ; read right margin column
    cp (hl)
    jr nc,test_current_justify_gap
    ld a,(left_margin_column)                  ; read left margin column
    ld (hl),a
    cp $FF

return_from_format_command:
    ret
    defb $00,$C3,$21,$B2

clear_block_selection:
    jp loaded_document_entry
finish_print_job_entry:
    jp finish_print_job_and_return_to_editor

  ; File/utility transaction state follows the two jump stubs.  Each filename
  ; record occupies fourteen bytes: ten mutable display cells, a fixed type and a
  ; terminator.  The BASIC bridge publishes only base cells 0..6 plus the type.
document_transfer_base:
    defw vertical_text_markers
active_utility_entry:
    defw $AFFA
utility_length_filename_record:
    defb "          ","UTH",0  ; two-byte length preflight
all_fonts_filename_record:
    defb "Tmfns     ","FNS",0  ; four resident fonts as one transfer
document_filename_record:
    defb "          ","TMF",0  ; complete header plus compact text
utility_body_filename_record:
    defb "          ","UTL",0

top_menu_title_stream:
    defb "  Edit    Line   Block   Style    File    Pics.   Misc.  Print  "
  ; eight fixed four-cell titles rendered as two 32-column rows


current_top_menu_index:
    defb 6


current_submenu_selection:
    defb 12


menu_highlight_attribute:
    defb $47


line_menu_panel_descriptor:
    defb $03,$04,$12,$0E,$00  ; five-byte framework panel descriptor for Line


line_menu_text_stream:
  ; Line menu
    defb $D6
    defb "5-Go to first"
    defb $06
    defb "8-Go to last"
    defb $06
    defb "6-Go 12 down"
    defb $06
    defb "7-Go 12 up"
    defb $06
    defb "G-Go to"
    defb $06
    defb "1-Go to #1"
    defb $06
    defb "2-Go to #2"
    defb $06
    defb "3-Go to #3"
    defb $06
    defb "4-Go to #4"
    defb $06
    defb "!-Set #1"
    defb $06
    defb "@-Set #2"
    defb $06
    defb "#-Set #3"
    defb $06
    defb "$-Set #4"
    defb $0D
    defb "----"
    defb $06
    defb "S-Set style"
    defb $06
    defb "C-Center"
    defb $06
    defb "J-Justify"
    defb $06
    defb "Y-Unjustify"
    defb $0D
    defb $00


line_menu_command_keys:
    defb $35,$38,$36,$37,$47,$31,$32,$33,$34,$21,$40,$23,$24,$53,$43,$4A,$59
  ; positional commands for Line: 5 8 6 7 G 1 2 3 4 ! @ # $ S C J Y


block_menu_panel_descriptor:
    defb $03,$0D,$12,$0C,$00


block_menu_text_stream:
  ; Block menu
    defb $D6
    defb "9-Begin"
    defb $06
    defb "0-End"
    defb $06
    defb "P-Paragraph"
    defb $06
    defb "*-Scratch"
    defb $0D
    defb "----"
    defb $06
    defb "`-Delete"
    defb $06
    defb ":-Copy"
    defb $0D
    defb "----"
    defb $06
    defb "|-Set style"
    defb $06
    defb "?-Center"
    defb $06
    defb "--Justify"
    defb $06
    defb "[-Unjustify"
    defb $06
    defb "+-Left"
    defb $06
    defb "=-Right"
    defb $0D
    defb "----"
    defb $06
    defb "/-Reform"
    defb $06
    defb "  Spaces:5"
    defb $06
    defb "  Lines:0"
    defb $0D
    defb $00


block_menu_command_keys:
    defb $39,$30,$50,$2A,$60,$3A,$C3,$3F,$2D,$C6,$2B,$3D,$2F,$10,$11
  ; positional commands for Block: 9 0 P * ` : <C3> ? - <C6> + = / <10> <11>


style_menu_panel_descriptor:
    defb $03,$14,$0E,$0E,$00  ; five-byte framework panel descriptor for Style


style_menu_text_stream:
  ; Style menu
    defb $D6
    defb "B-Bold"
    defb $06
    defb "I-Italic"
    defb $06
    defb "U-Underline"
    defb $06
    defb "^-Superscript"
    defb $0D
    defb "----"
    defb $06
    defb "X-Next font"
    defb $06
    defb "Z-Last font"
    defb $0D
    defb "----"
    defb $06
    defb "D-Set"
    defb $06
    defb "A-Take"
    defb $0D
    defb "----"
    defb $06
    defb "  Load"
    defb $06
    defb "  Save"
    defb $06
    defb "  Cat"
    defb $0D
    defb $00


style_menu_medium_patch_residue:
    defb $79,$0D,$00


style_menu_command_keys:
    defb $42,$49,$55,$5E,$58,$5A,$44,$41,$12,$13,$1A
  ; positional commands for Style: B I U ^ X Z D A <12> <13> <1A>


file_menu_panel_descriptor:
    defb $03,$1E,$03,$0A,$00


file_menu_text_stream:
  ; File menu
    defb $D6
    defb "  Load"
    defb $06
    defb "  Save"
    defb $06
    defb "  Cat"
    defb $0D
    defb $00


file_menu_medium_patch_residue:
  ; Unreachable after the active stream terminator. The tape core overwrites
  ; the first bytes to extend Cat to Verify; the remaining legacy TXT/DTP
  ; menu text is retained exactly but is not referenced by the D80 controller.
    defb $20,$54,$58,$54,$06,$20,$20,$56,$65,$72,$69,$66,$79,$20,$54,$58
    defb $54,$06,$20,$20,$4D,$65,$72,$67,$65,$20,$20,$54,$58,$54,$0D,$2D
    defb $2D,$2D,$2D,$06,$20,$20,$4C,$6F,$61,$64,$20,$20,$20,$44,$54,$50
    defb $06,$20,$20,$53,$61,$76,$65,$20,$20,$20,$44,$54,$50,$06,$20,$20
    defb $56,$65,$72,$69,$66,$79,$20,$44,$54,$50,$0D,$00


file_menu_command_keys:
    defb $14,$15,$16,$17,$18,$19,$1B
  ; positional commands for File: <14> <15> <16> <17> <18> <19> <1B>


pictures_menu_panel_descriptor:
    defb $03,$24,$05,$0E,$00


pictures_menu_text_stream:
  ; Pictures menu
    defb $D6
    defb "\"-Edit"
    defb $06
    defb "_-Delete"
    defb $0D
    defb "----"
    defb $06
    defb "  Delete all"
    defb $0D
    defb $00


print_menu_panel_descriptor:
    defb $03,$2E,$0B,$10,$00


print_menu_text_stream:
  ; Print menu
    defb $D6
    defb "  Edit header"
    defb $06
    defb "  Edit footer"
    defb $06
    defb "  H-T Space  2"
    defb $06
    defb "  Dlines    30"
    defb $06
    defb "  T-F Space  2"
    defb $06
    defb "  Skip       8"
    defb $06
    defb "  1st page   1"
    defb $0D
    defb "----"
    defb $06
    defb "  Start"
    defb $06
    defb "  Pages"
    defb $06
    defb "  Block"
    defb $0D
    defb $00


print_menu_command_keys:
    defb $D2,$D3,$D4,$D5,$D6,$D7,$D8,$DC,$E6,$F0
  ; positional commands for Print: <D2> <D3> <D4> <D5> <D6> <D7> <D8> <DC> <E6> <F0>


misc_menu_panel_descriptor:
    defb $03,$2C,$13,$10,$00


misc_menu_text_stream:
  ; Miscellaneous menu
    defb $D6
    defb "F-Find"
    defb $06
    defb "N-Next find"
    defb $06
    defb "R-Replace"
    defb $0D
    defb "----"
    defb $06
    defb "W-Wordwrap"
    defb $06
    defb "V-Video"
    defb $06
    defb "  Pagemarks"
    defb $06
    defb "  Speed"
    defb $06
    defb "  Colours"
    defb $06
    defb "<-Left margin"
    defb $06
    defb ">-Right margin"
    defb $06
    defb "'-Switch tab"
    defb $06
    defb "  Reset tabs"
    defb $0D
    defb "----"
    defb $06
    defb "  Basic"
    defb $06
    defb "  Ramtop 65000"
    defb $06
    defb "  Load utility"
    defb $06
    defb "%-          "
    defb $06
    defb "  Update Ramtop"
    defb $0D
    defb $00


misc_menu_command_keys:
    defb $46,$4E,$52,$57,$56,$C8,$C9,$CA,$3C,$3E,$27,$D0,$CB,$CC,$CD,$25,$CF
  ; positional commands for Miscellaneous: F N R W V <C8> <C9> <CA> < > ' <D0> <CB> <CC> <CD> % <CF>


pictures_menu_command_keys:
    defb $22,$5F,$1C
  ; positional commands for Pictures: " _ <1C>


font_selector_panel_descriptor:
    defb $0F,$16,$05,$0A,$57,$48,$41,$54,$20,$3F,$00


font_selector_text_stream:
  ; Font selector
    defb $D6
    defb "Font 1"
    defb $06
    defb "Font 2"
    defb $06
    defb "Font 3"
    defb $06
    defb "Font 4"
    defb $06
    defb "All fonts"
    defb $0D
    defb $00


picture_region_panel_descriptor:
    defb $0A,$16,$08,$0A,$54,$59,$50,$45,$20,$3F,$00


picture_region_text_stream:
  ; Picture-region selector
    defb $D6
    defb "Delete"
    defb $06
    defb " AL  "
    defb $BA
    defb $BA
    defb $06
    defb " UP  "
    defb $BB
    defb $BB
    defb $06
    defb " DO  "
    defb $BC
    defb $BC
    defb $06
    defb " UL  "
    defb $BD
    defb $BD
    defb $06
    defb " UR  "
    defb $BE
    defb $BE
    defb $06
    defb " DL  "
    defb $BF
    defb $BF
    defb $06
    defb " DR  "
    defb $C0
    defb $C0
    defb $0D
    defb $00
    defb $08
    defb $14
    defb $0B
    defb $0E
    defb "EDIT PIC"
    defb $00
    defb $08
    defb $14
    defb $0B
    defb $0E
    defb "SET  PIC"
    defb $00
    defb " \"          \""
    defb $00


menu_descriptor_table:
menu_descriptor_edit:
    defw line_menu_panel_descriptor,line_menu_text_stream
menu_descriptor_line:
    defw line_menu_panel_descriptor,line_menu_text_stream
menu_descriptor_block:
    defw block_menu_panel_descriptor,block_menu_text_stream
menu_descriptor_style:
    defw style_menu_panel_descriptor,style_menu_text_stream
menu_descriptor_file:
    defw file_menu_panel_descriptor,file_menu_text_stream
menu_descriptor_pictures:
    defw pictures_menu_panel_descriptor,pictures_menu_text_stream
menu_descriptor_miscellaneous:
    defw misc_menu_panel_descriptor,misc_menu_text_stream
menu_descriptor_print:
    defw print_menu_panel_descriptor,print_menu_text_stream
menu_descriptor_font_selector:
    defw font_selector_panel_descriptor,font_selector_text_stream
menu_descriptor_picture_region:
    defw picture_region_panel_descriptor,picture_region_text_stream


menu_key_list_pointer_table:
    defw line_menu_command_keys  ; Edit slot is closed but shares the Line list
    defw line_menu_command_keys
    defw block_menu_command_keys
    defw style_menu_command_keys
    defw file_menu_command_keys
    defw pictures_menu_command_keys
    defw misc_menu_command_keys
    defw print_menu_command_keys


current_menu_key_list_pointer:
    defw misc_menu_command_keys


  ; Normalize one extended-mode keystroke before any menu code sees it.
  ; Ordinary controls below $10 survive; the unused $10-$1F band and the
  ; reserved token range at $C7 and above are converted to zero.
read_filtered_menu_key:
    call error_handler_vectors  ; read one uppercase key through the shared editor service
    cp $C7  ; codes from $C7 upward are reserved menu tokens
    call nc,reject_menu_key  ; reject the reserved token band
    cp $10  ; controls below $10 remain meaningful
    jr c,publish_menu_key
    cp $20  ; the unused $10-$1F control band must not dispatch
    call c,reject_menu_key  ; convert an unused control to the no-key value

publish_menu_key:
    ld (error_message_prefix),a  ; publish the normalized key for every later stage
    ret

reject_menu_key:
    xor a  ; zero is the controller's no-usable-key result
    ret

  ; Paint the permanent eight-slot menu bar and its attributes. The visible
  ; titles are one 64-character stream rendered as two 32-column rows; the
  ; current index selects exactly four attribute cells for highlighting.
draw_top_menu_bar:
    ld ix,top_menu_title_stream  ; 64-character title stream for the eight four-cell slots
    ld b,$02  ; render the bar as two 32-column text rows
    call render_64_column_status_row_service         ; draw the status text with paired four-pixel glyphs
    ld hl,$5840  ; attribute row beneath the top-menu text
    ld b,$20  ; all eight slots occupy 32 attribute cells
    ld a,(editor_attribute)  ; base attribute follows the current editor colour scheme

fill_top_menu_attributes:
    ld (hl),a
    inc hl
    djnz fill_top_menu_attributes
    ld de,$5840  ; restart at the first top-menu attribute cell
    ld a,(current_top_menu_index)  ; select the active four-cell slot
    ld l,a
    ld h,$00
    add hl,hl  ; four attributes per top-menu title
    add hl,hl  ; index × 4
    add hl,de  ; HL now addresses the active slot
    ld b,$04  ; highlight exactly one four-cell title
    ld a,(menu_highlight_attribute)  ; use the persistent menu highlight attribute

highlight_active_top_menu:
    ld (hl),a
    inc hl
    djnz highlight_active_top_menu
    ret

  ; Read a normalized key and apply only K/L to the top-menu index. C is the
  ; transaction flag returned to the outer loop: zero means the top menu moved
  ; and its submenu must be reopened; one means the key belongs to another stage.
read_key_and_update_top_menu:
    call read_filtered_menu_key  ; normalize one key before interpreting K/L
    ld c,$00  ; assume a top-menu move until proved otherwise
    ld hl,current_top_menu_index  ; the top index is updated in place
    cp $4B  ; K selects the previous top menu
    jr z,select_previous_top_menu
    cp $4C  ; L selects the next top menu
    jr z,select_next_top_menu
    ld c,$01  ; all other keys belong to the remaining controller stages

wrap_top_menu_index:
    push af  ; preserve the key while normalizing the index
    ld a,(hl)
    and $07  ; eight slots wrap by masking to 0..7
    ld (hl),a
    pop af
    ret

select_previous_top_menu:
    dec (hl)
    jr wrap_top_menu_index

select_next_top_menu:
    inc (hl)
    jr wrap_top_menu_index

  ; Enter extended mode through the callback installed in the shared framework.
  ; First commit the live edit line, then reset the submenu row and materialize
  ; the panel, stream and positional-key list selected by the top-menu index.
enter_extended_mode:
    call textmachine_commit_line  ; commit the ordinary edit line before changing UI mode
    call reset_submenu_and_open_top_menu  ; row zero and the selected menu become active

  ; Permanent extended-mode transaction. The controller redraws the ordinary
  ; editor state, paints the menu layer, normalizes one key, updates top/submenu
  ; selection, translates ENTER into a positional command and dispatches it.
run_extended_mode_loop:
    call textmachine_commit_line  ; commit any command-side line changes before the next cycle
    ld a,(current_top_menu_index)  ; Edit slot zero has no submenu
    and a
    call nz,fill_editor_attributes_entry  ; refresh menu-dependent editor state only for an open menu
    ld a,(current_top_menu_index)  ; choose between submenu and plain Edit presentation
    and a
    jr nz,paint_extended_mode_and_read_key
    call editor_paint_ruler_margin_attributes  ; restore the ordinary editor chrome for the Edit slot
    call editor_copy_active_line_to_viewport         ; publish the active cells before repainting the editor layer
    call editor_invert_cursor
    call editor_refresh_cursor_column_status

  ; Repaint the top bar and read the next extended-mode key. The two explicit
  ; escape controls either leave extended mode or collapse back to the Edit slot
  ; before the common selection/dispatch path continues.
paint_extended_mode_and_read_key:
    call prepare_selected_line_span_entry  ; refresh dynamic status text before painting menus
    call draw_top_menu_bar  ; paint titles and highlight the current top slot
    call read_key_and_update_top_menu  ; read a key and apply any K/L movement
    cp $0E  ; the mode-toggle control returns to ordinary editing
    jp z,editor_redraw_document_viewport
    cp $07  ; EDIT collapses to the menu-less Edit slot
    jr nz,process_extended_mode_key
    xor a  ; top index zero means no submenu panel
    ld (current_top_menu_index),a              ; store the updated current top menu index
    ld c,$00  ; force the menu-open path after collapsing

  ; Complete one key transaction. ENTER is first translated from submenu row to
  ; command byte; a moved top menu is reopened, O/M update the row, and the final
  ; published command is offered to the tagged and direct dispatch layers.
process_extended_mode_key:
    cp $0D  ; ENTER first becomes the selected row's command byte
    call z,translate_selected_row_to_command
    ld a,c  ; C reports whether K/L moved the top menu
    and a
    call z,reset_submenu_and_open_top_menu  ; a moved menu must install a new panel and key list
    call update_submenu_row_from_om_key  ; O/M may now move within that menu
    call render_current_submenu_selection  ; repaint the submenu with its resulting selection
    ld hl,direct_command_key_list  ; direct-command list terminator also anchors tagged dispatch
    ld a,(error_message_prefix)  ; dispatch the final published key, not necessarily the raw key
    call dispatch_command_key
    ld a,(current_top_menu_index)  ; only an open menu needs post-command restoration
    and a
    call nz,restore_extended_ui_after_command
    call editor_decode_active_line  ; finish by restoring the ordinary cursor/display state
    jr run_extended_mode_loop

  ; Commands may replace panels, text streams or editor state. A handled command
  ; therefore restores the normal editor/menu presentation and reopens the same
  ; top menu; an unhandled key leaves the current display untouched.
restore_extended_ui_after_command:
    ld a,(command_handled_flag)  ; the dispatcher leaves this nonzero only for a known command
    and a
    ret z
    call textmachine_redraw_editor  ; close transient command panels
    call editor_copy_active_line_to_viewport  ; rebuild editor status after the command
    call editor_invert_cursor
    jp open_selected_top_menu  ; reopen the same top menu with row selection preserved

  ; ENTER does not have a command meaning of its own. Resolve the current row
  ; through the menu's positional key list and republish that byte as though the
  ; user had pressed the command shortcut directly.
translate_selected_row_to_command:
    ld a,(current_top_menu_index)  ; Edit slot zero cannot resolve a positional command
    and a
    ret z
    ld a,(current_submenu_selection)  ; zero-based submenu row
    ld l,a
    ld h,$00
    ld de,(current_menu_key_list_pointer)  ; active menu's positional command-byte list
    add hl,de  ; select the command corresponding to the highlighted row
    ld a,(hl)
    ld (error_message_prefix),a  ; republish it for the ordinary dispatcher
    ret

direct_command_key_list:
    defb $36,$37,$38,$35,$39,$30,$50,$60,$3A,$2D,$53,$C3,$2F,$52,$3F,$C6
    defb $2B,$3D,$46,$4E,$47,$43,$59,$4A,$55,$42,$49,$5E,$5A,$58,$56,$3C
    defb $3E,$57


direct_command_key_list_terminator:
    defb 0
command_handled_flag:
    defb 1  ; set before dispatch, cleared when no binding matches


special_command_table:
special_command_set_left_margin:
    defb $0A
    defw editor_move_cursor_down
special_command_set_right_margin:
    defb $08
    defw editor_move_cursor_left
special_command_toggle_tab_stop:
    defb $09
    defw editor_move_cursor_right
special_command_clear_all_tab_stops:
    defb $0B
    defw editor_move_cursor_up
special_command_reform_spaces:
    defb $10
    defw set_reform_first_line_spaces
special_command_reform_lines:
    defb $11
    defw set_reform_trailing_blank_lines
special_command_font_load:
    defb $12
    defw load_selected_font_or_font_set
special_command_font_save:
    defb $13
    defw save_selected_font_or_font_set
special_command_font_catalogue:
    defb $1A
    defw catalog_selected_font_or_font_set
special_command_file_load:
    defb $14
    defw load_document_transaction
special_command_file_save:
    defb $15
    defw save_document_transaction
special_command_file_catalogue:
    defb $16
    defw catalog_document_transaction
special_command_prepare_loaded_document:
    defb $17
    defw compute_loaded_document_end
special_command_catalogue_with_header_restore:
    defb $18
    defw catalogue_then_restore_document_header
special_command_load_utility_header:
    defb $19
    defw $B3FA  ; load the two-byte utility length header
special_command_load_utility_body:
    defb $1B
    defw $B405
special_command_go_marker_1:
    defb $31
    defw go_to_vertical_marker_1
special_command_go_marker_2:
    defb $32
    defw go_to_vertical_marker_2
special_command_go_marker_3:
    defb $33
    defw go_to_vertical_marker_3
special_command_go_marker_4:
    defb $34
    defw go_to_vertical_marker_4
special_command_set_marker_1:
    defb $21
    defw set_vertical_marker_1
special_command_set_marker_2:
    defb $40
    defw set_vertical_marker_2
special_command_set_marker_3:
    defb $23
    defw set_vertical_marker_3
special_command_set_marker_4:
    defb $24
    defw set_vertical_marker_4


extended_command_table:
extended_command_page_marks:
    defb $C8
    defw toggle_page_marks
extended_command_colours:
    defb $C9
    defw toggle_screen_colours
extended_command_speed:
    defb $CA
    defw toggle_cursor_speed
extended_command_basic:
    defb $CB
    defw return_to_basic
extended_command_switch_tab:
    defb $27
    defw toggle_tab_stop_at_cursor
extended_command_reset_tabs:
    defb $D0
    defw reset_all_tab_stops
extended_command_ramtop:
    defb $CC
    defw edit_ramtop_limit
extended_command_update_ramtop:
    defb $CF
    defw update_ramtop_and_remove_utility
extended_command_edit_header:
    defb $D2
    defw edit_page_header
extended_command_edit_footer:
    defb $D3
    defw edit_page_footer
extended_command_header_to_text_space:
    defb $D4
    defw set_header_to_text_space
extended_command_double_lines:
    defb $D5
    defw set_double_lines_per_page
extended_command_text_to_footer_space:
    defb $D6
    defw set_text_to_footer_space
extended_command_skip:
    defb $D7
    defw set_inter_page_skip
extended_command_first_page:
    defb $D8
    defw set_first_page_number
extended_command_load_utility:
    defb $CD
    defw load_utility
extended_command_run_utility:
    defb $25
    defw run_active_utility
extended_command_picture_edit:
    defb $22
    defw edit_or_insert_illustration
extended_command_picture_delete:
    defb $5F
    defw delete_current_illustration
extended_command_picture_delete_all:
    defb $1C
    defw delete_all_illustrations
extended_command_block_scratch:
    defb $2A
    defw clear_block_selection
extended_command_style_set:
    defb $44
    defw set_style_on_character_and_advance
extended_command_style_take:
    defb $41
    defw take_style_from_character
extended_command_print_start:
    defb $DC
    defw print_continuous_pages
extended_command_print_pages:
    defb $E6
    defw $B102
extended_command_print_block:
    defb $F0
    defw print_selected_block_entry
extended_command_table_terminator:
    defb 0

    defb $61,$B5

test_cursor_inside_illustration:
    ld a,(active_line_layout_flags)            ; inspect transient line-decoration flags
    and $18
    ret
    defb $E8,$FD

  ; Style/Set borrows the ordinary character-entry path, but temporarily disables
  ; Wordwrap and Insert so that exactly one existing cell is restyled and the
  ; cursor advances.  Both editor modes are restored even though the helper calls
  ; pass through the normal line-commit machinery.
set_style_on_character_and_advance:
    ld hl,word_wrap_flag                       ; select Wordwrap state
    ld a,(hl)
    push hl  ; save address and previous mode value
    push af
    ld (hl),$00  ; force overwrite behaviour for this one cell
    ld hl,insert_mode_flag                     ; select insert mode flag
    ld a,(hl)
    push hl
    push af
    ld (hl),$00
    call editor_read_character_and_style_at_cursor  ; preserve the current character in C
    ld a,c  ; feed that same character back through the style-aware writer
    call editor_insert_typed_character_with_wordwrap  ; ordinary typed-character transaction applies current_style_byte
    call textmachine_commit_line  ; advance/redraw through the standard edit path
    pop af
    pop hl
    ld (hl),a  ; restore Insert
    pop af
    pop hl
    ld (hl),a  ; restore Wordwrap
    ret

  ; Style/Take copies the persistent six style bits from the cell under the
  ; cursor.  Transient inverse/highlight and reserved bit 6 never become typing
  ; state.  The shared status updater then redraws both labels and sample glyph.
take_style_from_character:
    call editor_read_character_and_style_at_cursor  ; obtain the cell style in B
    ld a,b
    and $3F  ; retain synthesis, font, underline and superscript fields
    ld (current_style_byte),a                  ; store current style byte

refresh_style_after_file_operation:
    call editor_rebuild_style_status  ; rebuild style labels and the sample glyph
    jp editor_redraw_status_panel

  ; Start and Pages share the same document-range preparation.  Clearing the
  ; selected block before entry prevents stale inverse highlighting from surviving
  ; the modal print job.  The installed printer slot owns stack relocation, page
  ; traversal, abort handling and final channel restoration.
print_continuous_pages:
    call clear_block_selection  ; remove transient block state before full-document printing
    call print_continuous_entry  ; return only after close/stack restoration

finish_print_job_and_return_to_editor:
    call refresh_top_attribute_row  ; restore editor colours overwritten by printer/status activity
    call editor_redraw_status_panel  ; rebuild Cursor/Page/Pageline/Length/Free presentation
    call editor_redraw_position_and_memory_row  ; redraw style and mode status
    jp textmachine_redraw_editor  ; reconstruct the normal viewport after the modal transaction

print_single_sheets:
    call clear_block_selection  ; same full-document range as Start
    call print_single_sheets_entry  ; printer slot pauses after every completed physical page
    jr finish_print_job_and_return_to_editor

update_ramtop_and_remove_utility:
    ld de,$FDE8
    ld hl,$AFFA
    ld (active_utility_entry),hl               ; store active utility
    jp clear_page_parameter_field

  ; Header and footer are persisted as styled 64-cell fields in the fixed 910-byte
  ; TMF header.  The common wrapper edits them without inserting CR terminators or
  ; compacting spaces; `#` remains an ordinary character until print-time expansion.
edit_page_header:
    ld de,page_header_line  ; selected 128-byte character/style field
    ld hl,header_label  ; modal title shown in place of Cursor:

open_selected_page_text_editor:
    jp textmachine_cursor_line_editor  ; borrow the ordinary 64-cell line editor

edit_page_footer:
    ld de,page_footer_line  ; matching fixed footer field
    ld hl,footer_label                         ; select footer label
    jr open_selected_page_text_editor

footer_label:
    defb "Footer",0
header_label:
    defb "Header",0


  ; Print-menu numeric fields are single saved bytes, but the shared decimal
  ; formatter expects HL.  Every visible value is two characters, right aligned.
display_page_format_value:
    ld l,a  ; zero-extend the saved byte
    ld h,$00
    ld c,$0C  ; menu text attribute/format contract
    ld a,$02  ; two decimal columns
    jp format_unsigned_decimal

  ; Reload all five page parameters after menu entry, LOAD or a numeric edit.
  ; Dlines is also doubled into the runtime page length because one physical
  ; Dline contains two 12-dot logical editor lines.
refresh_print_menu_values:
    ld ix,$ACE0  ; H-T Space numeric cell in the menu stream
    ld a,(page_header_to_text_space)  ; blank eight-dot units after the header
    call display_page_format_value                   ; format one saved page parameter into its menu field
    ld ix,$ACEF  ; Dlines numeric cell
    ld a,(page_double_lines)  ; number of 24-dot body bands
    push af  ; retain the saved value for display
    add a a  ; convert Dlines to 12-dot logical lines per page
    ld (logical_lines_per_page),a  ; shared by status fields and Pagemarks
    pop af
    call display_page_format_value                   ; format one saved page parameter into its menu field
    ld ix,$ACFE  ; T-F Space numeric cell
    ld a,(page_text_to_footer_space)  ; blank eight-dot units before the footer
    call display_page_format_value                   ; format one saved page parameter into its menu field
    ld ix,$AD0D  ; Skip numeric cell
    ld a,(page_inter_page_skip)  ; perforation/inter-page feed in eight-dot units
    call display_page_format_value                   ; format one saved page parameter into its menu field
    ld ix,$AD1C  ; 1st page numeric cell
    ld a,(page_first_number)  ; low-byte page number used by # substitution
    jr display_page_format_value

  ; Each setter supplies the persistent byte, its menu destination and the field
  ; identity expected by the common numeric editor.  DE=0 gives the ordinary
  ; byte-sized range; Dlines alone supplies an explicit upper bound of 60.
set_text_to_footer_space:
    ld hl,page_text_to_footer_space            ; select page text to footer space
    ld ix,$ACFE
    ld b,$04
    jr edit_page_format_value

set_inter_page_skip:
    ld hl,page_inter_page_skip                 ; select page inter page skip
    ld ix,$AD0D
    ld b,$05
    jr edit_page_format_value

set_first_page_number:
    ld hl,page_first_number                    ; select page first number
    ld ix,$AD1C
    ld b,$06
    jr edit_page_format_value

set_header_to_text_space:
    ld hl,page_header_to_text_space            ; select page header to text space
    ld b,$02
    ld ix,$ACE0

edit_page_format_value:
    ld de,$0000  ; default byte-field limit contract

open_page_format_numeric_editor:
    ld c,$0C  ; match the print-menu field style
    ld a,$02  ; edit/display two decimal columns
    call edit_numeric_menu_value  ; commit only a valid numeric result
    jr refresh_print_menu_values  ; update derived page length and all displayed fields

set_double_lines_per_page:
    ld hl,page_double_lines  ; Dlines counts 24-dot bands, not logical lines
    ld de,$003C  ; maximum 60 bands = 120 logical lines
    ld b,$03
    ld ix,$ACEF
    call open_page_format_numeric_editor
    ret

edit_ramtop_limit:
    call paint_menu_stream_without_highlight
    ld bc,$0F09
    ld a,$05
    ld hl,$B0BE
    call edit_numeric_field                          ; run the bounded fixed-width decimal editor

validate_and_set_ramtop:
    ld hl,(document_end)                       ; load end of the compact document stream
    and a
    sbc hl,de
    jr nc,report_bad_ramtop
    ld (document_capacity_end),de              ; store document capacity end
    ld hl,(document_capacity_end)              ; load document capacity end
    ld ix,$ADED
    ld a,$05
    call format_unsigned_decimal
    and a
    ret

report_bad_ramtop:
    ld hl,$B252
    call textmachine_show_message
    scf
    ret

load_utility:
    ld de,serialized_document_length           ; select serialized document length
    ld (file_transfer_destination),de          ; store file transfer destination
    ld hl,utility_length_filename_record       ; point HL at utility length filename record
    call request_basic_load
    ld de,(serialized_document_length)         ; load serialized document length
    ld hl,$FDE8
    and a
    sbc hl,de
    ex de,hl
    push de
    call validate_and_set_ramtop
    pop hl
    jp c,refresh_editor_after_file_transaction
    push hl
    ld (file_transfer_destination),hl          ; store file transfer destination
    ld hl,utility_length_filename_record       ; point HL at utility length filename record
    ld de,utility_body_filename_record         ; point DE at utility body filename record
    ld bc,$0007
    ldir                                       ; copy the complete prepared byte span
    pop de
    ld hl,utility_body_filename_record         ; point HL at utility body filename record
    push hl
    call commit_basic_load_request
    pop hl
    ld de,page_parameter_text_field            ; select page parameter text field
    ld bc,$0007
    ldir                                       ; copy the complete prepared byte span
    ld hl,(file_transfer_destination)          ; load file transfer destination
    ld (active_utility_entry),hl               ; store active utility
    jp refresh_editor_after_file_transaction
    defb $B2

run_active_utility:
    ld a,(editor_attribute)                    ; read editor colour attribute
    ld hl,$5800
    ld de,$5801
    ld bc,$02FF
    ld (hl),a
    ldir                                       ; flood the full attribute screen before transferring control to the utility
    ld hl,(active_utility_entry)               ; load active utility
    call jump_to_active_utility
    call read_filtered_menu_key
    jp finish_print_job_and_return_to_editor

jump_to_active_utility:
    jp (hl)
    defb $C1,$01,$03,$54,$65,$78,$74,$20,$74,$6F,$6F,$20,$6C,$6F,$6E,$67
    defb $C1,$02,$05,$42,$61,$64,$20,$52,$61,$6D,$74,$6F,$70,$00

toggle_tab_stop_at_cursor:
    ld a,(current_line_column)                 ; fetch current line column
    ld l,a
    ld h,$00
    ld de,horizontal_tab_ruler                 ; select horizontal tab ruler
    add hl,de
    ld a,(hl)
    cp $A9
    jr z,set_tab_stop_at_cursor
    cp $AA
    ret nz
    dec (hl)
    ret

set_tab_stop_at_cursor:
    inc (hl)
    ret

reset_all_tab_stops:
    ld hl,$BB89
    ld b,$3E

clear_next_tab_stop:
    ld (hl),$A9
    inc hl
    djnz clear_next_tab_stop
    ret

toggle_page_marks:
    ld hl,page_marks_enabled_flag              ; select page marks enabled flag
    ld a,(hl)
    cpl
    ld (hl),a
    jp textmachine_redraw_editor
    defb $FF

toggle_screen_colours:
    ld hl,$B29A
    ld a,(hl)
    cpl
    ld (hl),a
    and a
    ld hl,$0110
    jr z,apply_screen_colour_profile
    ld hl,$0523

apply_screen_colour_profile:
    ld (rom_key_repeat_timing),hl              ; store ROM key repeat timing
    ret

return_to_basic:
    ld sp,(saved_basic_stack)                  ; load saved BASIC stack
    ld hl,$2758
    exx
    ld iy,rom_system_variables                 ; select ROM system variables
    rst $08
    rst $38

toggle_cursor_speed:
    ld hl,editor_attribute                     ; select editor colour attribute
    ld a,(hl)
    cp $38
    ld de,$3038
    ld bc,$4707
    jr nz,apply_cursor_speed_profile
    ld de,$0F07
    ld bc,$7800

apply_cursor_speed_profile:
    ld (hl),e
    inc hl
    ld (hl),d
    ld a,b
    ld (menu_highlight_attribute),a            ; store menu highlight attribute
    ld a,c
    ld (key_feedback_border_colour),a          ; store key feedback border colour
    out ($FE),a

refresh_top_attribute_row:
    ld de,(editor_attribute)                   ; load editor colour attribute
    ld hl,$5800
    ld b,$40

fill_top_attribute_row:
    ld (hl),e
    inc hl
    djnz fill_top_attribute_row
    ret

  ; Historical Pics/Delete all is preserved exactly, including its defect.  The
  ; intended operation was a 512-byte zero fill.  Instead HL starts at table+1,
  ; that byte alone is cleared, and LDIR shifts bytes 1..511 over bytes 0..510.
  ; See the optional maintenance patch; the preservation build must not silently
  ; repair historical behaviour.
delete_all_illustrations:
    ld hl,(illustration_table_pointer)  ; illustration-record table base
    ld d,h  ; DE remains at the first record
    ld e,l
    inc hl  ; source begins one byte later — source of the defect
    ld bc,$01FF  ; copy 511 bytes, not a 512-byte fill
    ld (hl),$00  ; clear only table+1 before shifting the table left
    ldir  ; corrupt record alignment when any record is populated
    ret

  ; Delete acts only when the active decoded line intersects a picture.  The
  ; classifier has already published that record in active_illustration_record_pointer;
  ; zeroing its selector releases the complete 16-byte slot without erasing the
  ; remaining fields, which are ignored while selector zero marks it unused.
delete_current_illustration:
    call test_cursor_inside_illustration  ; Z means no picture on the cursor line
    ret z
    ld hl,(active_illustration_record_pointer)  ; matching 16-byte record
    ld (hl),$00  ; selector zero invalidates the slot
    jp textmachine_redraw_editor  ; rebuild viewport classifications and picture rectangles

  ; Allocate the first unused record from the fixed 32-entry table.  New slots
  ; receive a blank ten-character base field; a full table reports the dedicated
  ; error and leaves every existing record unchanged.
find_free_illustration_record:
    ld ix,$AEC0  ; status/prompt stream used while adding a picture
    call textmachine_initialise_display  ; publish the operation message
    ld ix,(illustration_table_pointer)  ; first record
    ld b,$20  ; maximum 32 illustrations

scan_for_free_illustration_record:
    ld a,(ix+0)  ; selector zero means unused
    and a
    jr z,prepare_new_illustration_record
    ld de,$0010  ; fixed record stride
    add ix,de
    djnz scan_for_free_illustration_record
    ld hl,no_illustration_record_message       ; point HL at no illustration record message
    jp textmachine_show_message  ; report full table and return through common message path

prepare_new_illustration_record:
    push ix
    pop hl  ; HL = record base
    ld de,$0006  ; base name begins after geometry fields
    add hl,de
    ld b,$0A  ; ten display/edit bytes are retained in the TMF record

clear_illustration_base_name:
    ld (hl),$20  ; initialise an ordinary space-padded name
    inc hl
    djnz clear_illustration_base_name
    jr edit_illustration_record  ; continue with the newly allocated IX record

no_illustration_record_message:
    defb $C1,$01,$00,$4E,$6F,$20,$62,$75,$66,$66,$65,$72,$20,$66,$6F,$72
    defb $20,$70,$69,$63,$73,$2E,$20,$21,$00

  ; Pics/Edit is an update-or-insert transaction.  A record already intersecting
  ; the cursor line is reused; otherwise the allocator supplies a fresh slot.
edit_or_insert_illustration:
    call test_cursor_inside_illustration
    jr z,find_free_illustration_record  ; no active record: allocate one
    ld ix,$AEB3  ; status/prompt stream for editing an existing picture
    call textmachine_initialise_display
    ld ix,(active_illustration_record_pointer)  ; classifier-published matching record

  ; Edit the ten-byte base field, ask for one of seven ScreenMachine regions and
  ; materialise its line extent/byte width from illustration_geometry_table.  A
  ; cancelled filename editor leaves the previous record untouched except for any
  ; in-place name edits already made by the shared fixed-width editor.
edit_illustration_record:
    push ix  ; preserve record base across prompt drawing
    ld hl,$AECD  ; filename prompt stream
    call ui_render_text_stream                 ; render the compact message stream
    pop ix
    push ix
    ld de,$0006
    add ix,de  ; IX = ten-byte base-name field
    ld bc,$0002  ; field geometry used by the editor
    ld d,$09  ; final editable column within the ten-byte display field
    call edit_fixed_width_field  ; fixed-width name editor; NZ cancels region selection
    pop ix  ; restore record base
    ret nz
    ld a,$09  ; picture-region menu descriptor index
    push ix  ; selector UI may use IX
    call run_modal_selector  ; returns region selector 1..7 in A
    pop ix
    ld (ix+0),a  ; activate record with selected region
    ld de,illustration_geometry_table          ; point DE at illustration geometry table
    call lookup_word_pair_by_index  ; DE = {last-line offset, width} for selector
    ld (ix+3),e  ; inclusive vertical extent: 15 or 7
    ld (ix+5),d  ; width: 32 or 16 screen bytes/text columns
    call store_illustration_geometry  ; capture cursor line/column with right-edge clamping
    jp textmachine_redraw_editor  ; redraw picture reservation in the editor

  ; Two bytes per selector.  Selector 1 is full height/width; selectors 2 and 3
  ; are 32-byte halves; selectors 4..7 are 16-byte quarters.  Entry zero is a
  ; sentinel so the selector can be used directly as the lookup index.
illustration_geometry_table:
    defb $00,$00,$0F,$20,$07,$20,$07,$20,$07,$10,$07,$10,$07,$10,$07,$10  ; {last-line offset,width}
    defb $DD,$2A,$7D,$91  ; preserved fall-through instruction loading the matching record

  ; Store the picture's upper-left document coordinate.  The horizontal position
  ; is clamped to 64-width, ensuring even a picture inserted near the right edge
  ; remains wholly inside the 64-column logical line.
store_illustration_geometry:
    ld a,(current_line_column)  ; requested cursor column
    ld b,a  ; preserve it for the non-clamped case
    add a (ix+5)  ; requested right edge (exclusive)
    cp $41  ; values 0..64 fit
    ld a,b  ; default to cursor column
    jr c,store_illustration_position
    ld a,$40
    sub (ix+5)  ; right-align the selected 16/32-column region

store_illustration_position:
    ld (ix+4),a  ; left text column
    ld hl,(document_cursor)  ; zero-based document line under the cursor
    ld (ix+1),ixl  ; start line low byte
    ld (ix+2),ixh  ; start line high byte
    ret

  ; Rebuild the active-line/view presentation after BASIC has temporarily owned
  ; the screen.  File commands share this return even when SAVE or CAT was cancelled.
refresh_editor_after_file_transaction:
    call textmachine_redraw_editor  ; redraw document and status state
    jp editor_redraw_status_panel  ; restore the ordinary editor view

  ; SAVE first snapshots the live markers and length fields into the resident TMF
  ; image.  prepare_document_transfer_metadata returns HL=TMF filename record,
  ; DE=$BB80 and BC=the exact bytes ending at document_end.  request_basic_save
  ; either yields to BASIC line 200 or returns immediately on cancel; both paths
  ; then fall through the resident-integrity check and editor redraw.
save_document_transaction:
    call prepare_document_transfer_metadata  ; stage header fields and transfer descriptor
    call request_basic_save  ; publish n$, s, l and o=200 when accepted

verify_file_transaction_and_refresh:
    call validate_resident_integrity  ; detect corruption in immutable framework bytes
    jp nz,basic_layout_error  ; enter the established BASIC error path
    jr refresh_editor_after_file_transaction  ; redraw after the file dialogue/ROM screen

  ; CAT uses the document's filename record but no CODE transfer.  Staging the TMF
  ; header here keeps the resident snapshot coherent if a later SAVE follows; the
  ; catalogue bridge itself publishes only n$ and o=300.
catalog_document_transaction:
    call prepare_document_transfer_metadata  ; refresh markers, file length and saved line index
    call request_basic_catalog  ; submit specific/wildcard catalogue request
    jr verify_file_transaction_and_refresh  ; verify and restore the editor screen

  ; Document LOAD is deliberately destructive before BASIC is entered, matching
  ; the manual's warning: the old stream becomes one empty line and all cursor,
  ; viewport and block coordinates are reset.  The freshly staged header supplies
  ; the TMF filename record and destination $BB80; BASIC line 100 then overwrites
  ; that contiguous arena.  A failed external LOAD therefore cannot restore the
  ; former document.
load_document_transaction:
    ld hl,(document_start)  ; compact stream base
    ld (viewport_line_pointer),hl  ; viewport points at the new empty line
    ld (hl),$0D  ; serialize that empty line immediately
    inc hl  ; one byte beyond the truncated stream
    ld (document_end),hl  ; document_end for the empty document
    ld hl,$0000  ; line zero, column zero
    ld (last_document_line_index),hl  ; last logical line index
    ld (viewport_document_start),hl  ; viewport starts at document line zero
    ld (document_cursor),hl  ; cursor starts at document line zero
    call reset_block_boundaries  ; discard any Block selection
    call prepare_document_transfer_metadata  ; snapshot empty state and select TMF record
    call request_basic_load  ; BASIC LOAD CODE into the serialized TMF arena
    ld hl,(tmf_total_file_length)  ; total byte count read from the loaded header

  ; The stored total includes the 910-byte header.  Subtracting $038E leaves the
  ; compact-stream size; adding document_start reconstructs the first free byte.
  ; The saved line index is restored independently.  If the loaded stream reaches
  ; the current Ramtop, the editor removes any utility and raises the historical
  ; Text-too-long/Bad-Ramtop path rather than allowing an overwrite.
compute_loaded_document_end:
    ld de,$038E  ; TMF header size
    and a
    sbc hl,de  ; compact stream byte count
    ld de,(document_start)  ; fixed in-memory document start
    add hl,de  ; reconstructed document_end
    push hl  ; preserve it across line-index restoration
    ld (document_end),hl  ; install the new end pointer
    ld hl,(tmf_saved_document_position)  ; saved last logical line index
    ld (last_document_line_index),hl  ; restore navigation/page-count bound
    pop hl  ; loaded document_end
    ld de,(document_capacity_end)  ; current capacity/Ramtop boundary
    and a
    sbc hl,de  ; negative means the stream fits below Ramtop
    jr c,finish_loaded_document_transaction
    call update_ramtop_and_remove_utility  ; remove utility and restore maximum Ramtop
    call report_bad_ramtop  ; report the historical overrun condition

  ; Only the first eight header bytes have a separate live copy.  Restore the four
  ; vertical markers, then rebuild all derived screen/menu state from the header.
finish_loaded_document_transaction:
    ld hl,vertical_text_markers  ; persistent Set #1..#4 snapshot
    ld de,vertical_marker_1  ; live marker table used by navigation
    ld bc,$0008  ; four words
    ldir                                       ; copy the complete prepared byte span
    call refresh_editor_after_file_transaction  ; decode/redraw the loaded document
    call validate_resident_integrity  ; verify the immutable resident framework
    jp z,refresh_print_menu_values  ; refresh page-format values on success
    jp basic_layout_error  ; otherwise enter the BASIC layout/error path

  ; Cold-start presentation. The installed image already contains the default
  ; document, ruler, page settings and filename objects; startup only redraws them.
startup_banner_and_key_delay:
    call refresh_editor_after_file_transaction
    call editor_refresh_active_line_cursor_and_markers
    call editor_copy_active_line_to_viewport         ; publish the active cells before repainting the editor layer
    ld ix,about_panel_descriptor               ; select about panel descriptor
    call ui_draw_panel                         ; draw the panel frame and contents
    ld hl,$8686
    call ui_render_text_stream                 ; render the compact message stream
    ei
    ld b,$00

startup_wait_frame:
    halt

  ; Wait for any key or for B frames. With B=0 the DJNZ loop lasts 256 frames;
  ; a key exits through the ordinary uppercase-key reader at the first vector stub.
poll_startup_key_or_timeout:
    in a,($FE)
    or $E0
    inc a
    jp nz,error_handler_vectors
    djnz startup_wait_frame

finish_startup_wait:
    ret

validate_resident_integrity:
    ld hl,$865F
    ld bc,$002B
    add hl,bc
    ld b,$2D
    ld a,(hl)

xor_resident_integrity_bytes:
    inc hl
    xor (hl)
    djnz xor_resident_integrity_bytes
    cp $49
    ret
    defb $00,$18,$CF

  ; Preserved secondary file continuation reached by a special-command vector.  It
  ; catalogues through the normal TMF path, invokes the generic prepared-LOAD entry
  ; and then rejoins the latter half of document restoration at the historical
  ; overlapping operand byte.  The synthetic entry is real and remains untouched;
  ; its broader user-facing role is not proved by the active D80 menu routes.
catalogue_then_restore_document_header:
    call catalog_document_transaction  ; normal document CAT transaction
    call prepare_load  ; prepared LOAD using current transfer state
    ld hl,(document_transfer_base)  ; historical document-base word
    call synthetic_loaded_document_capacity_continuation  ; consumes the CALL return as the historical synthetic HL value
    ld hl,vertical_text_markers  ; restore live vertical markers afterward
    ld de,vertical_marker_1                    ; select live vertical-marker array
    ld bc,$0008
    ldir                                       ; copy the complete prepared byte span
    jp refresh_print_menu_values  ; refresh page-format presentation

  ; Convert the Font 1..4 / All fonts selector into a filename object, resident
  ; destination and exact transfer length used by LOAD, SAVE and CAT.
select_font_transfer_range:
    ld a,$08
    call run_modal_selector
    cp $04
    jr z,select_all_fonts_transfer
    ld hl,$938F
    ld de,$000E
    inc a
    ld b,a

advance_to_selected_font_template:
    add hl,de
    djnz advance_to_selected_font_template
    push hl
    ld hl,$5800
    ld de,$0600
    ld b,a

advance_to_selected_font_storage:
    add hl,de
    djnz advance_to_selected_font_storage
    ex de,hl
    pop hl
    ld bc,$0600
    ret

select_all_fonts_transfer:
    ld hl,all_fonts_filename_record            ; point HL at all fonts filename record
    ld bc,$1800
    ld de,$5E00
    ret

load_selected_font_or_font_set:
    call select_font_transfer_range                  ; derive the filename, destination and length for the chosen font scope
    call request_load
    jp refresh_style_after_file_operation

save_selected_font_or_font_set:
    call select_font_transfer_range                  ; derive the filename, destination and length for the chosen font scope
    call request_save
    jp refresh_style_after_file_operation

catalog_selected_font_or_font_set:
    call select_font_transfer_range                  ; derive the filename, destination and length for the chosen font scope
    call request_catalog
    jp refresh_style_after_file_operation

set_reform_first_line_spaces:
    ld bc,$1009
    ld hl,reform_first_line_spaces             ; point HL at reform first line spaces
    ld ix,$AB78

edit_reform_numeric_value:
    ld a,$01
    ld de,$0000
    jp edit_numeric_menu_value

set_reform_trailing_blank_lines:
    ld bc,$1108
    ld hl,reform_trailing_blank_lines          ; point HL at reform trailing blank lines
    ld ix,$AB82
    jr edit_reform_numeric_value

set_vertical_marker_1:
    ld hl,(document_cursor)                    ; load active document-line pointer
    ld (vertical_marker_1),hl                  ; store live vertical-marker array
    ret

set_vertical_marker_2:
    ld hl,(document_cursor)                    ; load active document-line pointer
    ld (vertical_marker_2),hl                  ; store vertical marker 2
    ret

set_vertical_marker_3:
    ld hl,(document_cursor)                    ; load active document-line pointer
    ld (vertical_marker_3),hl                  ; store vertical marker 3
    ret

set_vertical_marker_4:
    ld hl,(document_cursor)                    ; load active document-line pointer
    ld (vertical_marker_4),hl                  ; store vertical marker 4
    ret

go_to_vertical_marker_1:
    ld hl,(vertical_marker_1)                  ; load live vertical-marker array

go_to_selected_vertical_marker:
    ex de,hl
    jp textmachine_move_viewport_to_line

go_to_vertical_marker_2:
    ld hl,(vertical_marker_2)                  ; load vertical marker 2
    jr go_to_selected_vertical_marker

go_to_vertical_marker_3:
    ld hl,(vertical_marker_3)                  ; load vertical marker 3
    jr go_to_selected_vertical_marker

go_to_vertical_marker_4:
    ld hl,(vertical_marker_4)                  ; load vertical marker 4
    jr go_to_selected_vertical_marker

  ; Route one published command through two deliberately different namespaces.
  ; Tagged records handle non-ASCII/menu-only codes first. If none matches, scan
  ; the 34 direct key bytes in lockstep with the application JP-vector table.
  ; command_handled_flag is the single result consumed by the outer UI restorer.
dispatch_command_key:
    push af  ; preserve the command while initializing dispatch state
    ld a,$01  ; optimistically mark the command handled
    ld (command_handled_flag),a                ; publish command handled flag
    pop af
    ld hl,special_command_table  ; tagged tables begin with special commands
    push af
    call dispatch_tagged_table  ; shared tagged-table scanner executes a matching handler
    pop af
    ex af,af'
    ld a,(command_handled_flag)  ; a tagged miss clears the shared handled flag
    and a
    ret nz
    ld a,$01  ; restart optimistic state for the direct-key pass
    ld (command_handled_flag),a                ; publish command handled flag
    ex af,af'
    ld de,direct_command_key_list  ; DE walks 34 command bytes; HL walks 34 JP vectors
    ld hl,textmachine_initialise_display  ; start one vector before the first direct candidate
    ld b,a  ; retain the requested command while A scans the list

scan_direct_command_key:
    ld a,(de)
    inc de
    inc hl  ; advance one fixed three-byte JP vector
    inc hl
    inc hl
    and a  ; zero terminates the direct-key namespace
    jr z,mark_command_unhandled
    cp b
    jr nz,scan_direct_command_key
    jp (hl)  ; tail-dispatch through the selected JP-vector entry

mark_command_unhandled:
    xor a  ; no tagged or direct binding matched
    ld (command_handled_flag),a                ; publish command handled flag
    ret

  ; Render the active compact menu stream with the current row highlighted. Edit
  ; index zero intentionally has no submenu, so it returns without painting one.
render_current_submenu_selection:
    ld a,(current_top_menu_index)  ; Edit slot zero intentionally owns no submenu
    and a
    ret z

render_submenu_selection_index:
    ld a,(current_submenu_selection)  ; highlight the persistent zero-based submenu row

render_menu_stream_with_selection:
    ld hl,(active_compact_stream_pointer)  ; read the framework active compact-stream pointer
    ld ixh,a  ; IXH is the compact renderer's selected-row parameter
    jp ui_render_text_stream

  ; Repaint the active menu text without a selected row. The renderer's sentinel
  ; index $64 suppresses highlighting while preserving every caller register.
paint_menu_stream_without_highlight:
    push af  ; preserve caller state while suppressing row highlighting
    push bc
    push de
    push hl
    push ix
    ld a,$64  ; $64 is outside every menu and therefore selects nothing
    call render_menu_stream_with_selection
    pop ix
    pop hl
    pop de
    pop bc
    pop af
    ret

  ; Advance the submenu row and wrap exactly at the item count published by the
  ; compact-stream renderer in $862E.
advance_submenu_selection:
    inc (hl)  ; advance the persistent submenu row
    ld a,(compact_stream_item_count)  ; item count was published while the compact stream was parsed
    cp (hl)
    ret nz
    ld (hl),$00  ; wrap the row after the final item
    ret

  ; Move to the previous submenu row. Underflow from zero becomes count-1, so the
  ; selector is cyclic in both directions.
retreat_submenu_selection:
    dec (hl)  ; decrement first so zero underflows to $FF
    ld a,(hl)
    inc a  ; only $FF becomes zero after increment
    ret nz
    ld a,(compact_stream_item_count)  ; wrap underflow to the final valid row
    dec a
    ld (hl),a
    ret

  ; Apply the documented O/M navigation keys to the packed submenu state; every
  ; other key leaves the row unchanged for later command dispatch.
update_submenu_row_from_om_key:
    ld hl,current_submenu_selection  ; operate directly on current_submenu_selection
    ld a,(error_message_prefix)  ; use the normalized/published key
    cp $4F  ; O moves upward
    jr z,retreat_submenu_selection
    cp $4D  ; M moves downward
    jr z,advance_submenu_selection
    ret

  ; Fetch one little-endian word pair from a selector-indexed table.
lookup_word_pair_by_index:
    ld l,a  ; promote the byte index to a word
    ld h,$00
    add hl,hl  ; two bytes per table word
    add hl,de  ; HL addresses the selected little-endian pointer

read_next_word_from_table:
    ld e,(hl)  ; read the selected pointer into DE
    inc hl
    ld d,(hl)
    inc hl
    ret

  ; Close any previous panel state, reset the submenu row, and open the top menu
  ; currently named by current_top_menu_index.
reset_submenu_and_open_top_menu:
    call textmachine_redraw_editor  ; discard transient panel state before opening a menu
    xor a  ; new menus always begin at row zero
    ld (current_submenu_selection),a           ; store current submenu selection

open_selected_top_menu:
    ld a,(current_top_menu_index)  ; Edit slot zero needs no panel or command list
    and a
    ret z

  ; Materialize one data-driven menu. Install its positional command list, fetch
  ; the paired panel/text-stream descriptor, ask the application panel service to
  ; publish the stream, then render row zero as the initial selection.
select_active_menu:
    ld de,menu_key_list_pointer_table  ; first table selects the positional command-byte list
    call lookup_word_pair_by_index
    ld (current_menu_key_list_pointer),de  ; publish that list for ENTER translation
    add a a  ; four-byte descriptor index = menu index × 4
    ld de,menu_descriptor_table  ; second table contains panel/text-stream word pairs
    call lookup_word_pair_by_index
    push de  ; IX receives the framework panel descriptor
    pop ix
    call read_next_word_from_table  ; the adjacent word is the compact text stream
    ex de,hl
    call textmachine_clear_display  ; open the panel and publish its stream/count state
    jp render_current_submenu_selection  ; finish by drawing row zero as selected

  ; Run the Font or ScreenMachine-region chooser without disturbing its caller.
  ; The top/submenu bytes are saved together as one word, alongside the framework
  ; stream pointer and positional-key pointer. O/M cycles until ENTER; A returns
  ; the chosen zero-based row after the complete outer menu state is restored.
run_modal_selector:
    ld hl,(current_top_menu_index)  ; save top and submenu bytes together
    push hl
    ld hl,(active_compact_stream_pointer)  ; save the outer compact-stream pointer
    push hl
    ld hl,(current_menu_key_list_pointer)  ; save the outer positional-key list
    push hl
    call select_active_menu  ; A selects descriptor 8 or 9 for the temporary chooser
    xor a  ; modal selection begins at its first row
    ld (current_submenu_selection),a           ; store current submenu selection

run_modal_selector_loop:
    call render_submenu_selection_index  ; render the current modal row
    call read_filtered_menu_key  ; read a normalized selector key
    call update_submenu_row_from_om_key  ; only O/M alter the row
    ld a,(error_message_prefix)                ; read error message prefix
    cp $0D  ; ENTER accepts; every other key repeats the selector
    jr nz,run_modal_selector_loop
    ld a,(current_submenu_selection)  ; return the chosen zero-based row in A
    pop hl  ; restore positional command-list state
    ld (current_menu_key_list_pointer),hl      ; store the updated current menu key list pointer
    pop hl  ; restore the outer compact stream
    ld (active_compact_stream_pointer),hl      ; store the updated active compact stream pointer
    pop hl  ; restore packed top/submenu selection
    ld (current_top_menu_index),hl             ; store the updated current top menu index
    ret

numeric_menu_work_value:
    defw 2

  ; Edit a numeric value embedded in a menu stream. The current byte is copied to
  ; a two-byte work field, the menu is repainted without selection, and the shared
  ; numeric editor applies the caller's bounds before both state and visible digits
  ; are updated. A zero editor result retains the caller-supplied fallback value.
edit_numeric_menu_value:
    push af  ; preserve the caller's editor-width parameter
    xor a  ; clear the high byte of the temporary numeric field
    ld (numeric_menu_work_value+1),a
    ld a,(hl)  ; seed the low byte from the persistent menu value
    ld (numeric_menu_work_value),a             ; store numeric menu work value
    pop af
    call paint_menu_stream_without_highlight  ; remove selection highlighting while editing digits
    push af
    push de
    push hl
    push ix
    ld hl,numeric_menu_work_value  ; the shared numeric editor works on the two-byte field
    call edit_numeric_field                          ; run the bounded fixed-width decimal editor
    pop ix
    pop hl
    pop bc  ; recover the caller's fallback value
    ld a,d
    or e
    jr nz,commit_numeric_value_and_refresh_text  ; a nonzero editor result is the accepted value
    ld d,b
    ld e,c

commit_numeric_value_and_refresh_text:
    ld (hl),e  ; commit the resulting low byte to persistent state
    pop af
    push hl
    push de
    ex de,hl  ; format the value back into the menu's text field
    call format_unsigned_decimal
    pop de
    pop hl
    ret
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
