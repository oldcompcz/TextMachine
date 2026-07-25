; TextMachine 3.0D — Font Editor utility
; Address range: $EE48-$FDE7 (4000 bytes)
; The two-byte UTH companion gives length $0FA0, so the UTL loads and runs at $EE48.
; The operation jump table is matched to the manual's glyph transformations by code behaviour.
; Four resident fonts occupy $5E00, $6400, $6A00 and $7000; each is $0600 bytes.
; Only entry-reachable instructions are promoted to mnemonics; all other
; bytes remain explicit data, so the source remains byte exact.

org $EE48


rom_pixel_address equ $22B0

panel_bitmap_address_bias equ $F800
selector_glyph_limit_operand equ $F5A3
selector_column_limit_operand equ $F5E5


; Utility entry. TextMachine loads the 4,000-byte UTL at $EE48 and calls
; this fixed vector; the utility owns the screen but edits TextMachine's
; four resident font slots in place.

font_editor_utility_entry:
    jp font_editor_main

; A 32 x 24-byte logical screen-cell shadow. Panel construction and
; hit testing use this compact map instead of repeatedly decoding the
; Spectrum bitmap. The utility clears all 768 cells on entry.

screen_cell_shadow:
    defb $14,$15,$16,$17,$18,$19,$1A,$1B,$00,$00,$0F,$0F,$00,$00,$00,$80
    defb $81,$82,$83,$84,$85,$86,$87,$88,$89,$8A,$8B,$8C,$8D,$8E,$8F,$00
    defb $1C,$1D,$1E,$1F,$20,$21,$22,$23,$00,$00,$0F,$0F,$00,$00,$00,$80
    defb $81,$82,$83,$84,$85,$86,$87,$88,$89,$8A,$8B,$8C,$8D,$8E,$8F,$00
    defb $24,$25,$26,$27,$28,$29,$2A,$2B,$00,$00,$00,$00,$00,$00,$00,$90
    defb $91,$92,$93,$94,$95,$96,$97,$98,$99,$9A,$9B,$9C,$9D,$9E,$9F,$00
    defb $2C,$2D,$2E,$2F,$30,$31,$32,$33,$00,$00,$00,$00,$00,$00,$00,$90
    defb $91,$92,$93,$94,$95,$96,$97,$98,$99,$9A,$9B,$9C,$9D,$9E,$9F,$00
    defb $34,$35,$36,$37,$38,$39,$3A,$3B,$00,$00,$00,$00,$00,$00,$00,$A0
    defb $A1,$A2,$A3,$A4,$A5,$A6,$A7,$A8,$A9,$AA,$AB,$AC,$AD,$AE,$AF,$00
    defb $3C,$3D,$3E,$3F,$40,$41,$42,$43,$00,$00,$00,$00,$00,$00,$00,$A0
    defb $A1,$A2,$A3,$A4,$A5,$A6,$A7,$A8,$A9,$AA,$AB,$AC,$AD,$AE,$AF,$00
    defb $44,$45,$46,$47,$48,$49,$4A,$4B,$00,$00,$00,$00,$00,$00,$00,$B0
    defb $B1,$B2,$B3,$B4,$B5,$B6,$B7,$B8,$B9,$BA,$BB,$BC,$BD,$BE,$BF,$00
    defb $4C,$4D,$4E,$4F,$50,$51,$52,$53,$00,$00,$00,$00,$00,$00,$00,$B0
    defb $B1,$B2,$B3,$B4,$B5,$B6,$B7,$B8,$B9,$BA,$BB,$BC,$BD,$BE,$BF,$00
    defb $54,$55,$56,$57,$58,$59,$5A,$5B,$00,$00,$00,$00,$00,$00,$00,$C0
    defb $C1,$C2,$C3,$C4,$C5,$C6,$C7,$C8,$C9,$CA,$CB,$CC,$CD,$CE,$CF,$00
    defb $5C,$5D,$5E,$5F,$60,$61,$62,$63,$00,$00,$00,$00,$00,$00,$00,$C0
    defb $C1,$C2,$C3,$C4,$C5,$C6,$C7,$C8,$C9,$CA,$CB,$CC,$CD,$CE,$CF,$00
    defb $64,$65,$66,$67,$68,$69,$6A,$6B,$00,$00,$10,$10,$00,$00,$00,$D0
    defb $D1,$D2,$D3,$D4,$D5,$D6,$D7,$D8,$D9,$DA,$DB,$DC,$DD,$DE,$DF,$00
    defb $6C,$6D,$6E,$6F,$70,$71,$72,$73,$00,$00,$10,$10,$00,$00,$00,$D0
    defb $D1,$D2,$D3,$D4,$D5,$D6,$D7,$D8,$D9,$DA,$DB,$DC,$DD,$DE,$DF,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$E0
    defb $E1,$E2,$E3,$E4,$E5,$E6,$E7,$E8,$E9,$EA,$EB,$EC,$ED,$EE,$EF,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$E0
    defb $E1,$E2,$E3,$E4,$E5,$E6,$E7,$E8,$E9,$EA,$EB,$EC,$ED,$EE,$EF,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$F0
    defb $F1,$F2,$F3,$F4,$F5,$F6,$F7,$F8,$F9,$FA,$FB,$FC,$FD,$FE,$FF,$00
    defb $01,$01,$02,$02,$03,$03,$04,$04,$00,$00,$00,$00,$00,$00,$00,$F0
    defb $F1,$F2,$F3,$F4,$F5,$F6,$F7,$F8,$F9,$FA,$FB,$FC,$FD,$FE,$FF,$00
    defb $01,$01,$02,$02,$03,$03,$04,$04,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $05,$05,$06,$06,$07,$07,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $05,$05,$06,$06,$07,$07,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $08,$08,$09,$09,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$0B,$0B,$0C,$0C,$0D,$0D,$0E,$0E,$00,$00,$00,$00,$00
    defb $08,$08,$09,$09,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$0B,$0B,$0C,$0C,$0D,$0D,$0E,$0E,$00,$00,$00,$00,$00
    defb $0A,$0A,$00,$00,$12,$12,$11,$11,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $0A,$0A,$00,$00,$12,$12,$11,$11,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

; Panel renderer state followed by a private sixteen-entry write queue.
; The queue stores destination/value pairs by temporarily switching SP
; under DI, then commits them in one bounded pass. This is a deliberate
; stack-as-data-structure technique, not the utility call stack.

panel_renderer_state:
    defb $C8,$04

panel_cursor_repeat_initial_delay:
    defb $01

panel_cursor_motion_state:
    defb $00,$36,$00,$B4,$20,$00,$FF

defined_control_key_characters:
    defb $4F,$50,$41,$51,$4D,$4E

panel_glyph_source_pointer:
    defb $00,$3C

panel_bitmap_destination_pointer:
    defb $D1,$50

compact_stream_mode:
    defb $00

deferred_panel_write_stack:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

deferred_panel_write_stack_top:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00

deferred_panel_stack_pointer:
    defb $A0,$F1

saved_machine_stack_pointer:
    defb $F2,$FF

; Queue one panel-byte update on the private stack. The live machine SP
; is saved, interrupts are disabled only across the SP exchange, and the
; new private-stack cursor is retained for the next queued write.

queue_panel_byte_write:
    ld (saved_machine_stack_pointer),sp    ; preserve the live machine stack before borrowing SP for panel data
    di
    ld sp,(deferred_panel_stack_pointer)   ; resume pushing at the private write-stack cursor
    push hl                                ; queue destination first, then the byte value in AF
    ld a,(hl)
    push af
    ld (deferred_panel_stack_pointer),sp   ; publish the lower private-stack cursor after one record
    ld sp,(saved_machine_stack_pointer)        ; load machine stack saved before entering the utility
    ei
    ret

