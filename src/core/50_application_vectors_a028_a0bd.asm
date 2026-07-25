  ; TextMachine 3.0D — application service vector table
  ; Address range: $A028-$A0BD (50 absolute JP entries)
  ; Stable semantic names are used only where the caller contract is proven.

org $A028

textmachine_start:
    jp textmachine_normal_start
textmachine_show_message:
    jp show_message_and_return_to_editor       ; public ABI entry: show the modal message and resume editing
textmachine_clear_display:
    jp clear_editor_display                    ; public ABI entry: clear editor display
textmachine_initialise_display:
    jp initialise_editor_display               ; public ABI entry: rebuild the editor frame before showing the message
textmachine_go_twelve_lines_down:
    jp move_viewport_twelve_lines_down         ; public ABI entry: move viewport twelve lines down
textmachine_go_twelve_lines_up:
    jp move_viewport_twelve_lines_up           ; public ABI entry: move viewport twelve lines up
textmachine_go_to_last_line:
    jp go_to_last_line
textmachine_go_to_first_line:
    jp go_to_first_line
textmachine_set_block_begin:
    jp set_block_begin
textmachine_set_block_end:
    jp set_block_end
textmachine_select_current_paragraph:
    jp select_current_paragraph_as_block       ; public ABI entry: select current paragraph as block
textmachine_delete_block:
    jp delete_block
textmachine_copy_block_after_cursor:
    jp copy_block_after_cursor                 ; public ABI entry: copy block after cursor
textmachine_justify_block:
    jp configure_block_justify
textmachine_apply_style:
    jp apply_style_to_selected_span_and_redraw ; public ABI entry: apply style to selected span and redraw
textmachine_set_block_style:
    jp configure_block_set_style
textmachine_reform_block:
    jp reform_selected_block
textmachine_replace_match:
    jp replace_current_match                   ; public ABI entry: replace current match
textmachine_centre_block:
    jp configure_block_centre
textmachine_unjustify_block:
    jp configure_block_unjustify
textmachine_shift_block_left:
    jp configure_block_shift_left
textmachine_shift_block_right:
    jp configure_block_shift_right
textmachine_find:
    jp configure_find_and_replace
textmachine_find_next:
    jp find_next_from_cursor                   ; public ABI entry: find next from cursor
textmachine_prompt_go_to_line:
    jp prompt_and_go_to_line
textmachine_centre_line:
    jp centre_current_line                     ; public ABI entry: centre current line
textmachine_unjustify_line:
    jp unjustify_current_line
textmachine_justify_line:
    jp justify_current_line                    ; public ABI entry: justify current line
textmachine_toggle_underline:
    jp toggle_underline_style                  ; public ABI entry: toggle underline style
textmachine_toggle_bold:
    jp toggle_bold_style                       ; public ABI entry: toggle bold style
textmachine_toggle_italic:
    jp toggle_italic_style                     ; public ABI entry: toggle italic style
textmachine_toggle_superscript:
    jp toggle_superscript_style                ; public ABI entry: toggle superscript style
textmachine_previous_font:
    jp select_previous_font                    ; public ABI entry: select previous font
textmachine_next_font:
    jp select_next_font                        ; public ABI entry: select next font
textmachine_toggle_video:
    jp toggle_video_mode                       ; public ABI entry: toggle video mode
textmachine_set_left_margin:
    jp set_left_margin_from_cursor
textmachine_set_right_margin:
    jp set_right_margin_from_cursor
textmachine_toggle_word_wrap:
    jp toggle_word_wrap                        ; public ABI entry: toggle word wrap
textmachine_cursor_line_editor:
    jp open_cursor_line_editor                 ; public ABI entry: open cursor line editor
textmachine_commit_line:
    jp commit_line_and_redraw                  ; public ABI entry: commit line and redraw
textmachine_validate_block:
    jp validate_defined_block                  ; public ABI entry: validate defined block
textmachine_resolve_block_start:
    jp resolve_block_start_pointer             ; public ABI entry: resolve block start pointer
textmachine_compare_positions:
    jp compare_hl_de_preserving_hl             ; public ABI entry: compare HL DE preserving HL
textmachine_redraw_editor:
    jp redraw_editor_after_command             ; public ABI entry: return to the editor with transient state rebuilt
textmachine_commit_viewport:
    jp commit_viewport_position_and_redraw     ; public ABI entry: commit viewport position and redraw
textmachine_move_viewport_to_line:
    jp move_viewport_to_line_and_redraw        ; public ABI entry: move viewport to line and redraw
textmachine_clamp_position:
    jp clamp_position_to_document_length
textmachine_find_line:
    jp find_line_pointer_by_index              ; public ABI entry: find line pointer by index
textmachine_resolve_block:
    jp resolve_block_line_pointers             ; public ABI entry: resolve block line pointers
textmachine_compute_negative_block_delta:
    jp compute_negative_block_line_delta