; Commit exactly sixteen queued panel writes. The batch size matches the
; 64-byte private stack: each record contains a value and destination
; word arranged so POP AF / POP HL can perform the store directly.

commit_queued_panel_byte_writes:
    ld (saved_machine_stack_pointer),sp        ; store the updated machine stack saved before entering the utility
    ld b,$10
    di
    ld sp,deferred_panel_write_stack       ; read sixteen queued records from the bottom of the private stack

commit_next_queued_panel_write:
    pop af
    pop hl
    ld (hl),a                              ; commit the queued byte to its saved destination
    djnz commit_next_queued_panel_write
    ld sp,(saved_machine_stack_pointer)        ; load machine stack saved before entering the utility
    ei
    ret

reset_panel_write_queue:
    ld bc,$003F
    ld hl,deferred_panel_write_stack_top   ; reset the private queue cursor to its top entry
    ld (deferred_panel_stack_pointer),hl       ; store the updated private deferred-write stack pointer
    ld hl,deferred_panel_write_stack           ; select deferred panel write stack
    ld d,h
    ld e,l
    inc de
    ld (hl),$00                            ; clear all sixteen four-byte write records
    ldir                                       ; propagate the zero across the complete deferred-write queue
    ret

advance_panel_bitmap_scanline:
    inc h
    ld a,h
    and $07
    ret nz
    ld a,h
    sub $08
    ld h,a
    ld a,l
    add a $20
    ld l,a
    ret nc
    ld a,h
    add a $08
    ld h,a
    and $18
    cp $18
    ret nz
    ld h,$00
    ret

resolve_panel_bitmap_address:
    ld a,b                                 ; convert panel cell coordinates through the Spectrum ROM address helper
    add a $3D
    ld b,a
    call rom_pixel_address
    ld de,panel_bitmap_address_bias        ; panel drawing uses the private bitmap shadow/work area
    add hl,de
    ret

normalise_cursor_sprite_x_coordinate:
    ld a,c
    sub $03
    jr c,clip_cursor_sprite_at_left_edge
    cp $F9
    jr nc,clip_cursor_sprite_at_right_edge
    ld c,a
    jr resolve_panel_bitmap_address

clip_cursor_sprite_at_left_edge:
    and $07
    push af
    ld c,$00
    call resolve_panel_bitmap_address                ; map the fixed-point cursor to its Spectrum bitmap byte
    pop af
    set 7,a
    ret

clip_cursor_sprite_at_right_edge:
    and $07
    push af
    ld c,$F8
    call resolve_panel_bitmap_address                ; map the fixed-point cursor to its Spectrum bitmap byte
    pop af
    set 6,a
    ret

rotate_cursor_sprite_mask_to_bit_offset:
    ld a,c
    and $07
    ret z
    rrc e

rotate_cursor_sprite_mask_next_bit:
    rr d
    rr e
    dec a
    jr nz,rotate_cursor_sprite_mask_next_bit
    ret

xor_panel_cursor_sprite:
    di
    push bc
    call reset_panel_write_queue                     ; discard deferred panel writes before composing a new cursor frame
    pop bc
    call normalise_cursor_sprite_x_coordinate
    ld c,a
    ld b,$08

xor_next_cursor_sprite_scanline:
    push bc
    ld d,(ix+8)
    ld e,$FF
    call rotate_cursor_sprite_mask_to_bit_offset     ; align the cursor mask with its sub-byte X position
    bit 7,c
    jr nz,apply_cursor_sprite_right_clear_mask
    call queue_panel_byte_write                      ; stage the modified bitmap byte for flicker-free commit
    ld a,(hl)
    and d
    ld (hl),a
    inc l

apply_cursor_sprite_right_clear_mask:
    bit 6,c
    jr nz,apply_cursor_sprite_left_set_mask
    call queue_panel_byte_write                      ; stage the modified bitmap byte for flicker-free commit
    ld a,(hl)
    and e
    ld (hl),a

apply_cursor_sprite_left_set_mask:
    ld d,(ix+0)
    ld e,$00
    call rotate_cursor_sprite_mask_to_bit_offset     ; align the cursor mask with its sub-byte X position
    bit 6,c
    jr nz,apply_cursor_sprite_right_set_mask
    ld a,(hl)
    or e
    ld (hl),a

apply_cursor_sprite_right_set_mask:
    bit 7,c
    jr nz,advance_cursor_sprite_scanline
    dec l
    ld a,(hl)
    or d
    ld (hl),a

advance_cursor_sprite_scanline:
    call advance_panel_bitmap_scanline
    inc ix
    pop bc
    djnz xor_next_cursor_sprite_scanline
    ei
    ret

; Move the panel cursor in 8.8 fixed-point coordinates. The high bytes
; are pixel X/Y positions used for hit testing; the low bytes preserve
; sub-pixel acceleration. Direction bindings are user-redefinable.

move_panel_cursor_up:
    call test_up_control_key                   ; check the configured UP binding
    ret z
    call prepare_vertical_cursor_delta               ; apply vertical acceleration and retain the unclipped candidate
    and a
    sbc hl,de
    jr c,clamp_vertical_cursor_to_top

store_vertical_cursor_position:
    ld (ix+2),ixl
    ld (ix+3),ixh
    ret

clamp_vertical_cursor_to_top:
    ld h,$00
    jr store_vertical_cursor_position

move_panel_cursor_down:
    call test_down_control_key                 ; check the configured DOWN binding
    ret z
    call prepare_vertical_cursor_delta               ; apply vertical acceleration and retain the unclipped candidate
    add hl,de
    ld a,h
    cp $C0
    jr c,store_vertical_cursor_position
    ld h,$BF
    jr store_vertical_cursor_position

move_panel_cursor_left:
    call test_left_control_key                 ; check the configured LEFT binding
    ret z
    call prepare_horizontal_cursor_delta             ; apply horizontal acceleration and retain the unclipped candidate
    and a
    sbc hl,de
    jr c,clamp_horizontal_cursor_to_left

store_horizontal_cursor_position:
    ld (ix+0),ixl
    ld (ix+1),ixh
    ret

clamp_horizontal_cursor_to_left:
    ld h,$00
    jr store_horizontal_cursor_position

move_panel_cursor_right:
    call test_right_control_key                ; check the configured RIGHT binding
    ret z
    call prepare_horizontal_cursor_delta             ; apply horizontal acceleration and retain the unclipped candidate
    add hl,de
    jr nc,store_horizontal_cursor_position
    ld h,$FF
    jr store_horizontal_cursor_position

prepare_horizontal_cursor_delta:
    ld d,(ix+1)
    ld e,(ix+0)

prepare_fixed_point_cursor_delta:
    ld ixl,(ix+4)
    ld h,$00
    add hl,hl
    add hl,hl
    add hl,hl
    ex de,hl
    ld (ix+5),$FF
    ret

prepare_vertical_cursor_delta:
    ld d,(ix+3)
    ld e,(ix+2)
    jr prepare_fixed_point_cursor_delta

; Poll all four configured directions, update the fixed-point cursor and
; apply the repeat profile stored beside the cursor state. Releasing all
; directions resets the step to one pixel and arms the initial delay.

update_panel_cursor_and_key_repeat:
    ld (ix+5),$00
    call move_panel_cursor_left
    call move_panel_cursor_right
    call move_panel_cursor_up
    call move_panel_cursor_down
    bit 0,(ix+5)
    jr z,reset_panel_cursor_repeat_state
    ld a,(ix+4)
    ld hl,(panel_renderer_state)               ; load panel renderer state
    cp l
    jr nc,clamp_panel_cursor_acceleration
    add a h
    ld (ix+4),a
    ld a,(ix+6)
    and a
    ret z
    cp $FF
    jr z,start_panel_key_repeat_delay
    ld (ix+4),$00
    dec (ix+6)
    ret nz
    ld (ix+4),$20
    ret

start_panel_key_repeat_delay:
    ld a,(panel_cursor_repeat_initial_delay)   ; read panel cursor repeat initial delay
    ld (ix+6),a
    ld (ix+4),$00
    ret

reset_panel_cursor_repeat_state:
    ld (ix+4),$20
    ld (ix+6),$FF
    ld (ix+0),$00
    ld (ix+2),$00
    ret

clamp_panel_cursor_acceleration:
    ld (ix+4),ixl
    ret

; Render one eight-row panel character from the configured glyph source
; to the current Spectrum bitmap address, then advance the destination
; for the compact panel-stream interpreter.

draw_panel_character:
    ld de,(panel_bitmap_destination_pointer)   ; load panel bitmap destination pointer
    inc de
    ld (panel_bitmap_destination_pointer),de   ; store the updated panel bitmap destination pointer
    dec de
    ld l,a
    ld h,$00
    add hl,hl
    add hl,hl
    add hl,hl
    ld bc,(panel_glyph_source_pointer)         ; load panel glyph source pointer
    add hl,bc
    ld b,$08

draw_next_panel_glyph_scanline:
    ld a,(hl)
    ld (de),a
    inc hl
    inc d
    djnz draw_next_panel_glyph_scanline
    ret

render_compact_panel_stream:
    push hl
    call draw_panel_character                        ; paint one compact-panel glyph at the current cursor cell
    pop hl

interpret_next_compact_panel_byte:
    ld a,(hl)
    inc hl
    cp $20
    jr nc,render_compact_panel_stream
    and a
    ret z
    dec a
    jr z,set_panel_bitmap_cursor_from_cell
    dec a
    jr nz,interpret_next_compact_panel_byte
    ld a,(hl)
    inc hl
    ld (compact_stream_mode),a                 ; publish compact stream mode
    jr interpret_next_compact_panel_byte
    defb $46,$23,$4E,$23

set_panel_bitmap_cursor_from_cell:
    ld a,c
    and $1F
    ld c,a
    ld a,b
    and $07
    rrca
    rrca
    rrca
    or c
    ld c,a
    ld a,b
    and $F8
    add a $40
    ld b,a
    ld (panel_bitmap_destination_pointer),bc   ; store the updated panel bitmap destination pointer
    ret

test_left_control_key:
    ld hl,(left_control_key_binding)           ; load left control key binding

test_configured_matrix_key:
    ld a,h
    in a,($FE)
    cpl
    and l
    ret

test_right_control_key:
    ld hl,(right_control_key_binding)          ; load right control key binding
    jr test_configured_matrix_key

test_up_control_key:
    ld hl,(up_control_key_binding)             ; load up control key binding
    jr test_configured_matrix_key

test_down_control_key:
    ld hl,(down_control_key_binding)           ; load down control key binding
    jr test_configured_matrix_key

test_action_f1_key:
    ld hl,(action_f1_key_binding)              ; load action F1 key binding
    jr test_configured_matrix_key

test_action_f2_key:
    ld hl,(action_f2_key_binding)              ; load action F2 key binding
    jr test_configured_matrix_key

; Six two-byte keyboard bindings follow in LEFT, RIGHT, DOWN, UP, F1, F2
; order. Each word stores the Spectrum half-row selector and active-low
; bit mask captured by the interactive control-definition dialog.

left_control_key_binding:
    defb $02,$DF

right_control_key_binding:
    defb $01,$DF

down_control_key_binding:
    defb $01,$FD

up_control_key_binding:
    defb $01,$FB

action_f1_key_binding:
    defb $04,$7F

action_f2_key_binding:
    defb $08,$7F

control_key_prompt_labels:
    defb $4C,$45,$46,$54,$20,$20,$20,$00,$52,$49,$47,$48,$54,$20,$20,$00
    defb $44,$4F,$57,$4E,$20,$20,$20,$00,$55,$50,$20,$20,$20,$20,$20,$00
    defb $46,$31,$20,$20,$20,$20,$20,$00,$46,$32,$20,$20,$20,$20,$20,$00

draw_control_key_prompt:
    ld l,a
    ld h,$00
    add hl,hl
    add hl,hl
    add hl,hl
    ld de,control_key_prompt_labels            ; select control key prompt labels
    add hl,de
    and $07
    add a $11
    ld b,a
    ld c,$09
    call set_panel_bitmap_cursor_from_cell
    jp interpret_next_compact_panel_byte

show_defined_control_keys:
    ld b,$06

draw_next_defined_control_key:
    push bc
    ld a,b
    dec a
    push af
    call draw_control_key_prompt                     ; show the next control binding requested from the user
    pop af
    ld l,a
    ld h,$00
    ld de,defined_control_key_characters       ; select defined control key characters
    add hl,de
    ld a,(hl)
    call draw_panel_character                        ; paint one compact-panel glyph at the current cursor cell
    pop bc
    djnz draw_next_defined_control_key
    ret

; Scan the eight Spectrum keyboard half-rows and translate the first
; active bit through the 8x5 character table. The raw row/mask pair is
; also retained when redefining LEFT, RIGHT, DOWN, UP, F1 and F2.

scan_raw_keyboard:
    ld c,$00
    ld d,$7F

scan_next_keyboard_half_row:
    ld e,$EF
    ld b,$00

test_next_key_position:
    ld a,d
    in a,($FE)
    or $E0
    cp e
    jr z,translate_pressed_matrix_key
    rrc e
    inc b
    ld a,b
    cp $05
    jr nz,test_next_key_position
    rrc d
    inc c
    ld a,c
    cp $08
    jr nz,scan_next_keyboard_half_row
    cp $01
    ret

translate_pressed_matrix_key:
    ld a,b
    rlca
    rlca
    rlca
    or c
    ld l,a
    ld h,$00
    ld bc,raw_keyboard_ascii_table             ; point BC at raw keyboard ASCII table
    add hl,bc
    ld a,(hl)
    cp a
    ret

raw_keyboard_ascii_table:
    defb $42,$48,$59,$36,$35,$54,$47,$56,$4E,$4A,$55,$37,$34,$52,$46,$43
    defb $4D,$4B,$49,$38,$33,$45,$44,$58,$73,$4C,$4F,$39,$32,$57,$53,$5A
    defb $5F,$65,$50,$30,$31,$51,$41,$63

wait_for_key_definition:
    call scan_raw_keyboard                     ; scan the complete Spectrum keyboard matrix
    jr nz,wait_for_key_definition
    push af
    ld a,e
    cpl
    ld e,a
    push de
    call copy_memory_self_modified                   ; copy the selected glyph or font through the patched source/destination span
    pop de
    pop af
    ret

copy_memory_self_modified:
    ld hl,$0000
    ld de,$0000
    ld bc,$0000
    ldir                                       ; copy the complete prepared byte span
    ret

; Interactive control redefinition. Each prompt captures one physical
; matrix key, stores its row selector and bit mask, and redraws the six
; assigned characters before returning to the editor panel.

define_editor_control_keys:
    call copy_memory_self_modified                   ; copy the selected glyph or font through the patched source/destination span
    ld hl,left_control_key_binding             ; select left control key binding
    ld de,defined_control_key_characters       ; select defined control key characters
    ld b,$06

define_next_control_key:
    push bc
    push de
    push hl
    ld a,$06
    sub b
    call draw_control_key_prompt                     ; show the next control binding requested from the user
    call wait_for_key_definition               ; wait for for key definition
    push af
    push de
    call draw_panel_character                        ; paint one compact-panel glyph at the current cursor cell
    pop de
    pop af
    pop hl
    ld (hl),e
    inc hl
    ld (hl),d
    inc hl
    pop de
    ld (de),a
    inc de
    pop bc
    djnz define_next_control_key
    ret

panel_selection_code:
    defb $00

current_glyph_pointer:
    defb $00,$5E

current_font_base:
    defb $00,$5E

current_font_panel_code:
    defb $0B

current_character_code:
    defb $80

glyph_scratch_buffer:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

editor_key_repeat_mode:
    defb $01

panel_cell_code_counter:
    defb $00

panel_block_coordinates:
    defb $0F,$00,$0F,$02,$0F,$04,$0F,$06,$11,$00,$11,$02,$11,$04,$13,$00
    defb $13,$02,$15,$00,$13,$13,$13,$15,$13,$17,$13,$19,$00,$0A,$0A,$0A
    defb $15,$06,$15,$04

advance_spectrum_bitmap_row:
    inc h
    ld a,h
    and $07
    ret nz
    ld a,l
    add a $20
    ld l,a
    ret c
    ld a,h
    sub $08
    ld h,a
    ret

resolve_screen_cell:
    ld hl,panel_cell_code_counter              ; select panel cell code counter
    inc (hl)

resolve_bitmap_and_shadow_addresses:
    ld a,c
    and $1F
    ld l,a
    ld a,b
    and $07
    rrca
    rrca
    rrca
    or l
    ld l,a
    ld a,b
    and $18
    push af
    rrca
    rrca
    rrca
    ld h,a
    push hl
    pop ix
    pop af
    add a $40
    ld h,a
    push de
    ld de,screen_cell_shadow                   ; select screen cell shadow
    add ix,de
    pop de
    ret

draw_panel_bitmap_block:
    call resolve_screen_cell
    ld a,(panel_cell_code_counter)             ; fetch panel cell code counter
    ld (ix+0),a
    ld (ix+1),a
    ld (ix+32),a
    ld (ix+33),a
    push hl
    call draw_sixteen_byte_panel_block
    pop hl
    inc l

draw_sixteen_byte_panel_block:
    ld b,$10

copy_next_panel_block_byte:
    ld a,(de)
    ld (hl),a
    inc de
    call advance_spectrum_bitmap_row                 ; step to the same cell column on the next Spectrum bitmap row
    djnz copy_next_panel_block_byte
    ret

; Construct the complete Font Editor panel from the preserved 16-byte
; bitmap blocks, selector coordinates and mutable screen-cell shadow.

draw_font_editor_panel:
    ld ix,panel_block_coordinates              ; select panel block coordinates
    ld de,font_editor_panel_bitmap_blocks      ; point DE at font editor panel bitmap blocks
    ld a,$00
    ld (panel_cell_code_counter),a             ; store the updated panel cell code counter
    ld b,$13

draw_next_panel_block:
    push bc
    ld b,(ix+0)
    inc ix
    ld c,(ix+0)
    inc ix
    push ix
    call draw_panel_bitmap_block
    pop ix
    pop bc
    djnz draw_next_panel_block
    ret
    defb $0C,$3E,$0A,$06,$02,$18,$04

draw_character_selector:
    ld a,$0C
    ld b,$00
    ld (selector_glyph_limit_operand),a        ; store selector glyph limit operand
    ld a,$14
    ld (panel_cell_code_counter),a             ; store the updated panel cell code counter
    ld de,(current_glyph_pointer)              ; load selected 12-row glyph

draw_next_character_selector_glyph:
    ld c,$00
    ld a,(de)
    ex af,af'
    call resolve_bitmap_and_shadow_addresses         ; locate both the visible panel byte and its logical shadow cell

draw_next_selector_column:
    ld a,(panel_cell_code_counter)             ; fetch panel cell code counter
    ld (ix+0),a
    inc a
    ld (panel_cell_code_counter),a             ; store the updated panel cell code counter
    inc ix
    ex af,af'
    rlca
    push af
    ld a,$80
    ld (selector_column_limit_operand),a       ; store selector column limit operand
    jr nc,begin_selector_column_stroke
    ld a,$FF
    ld (selector_column_limit_operand),a       ; store selector column limit operand

begin_selector_column_stroke:
    pop af
    ex af,af'
    push hl
    ld (hl),$FF
    inc h
    ld a,$07

draw_selector_column_stroke:
    ld (hl),$80
    inc h
    dec a
    jr nz,draw_selector_column_stroke
    pop hl
    inc l
    inc c
    ld a,c
    cp $08
    jr nz,draw_next_selector_column
    call resolve_bitmap_and_shadow_addresses         ; locate both the visible panel byte and its logical shadow cell
    ld a,$08

draw_selector_cell_right_border:
    ld (hl),$80
    inc h
    dec a
    jr nz,draw_selector_cell_right_border
    inc de
    inc b
    ld a,(selector_glyph_limit_operand)        ; read selector glyph limit operand
    cp b
    jr nz,draw_next_character_selector_glyph
    ld c,$00
    call resolve_screen_cell
    ld b,$08

draw_selector_bottom_border:
    ld (hl),$FF
    inc l
    djnz draw_selector_bottom_border
    ld (hl),$80
    ret

draw_magnified_glyph_grid:
    ld b,$00
    ld a,$80
    ld (panel_cell_code_counter),a             ; store the updated panel cell code counter
    ld de,(current_font_base)                  ; load selected resident font

draw_next_magnified_glyph_column:
    ld c,$0F
    call resolve_bitmap_and_shadow_addresses         ; locate both the visible panel byte and its logical shadow cell
    ld c,$10

draw_next_magnified_cell:
    ld a,(panel_cell_code_counter)             ; fetch panel cell code counter
    ld (ix+0),a
    ld (ix+32),a
    inc a
    ld (panel_cell_code_counter),a             ; store the updated panel cell code counter
    inc ix
    push bc
    push hl
    ld (hl),$FF
    call advance_spectrum_bitmap_row                 ; step to the same cell column on the next Spectrum bitmap row
    ld (hl),$81
    call advance_spectrum_bitmap_row                 ; step to the same cell column on the next Spectrum bitmap row
    ld b,$0C

copy_next_glyph_row_to_grid:
    ld a,(de)
    ld (hl),a
    call advance_spectrum_bitmap_row                 ; step to the same cell column on the next Spectrum bitmap row
    inc de
    djnz copy_next_glyph_row_to_grid
    ld (hl),$81
    call advance_spectrum_bitmap_row
    ld (hl),$FF
    pop hl
    pop bc
    inc l
    dec c
    jr nz,draw_next_magnified_cell
    inc b
    inc b
    ld a,b
    cp $10
    jr c,draw_next_magnified_glyph_column
    ld hl,$400E
    ld b,$80

draw_magnified_grid_left_border:
    ld (hl),$01
    call advance_spectrum_bitmap_row
    djnz draw_magnified_grid_left_border
    ld hl,$401F
    ld b,$80

draw_magnified_grid_right_border:
    ld (hl),$80
    call advance_spectrum_bitmap_row
    djnz draw_magnified_grid_right_border
    ret

; Map pixel coordinates to the 32 x 24 screen-cell shadow: column=x/8,
; row=y/8, offset=row*32+column. The returned byte is the panel selector
; code used by hit testing rather than a Spectrum bitmap address.

resolve_panel_selection_cell:
    ld a,c
    rrca
    rrca
    rrca
    and $1F
    ld e,a
    ld a,b
    rlca
    rlca
    ld d,a
    and $E0
    or e
    ld e,a
    ld a,d
    and $03
    ld d,a
    ld hl,screen_cell_shadow                   ; select screen cell shadow
    add hl,de
    ex de,hl
    ret

last_panel_selection_code:
    defb $00

; Wait for a panel action. The result is both a selection code and an
; F1/F2 mode: F1 selects/sets, while F2 copies/clears according to the
; currently highlighted panel object.

wait_for_editor_key:
    halt
    call commit_queued_panel_byte_writes             ; flush the deferred cursor and highlight bitmap changes
    ld ix,panel_cursor_motion_state            ; select fixed-point panel cursor position and velocity
    call update_panel_cursor_and_key_repeat
    ld c,(ix+1)
    ld b,(ix+3)
    push bc
    call resolve_panel_selection_cell          ; map the cursor cell to a Font Editor action code
    ld ix,panel_cursor_sprite                  ; select panel cursor sprite
    call xor_panel_cursor_sprite
    pop bc
    xor a
    ld (panel_selection_code),a                ; store selected Font Editor panel action
    ld a,b
    sub $02
    ld b,a
    jr c,update_highlight_and_test_action_keys
    ld a,c
    sub $02
    ld c,a
    jr c,update_highlight_and_test_action_keys
    call resolve_panel_selection_cell          ; map the cursor cell to a Font Editor action code
    ld a,(de)
    ld (panel_selection_code),a                ; store selected Font Editor panel action

update_highlight_and_test_action_keys:
    call synchronise_panel_selection_highlight ; move the panel highlight to the current selection
    call test_action_f1_key                    ; check the configured F1 action key
    ld c,$01
    jr nz,record_action_key_mode
    call test_action_f2_key                    ; check the configured F2 action key
    jr z,wait_for_editor_key
    ld c,$00

record_action_key_mode:
    ld a,c
    ld (editor_key_repeat_mode),a              ; publish Font Editor key-repeat mode
    call commit_queued_panel_byte_writes             ; flush the deferred cursor and highlight bitmap changes
    call reset_panel_write_queue                     ; discard deferred panel writes before composing a new cursor frame
    ld bc,$0000

wait_for_action_key_release:
    inc bc
    bit 3,b
    jr nz,return_panel_selection_code
    call test_action_f1_key                    ; check the configured F1 action key
    jr nz,wait_for_action_key_release
    call test_action_f2_key                    ; check the configured F2 action key
    jr nz,wait_for_action_key_release

return_panel_selection_code:
    ld hl,panel_selection_code                 ; select selected Font Editor panel action
    ld a,(hl)
    push af
    ld (hl),$00
    call synchronise_panel_selection_highlight ; move the panel highlight to the current selection
    pop af
    ret

; Keep selector highlighting synchronized when the cursor enters a new
; logical panel object. Codes with bit 7 set are highlighted as a group
; across every shadow cell carrying the same selector value.

synchronise_panel_selection_highlight:
    ld a,(panel_selection_code)                ; read selected Font Editor panel action
    ld b,a
    ld a,(last_panel_selection_code)           ; read last panel selection code
    cp b
    ret z
    call toggle_panel_selection_attribute_encoding   ; invert the logical selector attribute for one cell
    ld a,b
    ld (last_panel_selection_code),a           ; store last panel selection code
    call toggle_panel_selection_attribute_encoding   ; invert the logical selector attribute for one cell
    ret

toggle_panel_selection_attribute_encoding:
    bit 7,a
    ret z
    push bc
    call prepare_character_attribute_scan            ; derive the selector attribute span for the current glyph

toggle_next_matching_panel_attribute:
    ld a,(de)
    cp b
    jr nz,advance_panel_attribute_scan
    ld a,(hl)
    and $40
    ld c,a
    ld a,(hl)
    rrca
    rrca
    rrca
    and $07
    or c
    ld c,a
    ld a,(hl)
    and $07
    rlca
    rlca
    rlca
    or c
    ld (hl),a

advance_panel_attribute_scan:
    inc hl
    inc de
    ld a,h
    and $03
    cp $03
    jr c,toggle_next_matching_panel_attribute
    pop bc
    ret

prepare_character_attribute_scan:
    ld b,a
    ld hl,$5800
    ld de,screen_cell_shadow                   ; select screen cell shadow
    ret

highlight_character_selection:
    call prepare_character_attribute_scan            ; derive the selector attribute span for the current glyph

highlight_next_matching_character_cell:
    ld a,(de)
    cp b
    jr nz,advance_character_highlight_scan
    set 6,(hl)

advance_character_highlight_scan:
    inc de
    inc hl
    ld a,h
    and $03
    cp $03
    jr c,highlight_next_matching_character_cell
    ld a,b
    ret

remove_character_highlight:
    call prepare_character_attribute_scan            ; derive the selector attribute span for the current glyph

unhighlight_next_matching_character_cell:
    ld a,(de)
    cp b
    jr nz,advance_character_unhighlight_scan
    res 6,(hl)

advance_character_unhighlight_scan:
    inc de
    inc hl
    ld a,h
    and $03
    cp $03
    jr c,unhighlight_next_matching_character_cell
    ld a,b
    ret

dispatch_word_table:
    ld l,a
    ld h,$00
    add hl,hl
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    ex de,hl
    jp (hl)
    defb $C9,$06,$08,$18,$02

draw_glyph_preview_variants:
    ld b,$0C
    ld hl,$4069
    ld de,glyph_scratch_buffer                 ; select glyph scratch buffer as the working area

draw_next_preview_source_row:
    push bc
    ld a,(de)
    inc de
    push de
    push hl
    ld b,$08

pack_next_preview_source_byte:
    push bc
    rrca
    ld b,$04

shift_preview_quartet_into_registers:
    push af
    rr d
    rr e
    rr h
    rr l
    pop af
    djnz shift_preview_quartet_into_registers
    pop bc
    djnz pack_next_preview_source_byte
    ld b,h
    ld c,l
    pop hl
    ld a,$04

write_next_preview_quartet:
    push hl
    ld (hl),d
    inc l
    ld (hl),e
    inc l
    ld (hl),b
    inc l
    ld (hl),c
    inc l
    pop hl
    push af
    call advance_spectrum_bitmap_row
    pop af
    dec a
    jr nz,write_next_preview_quartet
    pop de
    pop bc
    djnz draw_next_preview_source_row
    ret

resolve_current_glyph_for_preview:
    call resolve_current_glyph                 ; resolve the selected character inside the active font
    ex de,hl
    ret

draw_modified_glyph_previews:
    call resolve_current_glyph_for_preview           ; select the resident 8x12 source for the preview variant
    ld hl,$48A1

draw_next_normal_preview_row:
    ld a,(de)
    ld (hl),a
    call advance_spectrum_bitmap_row
    inc de
    djnz draw_next_normal_preview_row
    call resolve_current_glyph_for_preview           ; select the resident 8x12 source for the preview variant
    ld hl,$48A3

draw_next_bold_preview_row:
    ld a,(de)
    ld c,a
    rrca
    or c
    ld (hl),a
    call advance_spectrum_bitmap_row
    inc de
    djnz draw_next_bold_preview_row
    call resolve_current_glyph_for_preview           ; select the resident 8x12 source for the preview variant
    ld hl,$48A5
    ld de,$48A1
    call draw_italic_preview_rows
    ld hl,$48A7
    ld de,$48A3

draw_italic_preview_rows:
    ld b,$02

draw_italic_preview_top_rows:
    ld a,(de)
    srl a
    srl a
    ld (hl),a
    call advance_two_preview_columns
    djnz draw_italic_preview_top_rows
    ld b,$03

draw_italic_preview_upper_rows:
    ld a,(de)
    srl a
    ld (hl),a
    call advance_two_preview_columns
    djnz draw_italic_preview_upper_rows
    ld b,$03

draw_italic_preview_centre_rows:
    ld a,(de)
    ld (hl),a
    call advance_two_preview_columns
    djnz draw_italic_preview_centre_rows
    ld b,$05

draw_italic_preview_lower_rows:
    ld a,(de)
    sla a
    ld (hl),a
    call advance_two_preview_columns
    djnz draw_italic_preview_lower_rows
    ret

advance_two_preview_columns:
    call advance_spectrum_bitmap_row
    ex de,hl
    call advance_spectrum_bitmap_row
    ex de,hl
    ret

clear_screen_and_scratch_glyphs:
    ld hl,$4000
    ld de,$4001
    ld bc,$17FF
    ld (hl),$00
    ldir                                       ; clear the Spectrum bitmap and attribute area in one forward fill
    ld hl,screen_cell_shadow                   ; select screen cell shadow
    ld de,screen_cell_shadow+1
    ld bc,$02FF
    ld (hl),$00
    ldir                                       ; clear the logical 32x24 panel shadow
    ret

test_exit_key_chord:
    ld a,$7F
    in a,($FE)
    bit 0,a
    ret nz
    ld a,$FE
    in a,($FE)
    bit 0,a
    ret nz
    rst $08
    rst $38

redefine_controls_and_restart:
    call define_editor_control_keys
    call clear_screen_and_scratch_glyphs
    call draw_font_editor_panel                      ; rebuild the complete editor panel and selector state
    jr font_editor_refresh_loop

; Initialise Font 1 and character $80, then enter the permanent redraw
; and dispatch loop. Changes are written directly into resident fonts,
; so returning to TextMachine requires no separate commit operation.

font_editor_main:
    call clear_screen_and_scratch_glyphs   ; clear utility scratch and the visible Spectrum bitmap
    call draw_font_editor_panel                      ; rebuild the complete editor panel and selector state
    ld a,$0B                               ; panel code $0B identifies Font 1
    ld (current_font_panel_code),a             ; store current font panel code
    ld hl,$5E00                            ; select Font 1 resident raster bank
    ld (current_font_base),hl                  ; store selected resident font
    ld (current_glyph_pointer),hl              ; store the updated selected 12-row glyph
    ld a,$80                               ; start on the first extended/diacritic character
    ld (current_character_code),a              ; store selected character code

; Refresh the character grid, magnified glyph, four previews and cursor
; highlights before waiting for the next panel action.

font_editor_refresh_loop:
    call test_exit_key_chord
    call draw_character_selector
    call draw_magnified_glyph_grid                   ; expand the current 8x12 glyph into the editable pixel matrix
    call draw_glyph_preview_variants                 ; render normal, bold, italic and bold-italic previews
    call draw_modified_glyph_previews          ; refresh the normal, bold and italic glyph previews
    ld a,(current_character_code)              ; read selected character code
    call highlight_character_selection               ; invert the selector cell that owns the current glyph
    ld a,(current_font_panel_code)             ; read current font panel code
    call highlight_character_selection               ; invert the selector cell that owns the current glyph
    call wait_for_editor_key                   ; wait for for editor key
    cp $12                                 ; panel code $12 requests control redefinition
    jr z,redefine_controls_and_restart
    and a
    jr z,font_editor_refresh_loop
    cp $80                                 ; codes $80-$FF belong to the character selector
    jr c,dispatch_panel_selection
    call select_or_copy_glyph                        ; apply F1 selection or F2 copy semantics to the highlighted glyph
    jr font_editor_refresh_loop

; Resolve a character code to font_base + code*12. F1 changes the active
; glyph; F2 first copies the old twelve-byte glyph into the selected slot
; and then makes that slot current.

select_or_copy_glyph:
    push af
    ld a,(current_character_code)              ; read selected character code
    call remove_character_highlight                  ; restore the selector cell before moving to another glyph
    pop af
    ld (current_character_code),a              ; store selected character code
    and $7F                                ; high bit is panel highlighting, not part of the glyph index
    ld l,a
    ld h,$00
    add hl,hl                              ; multiply character index by twelve bytes
    add hl,hl
    ld d,h
    ld e,l
    add hl,hl
    add hl,de
    ld de,(current_font_base)                  ; load selected resident font
    add hl,de
    ld a,(editor_key_repeat_mode)          ; F1 selects; F2 copies the old glyph into the target slot
    and a
    jr z,copy_current_glyph_to_selected_slot

commit_selected_glyph_pointer:
    ld (current_glyph_pointer),hl              ; store the updated selected 12-row glyph
    ret

copy_current_glyph_to_selected_slot:
    ld de,(current_glyph_pointer)              ; load selected 12-row glyph
    push hl
    ex de,hl
    ld bc,$000C
    ldir                                       ; copy the complete prepared byte span
    pop hl
    jr commit_selected_glyph_pointer

dispatch_panel_selection:
    cp $14
    jr c,dispatch_font_editor_operation
    call edit_magnified_glyph_pixel
    jr font_editor_refresh_loop

; Decode one magnified-grid cell into a glyph row and bit mask. F1 sets
; the pixel; F2 clears it. The next refresh updates normal, bold, italic
; and bold-italic previews from the same resident bytes.

edit_magnified_glyph_pixel:
    sub $14
    ld b,a
    rrca                                   ; upper five bits select one of twelve rows
    rrca
    rrca
    and $0F
    ld e,a
    ld d,$00
    ld hl,(current_glyph_pointer)              ; load selected 12-row glyph
    add hl,de
    ld a,b
    and $07                                ; low three bits select one of eight columns
    ld b,a
    ld a,$80                               ; start with the leftmost pixel mask
    jr z,apply_magnified_pixel_edit

rotate_pixel_mask_to_selected_column:
    rrca
    djnz rotate_pixel_mask_to_selected_column

apply_magnified_pixel_edit:
    ld b,a
    ld a,(editor_key_repeat_mode)              ; inspect Font Editor key-repeat mode
    and a
    jr z,erase_magnified_pixel
    ld a,b
    or (hl)
    ld (hl),a
    ret

erase_magnified_pixel:
    ld a,b
    cpl
    and (hl)
    ld (hl),a
    ret

; Dispatch the sixteen panel operations through the following word table.
; Selector $11 is the return/exit cell and deliberately performs no edit.

dispatch_font_editor_operation:
    ld hl,glyph_height_bytes                   ; point HL at glyph height bytes
    ld (hl),$0C                            ; all ordinary glyph operations use twelve rows
    cp $11
    ret z
    ld de,font_editor_operation_table          ; point DE at font editor operation table
    call dispatch_operation_index
    jp font_editor_refresh_loop

dispatch_operation_index:
    dec a                                  ; convert 1-based panel code to a 0-based 16-word table index
    and $0F
    jp dispatch_word_table

font_editor_operation_table:
font_operation_01_shift_glyph_left:
    defw shift_current_glyph_left
font_operation_02_shift_glyph_right:
    defw shift_current_glyph_right
font_operation_03_shift_glyph_down:
    defw shift_current_glyph_down
font_operation_04_shift_glyph_up:
    defw shift_current_glyph_up
font_operation_05_mirror_glyph_vertical:
    defw mirror_current_glyph_vertically
font_operation_06_mirror_glyph_horizontal:
    defw mirror_current_glyph_horizontally
font_operation_07_invert_glyph:
    defw invert_current_glyph
font_operation_08_clear_glyph:
    defw clear_current_glyph
font_operation_09_restore_glyph_from_rom:
    defw restore_current_glyph_from_rom
font_operation_10_apply_operation_to_whole_font:
    defw choose_font_copy_destination
font_operation_11_select_font_1:
    defw select_font_1
font_operation_12_select_font_2:
    defw select_font_2
font_operation_13_select_font_3:
    defw select_font_3
font_operation_14_select_font_4:
    defw select_font_4
font_operation_15_copy_glyph_to_scratch:
    defw copy_current_glyph_to_scratch
font_operation_16_paste_glyph_from_scratch:
    defw paste_scratch_glyph


font_editor_operation_return:
    ret

glyph_height_bytes:
    defb $0C

; The four font selectors share one commit path: remove the old highlight,
; publish the new $0600-byte base and resolve the current character in it.

select_font_1:
    ld a,$0B
    ld hl,$5E00
    jr commit_font_selection

select_font_2:
    ld a,$0C
    ld hl,$6400
    jr commit_font_selection

select_font_3:
    ld a,$0D
    ld hl,$6A00
    jr commit_font_selection

select_font_4:
    ld a,$0E
    ld hl,$7000

commit_font_selection:
    push af
    push hl
    ld a,(current_font_panel_code)             ; read current font panel code
    call remove_character_highlight                  ; restore the selector cell before moving to another glyph
    pop hl
    pop af
    ld (current_font_panel_code),a             ; store current font panel code
    ld (current_font_base),hl                  ; store selected resident font
    push hl
    ld a,(current_character_code)              ; read selected character code
    call select_or_copy_glyph                        ; apply F1 selection or F2 copy semantics to the highlighted glyph
    pop hl
    ret

resolve_current_glyph:
    ld hl,(current_glyph_pointer)          ; return HL=current glyph, B=12 and DE=11
    ld a,(glyph_height_bytes)                  ; read glyph height bytes
    ld b,a
    ld e,a
    ld d,$00
    dec de
    ret

rom_diacritic_translation_table:
    defb $E5,$C5,$65,$45,$73,$53,$63,$43,$72,$52,$7A,$5A,$F9,$D9,$E1,$C1
    defb $E9,$C9,$64,$44,$6E,$4E,$EF,$CF,$74,$54,$75,$55,$F5,$D5,$2C,$5E

restore_diacritic_glyph_from_rom:
    sub $60
    ld l,a
    ld h,$00
    ld de,rom_diacritic_translation_table      ; point DE at ROM diacritic translation table
    add hl,de
    ld a,(hl)
    push af
    and $7F
    sub $20
    call copy_rom_glyph_into_12_row_cell
    pop af
    ld hl,(current_glyph_pointer)              ; load selected 12-row glyph
    ld (hl),$08
    bit 7,a
    jr nz,finish_diacritic_accent_rows
    ld (hl),$28

finish_diacritic_accent_rows:
    inc hl
    ld (hl),$10
    ret

; Restore an ASCII glyph from the Spectrum ROM into a 12-row cell. Codes
; $60-$7F use the translation table and synthesize Czech/Slovak accent
; rows around the nearest ROM base character.

restore_current_glyph_from_rom:
    ld a,(current_character_code)              ; read selected character code
    and $7F
    cp $60
    jr nc,restore_diacritic_glyph_from_rom

copy_rom_glyph_into_12_row_cell:
    ld l,a
    ld h,$00
    add hl,hl
    add hl,hl
    add hl,hl
    ld de,$3D00                            ; add the Spectrum ROM font base
    add hl,de
    ld de,(current_glyph_pointer)              ; load selected 12-row glyph
    ld bc,$0008                            ; copy eight ROM rows between two blank padding rows
    xor a
    ld (de),a
    inc de
    ld (de),a
    inc de
    ldir                                       ; copy the complete prepared byte span
    ld (de),a
    inc de
    ld (de),a
    inc de
    ret

; Twelve-byte glyph clipboard used by the panel's D/E copy and paste
; icons. It is independent of whole-font copying.

copy_current_glyph_to_scratch:
    call resolve_current_glyph                 ; resolve the selected character inside the active font
    ld de,glyph_scratch_buffer                 ; select glyph scratch buffer as the working area
    ld bc,$000C
    ldir                                       ; copy the complete prepared byte span
    ret

paste_scratch_glyph:
    call resolve_current_glyph                 ; resolve the selected character inside the active font
    ld de,glyph_scratch_buffer                 ; select glyph scratch buffer as the working area
    ex de,hl
    ld c,b
    ld b,$00
    ldir                                       ; replace the selected glyph with the saved scratch glyph
    ret

; Primitive glyph transformations. All operate on glyph_height_bytes
; rows; the four apparent shifts are rotations, so pixels or rows wrap
; around instead of being discarded.

clear_current_glyph:
    call resolve_current_glyph                 ; resolve the selected character inside the active font

clear_next_glyph_row:
    ld (hl),$00
    inc hl
    djnz clear_next_glyph_row
    ret

invert_current_glyph:
    call resolve_current_glyph                 ; resolve the selected character inside the active font

invert_next_glyph_row:
    ld a,(hl)
    cpl
    ld (hl),a
    inc hl
    djnz invert_next_glyph_row
    ret

mirror_current_glyph_horizontally:
    call resolve_current_glyph                 ; resolve the selected character inside the active font
    push hl
    add hl,de
    pop de
    srl b                                  ; swap six row pairs from the outside inward

swap_next_top_and_bottom_row:
    ld c,(hl)
    ld a,(de)
    ld (hl),a
    ld a,c
    ld (de),a
    dec hl
    inc de
    djnz swap_next_top_and_bottom_row
    ret

mirror_current_glyph_vertically:
    call resolve_current_glyph                 ; resolve the selected character inside the active font

mirror_bits_in_next_glyph_row:
    ld d,(hl)
    ld e,$00
    ld c,$08                               ; reverse all eight bits in each raster row

reverse_next_row_bit:
    rrc d
    rl e
    dec c
    jr nz,reverse_next_row_bit
    ld (hl),e
    inc hl
    djnz mirror_bits_in_next_glyph_row
    ret

shift_current_glyph_right:
    call resolve_current_glyph                 ; resolve the selected character inside the active font

rotate_next_glyph_row_right:
    rrc (hl)                               ; RR (HL) wraps the rightmost pixel into bit 7
    inc hl
    djnz rotate_next_glyph_row_right
    ret

shift_current_glyph_left:
    call resolve_current_glyph                 ; resolve the selected character inside the active font

rotate_next_glyph_row_left:
    rlc (hl)                               ; RL (HL) wraps the leftmost pixel into bit 0
    inc hl
    djnz rotate_next_glyph_row_left
    ret

shift_current_glyph_up:
    call resolve_current_glyph                 ; resolve the selected character inside the active font
    ld a,(hl)
    ld b,d
    ld c,e
    ld d,h
    ld e,l
    inc hl
    ldir                                   ; move rows 1..11 upward and append the old top row
    ld (de),a
    ret

shift_current_glyph_down:
    call resolve_current_glyph                 ; resolve the selected character inside the active font
    add hl,de
    ld a,(hl)
    ld b,d
    ld c,e
    ld d,h
    ld e,l
    dec hl
    lddr                                   ; move rows 0..10 downward and prepend the old bottom row
    ld (de),a
    ret

; Apply one primitive operation to all 128 glyphs in the current font.
; The current character code and glyph pointer are saved and restored,
; so whole-font mode returns to the same visible editing position.

apply_selected_operation_to_all_128_glyphs:
    ld hl,(current_glyph_pointer)              ; load selected 12-row glyph
    ld b,a
    ld a,(current_character_code)              ; read selected character code
    push af
    push hl
    xor a
    ld (current_character_code),a              ; store selected character code
    ld a,b
    ld hl,(current_font_base)                  ; load selected resident font
    ld b,$80                               ; a complete font contains 128 glyphs

apply_operation_to_next_glyph:
    push af
    push bc
    push hl
    ld (current_glyph_pointer),hl              ; store the updated selected 12-row glyph
    ld de,font_editor_operation_table          ; point DE at font editor operation table
    and $0F
    call dispatch_word_table                         ; tail-dispatch through the indexed word vector
    ld hl,current_character_code               ; select selected character code
    inc (hl)
    pop hl
    pop bc
    pop af
    ld de,$000C                            ; advance exactly twelve bytes to the next glyph
    add hl,de
    djnz apply_operation_to_next_glyph
    pop hl
    pop af
    ld (current_character_code),a              ; store selected character code
    ld (current_glyph_pointer),hl              ; store the updated selected 12-row glyph
    ret

; ALL + font selector copies the complete current $0600-byte font to one
; of the four resident slots. Choosing an operation selector instead runs
; that primitive across all 128 glyphs.

choose_font_copy_destination:
    ld a,$0A
    call highlight_character_selection               ; invert the selector cell that owns the current glyph
    call wait_for_editor_key                   ; wait for for editor key
    push af
    ld a,$0A
    call remove_character_highlight                  ; restore the selector cell before moving to another glyph
    pop af
    cp $11
    ret nc
    ld de,font_copy_destination_table          ; point DE at font copy destination table
    dec a
    and $0F
    jp dispatch_word_table

font_copy_destination_table:
font_copy_01_choice_01:
    defw apply_selected_operation_to_all_128_glyphs
font_copy_02_choice_02:
    defw apply_selected_operation_to_all_128_glyphs
font_copy_03_choice_03:
    defw apply_selected_operation_to_all_128_glyphs
font_copy_04_choice_04:
    defw apply_selected_operation_to_all_128_glyphs
font_copy_05_choice_05:
    defw apply_selected_operation_to_all_128_glyphs
font_copy_06_choice_06:
    defw apply_selected_operation_to_all_128_glyphs
font_copy_07_choice_07:
    defw apply_selected_operation_to_all_128_glyphs
font_copy_08_choice_08:
    defw apply_selected_operation_to_all_128_glyphs
font_copy_09_choice_09:
    defw apply_selected_operation_to_all_128_glyphs
font_copy_10_choice_10:
    defw font_editor_operation_return
font_copy_11_choice_11:
    defw copy_current_font_to_slot_1
font_copy_12_choice_12:
    defw copy_current_font_to_slot_2
font_copy_13_choice_13:
    defw copy_current_font_to_slot_3
font_copy_14_choice_14:
    defw copy_current_font_to_slot_4
font_copy_15_choice_15:
    defw font_editor_operation_return
font_copy_16_choice_16:
    defw font_editor_operation_return


copy_current_font_to_slot_1:
    ld hl,(current_font_base)                  ; load selected resident font
    push hl
    call select_font_1

copy_font_to_selected_destination:
    pop de
    ex de,hl
    ld bc,$0600                            ; copy one complete 128 x 12-byte font
    ldir                                       ; copy the complete prepared byte span
    ret

copy_current_font_to_slot_2:
    ld hl,(current_font_base)                  ; load selected resident font
    push hl
    call select_font_2
    jr copy_font_to_selected_destination

copy_current_font_to_slot_3:
    ld hl,(current_font_base)                  ; load selected resident font
    push hl
    call select_font_3
    jr copy_font_to_selected_destination

copy_current_font_to_slot_4:
    ld hl,(current_font_base)                  ; load selected resident font
    push hl
    call select_font_4
    jr copy_font_to_selected_destination

font_editor_reserved_workspace:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00

font_editor_panel_bitmap_blocks:
    defb $FF,$80,$80,$82,$86,$8E,$9F,$BF,$9F,$8E,$86,$82,$80,$80,$FF,$00
    defb $FE,$02,$02,$02,$02,$02,$FA,$FA,$FA,$02,$02,$02,$02,$02,$FE,$00
    defb $FF,$80,$80,$80,$80,$80,$BF,$BF,$BF,$80,$80,$80,$80,$80,$FF,$00
    defb $FE,$02,$02,$82,$C2,$E2,$F2,$FA,$F2,$E2,$C2,$82,$02,$02,$FE,$00
    defb $FF,$80,$83,$83,$83,$83,$83,$83,$9F,$8F,$87,$83,$81,$80,$FF,$00
    defb $FE,$02,$82,$82,$82,$82,$82,$82,$F2,$E2,$C2,$82,$02,$02,$FE,$00
    defb $FF,$80,$81,$83,$87,$8F,$9F,$83,$83,$83,$83,$83,$83,$80,$FF,$00
    defb $FE,$02,$02,$82,$C2,$E2,$F2,$82,$82,$82,$82,$82,$82,$02,$FE,$00
    defb $FF,$80,$80,$80,$84,$8C,$9F,$BF,$9F,$8C,$84,$80,$80,$80,$FF,$00
    defb $FE,$02,$02,$02,$42,$62,$F2,$FA,$F2,$62,$42,$02,$02,$02,$FE,$00
    defb $FF,$80,$81,$83,$87,$8F,$83,$83,$83,$8F,$87,$83,$81,$80,$FF,$00
    defb $FE,$02,$02,$82,$C2,$E2,$82,$82,$82,$E2,$C2,$82,$02,$02,$FE,$00
    defb $FF,$80,$BA,$92,$92,$93,$93,$93,$93,$93,$92,$92,$BA,$80,$FF,$00
    defb $FE,$02,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$92,$02,$FE,$00
    defb $FF,$80,$92,$AA,$A2,$A2,$A2,$A2,$A2,$A2,$A2,$AA,$93,$80,$FF,$00
    defb $FE,$02,$32,$2A,$2A,$2A,$2A,$32,$2A,$2A,$2A,$2A,$AA,$02,$FE,$00
    defb $FF,$80,$B1,$AA,$AA,$AA,$AA,$B2,$AA,$AA,$AA,$AA,$A9,$80,$FF,$00
    defb $FE,$02,$2A,$AA,$BA,$BA,$AA,$AA,$AA,$AA,$AA,$AA,$2A,$02,$FE,$00
    defb $FF,$80,$92,$AA,$AA,$AA,$AA,$BA,$AA,$AA,$AA,$AA,$AB,$80,$FF,$00
    defb $FE,$02,$22,$22,$22,$22,$22,$22,$22,$22,$22,$22,$BA,$02,$FE,$00
    defb $FF,$80,$80,$81,$83,$87,$8F,$83,$83,$83,$83,$83,$8F,$80,$FF,$00
    defb $FE,$02,$82,$82,$82,$82,$82,$82,$82,$82,$82,$82,$E2,$02,$FE,$00
    defb $FF,$80,$87,$8E,$8E,$80,$80,$81,$83,$87,$8E,$8E,$8F,$80,$FF,$00
    defb $FE,$02,$C2,$E2,$E2,$E2,$E2,$C2,$82,$02,$02,$02,$E2,$02,$FE,$00
    defb $FF,$80,$87,$8E,$8E,$80,$80,$81,$80,$80,$8E,$8E,$87,$80,$FF,$00
    defb $FE,$02,$C2,$E2,$E2,$E2,$E2,$C2,$E2,$E2,$E2,$E2,$C2,$02,$FE,$00
    defb $FF,$80,$8C,$8C,$8C,$8C,$8D,$8D,$8F,$8F,$81,$81,$81,$80,$FF,$00
    defb $FE,$02,$02,$02,$02,$02,$C2,$C2,$E2,$E2,$C2,$C2,$C2,$02,$FE,$00
    defb $FF,$80,$BF,$BF,$BF,$80,$80,$80,$80,$83,$81,$80,$80,$80,$FF,$00
    defb $FE,$02,$E2,$E2,$E2,$E2,$E2,$E2,$E2,$FA,$F2,$E2,$42,$02,$FE,$00
    defb $FF,$80,$80,$80,$80,$80,$84,$8C,$9F,$BF,$9F,$8C,$84,$80,$FF,$00
    defb $FE,$02,$E2,$E2,$E2,$E2,$E2,$E2,$E2,$E2,$E2,$02,$02,$02,$FE,$00
    defb $FF,$C0,$A0,$90,$88,$84,$82,$81,$82,$84,$88,$90,$A0,$C0,$FF,$00
    defb $FE,$06,$0A,$12,$22,$42,$82,$02,$82,$42,$22,$12,$0A,$06,$FE,$00
    defb $FF,$80,$AB,$AA,$AA,$AA,$AA,$B3,$AA,$AA,$AA,$AA,$AB,$80,$FF,$00
    defb $FE,$02,$32,$AA,$AA,$AA,$AA,$2A,$AA,$AA,$AA,$AA,$32,$02,$FE,$00

panel_cursor_sprite:
    defb $00,$40,$60,$70,$78,$50,$10,$00,$3F,$1F,$0F,$07,$03,$03,$87,$C7

utility_tail_workspace:
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    defb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
