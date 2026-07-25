  ; TextMachine 3.0D — BASIC context switch and LOAD/SAVE/CAT bridge
  ; Address range: $8766-$88D6 (369 bytes)
  ;
  ; TextMachine keeps the editor resident while Spectrum BASIC performs external
  ; I/O.  Before yielding, machine code writes its live SP and IY into the resume
  ; trampoline, restores BASIC's stack, and RETs into the installed helper.  BASIC
  ; later calls USR $8766; the trampoline then saves BASIC's new stack, restores
  ; the suspended editor context, and RETs to the original machine-code caller.
  ;
  ; The same bridge translates a fourteen-byte TextMachine filename record into
  ; BASIC's fixed ten-character n$: seven base-name characters followed by the
  ; three-letter MACHINE file type.

org $8766


rom_next_variable_record equ $19B8
rom_prepare_lower_screen equ $0E44

resume_machine_stack_operand equ $876B
resume_machine_iy_operand equ $876F


  ; BASIC line 5 enters here after LOAD, SAVE or CAT.  The first instruction keeps
  ; BASIC's post-I/O continuation for the next transaction.  The following two
  ; immediate fields were rewritten just before the editor yielded to BASIC.
resume_machine_after_basic:
    ld (saved_basic_stack),sp  ; retain BASIC's post-I/O stack
resume_machine_stack_instruction:
    ld sp,$FFF4  ; patched with the suspended editor SP
resume_machine_iy_instruction:
    ld iy,rom_system_variables  ; patched with the suspended editor IY
    ret  ; resume the suspended editor call chain


  ; Suspend the editor without losing its wrapped-stack context.  The two named
  ; operand fields belong to the resume instructions above.  The alternate HL and
  ; IY values restore the interpreter context expected by the resident BASIC
  ; helper before RET transfers control back to it.
return_to_basic_bridge:
    ld (resume_machine_stack_operand),sp  ; capture the suspended editor SP
    ld (resume_machine_iy_operand),iy  ; capture the suspended editor IY
    ld sp,(saved_basic_stack)  ; recover BASIC's saved continuation stack
    ld hl,$2758  ; alternate-register ROM/BASIC context
    exx
    ld iy,rom_system_variables  ; Spectrum system-variable base
    ei  ; BASIC resumes with interrupts enabled
    ret  ; resume the BASIC helper at its saved continuation


  ; C contains the encoded one-letter BASIC variable name.  BASIC stores the name
  ; in the first record byte with bit 7 reserved by the record format.  ROM
  ; NEXT-ONE advances over a complete variable record and returns the following
  ; address in DE.  The zero record terminator means the helper layout is wrong.
find_basic_variable:
    ld hl,($5C4B)  ; VARS: first BASIC variable record
scan_basic_variable:
    ld a,(hl)
    and $7F  ; discard BASIC's record flag
    jr z,basic_layout_error  ; required variable not found
    cp c
    jr nz,advance_to_next_basic_variable  ; keep scanning until the name matches
    ret  ; HL addresses the requested record
advance_to_next_basic_variable:
    push bc  ; preserve the encoded name byte
    call rom_next_variable_record  ; Spectrum ROM NEXT-ONE
    ex de,hl  ; continue at the next record
    pop bc
    jr scan_basic_variable


  ; Missing or differently represented helper variables are fatal.  Report 1 is
  ; raised through the standard Spectrum BASIC error mechanism.
basic_layout_error:
    rst $08
    defb $01


  ; Input: HL = unsigned value, C = encoded BASIC variable name.
  ; The installed helper keeps s, l and o in BASIC's compact positive-integer
  ; representation.  Its first two numeric bytes must both be zero; DE can then be
  ; written directly into the low/high payload bytes.
set_basic_integer_variable:
    push hl  ; preserve the value while locating the record
    call find_basic_variable                         ; locate the named variable in the resident BASIC workspace
    pop de  ; DE = value to publish
    inc hl
    ld a,(hl)
    inc hl
    add a (hl)  ; both representation prefix bytes must be zero
    jr nz,basic_layout_error  ; reject a floating-point or signed form
    inc hl
    ld (hl),e  ; compact integer low byte
    inc hl
    ld (hl),d  ; compact integer high byte
    ret


  ; Input: HL = fourteen-byte TextMachine filename record.
  ; n$ must be a fixed ten-character string.  The record holds a ten-cell name
  ; field for on-screen editing, followed by a fixed three-letter type and a
  ; terminator.  Only name cells 0..6 are part of the external MDOS/cassette base
  ; name: cells 7..9 are skipped before type bytes 10..12 are appended.
copy_filename_to_basic_n_string:
    push hl  ; keep the object while locating n$
    ld c,$4E  ; encoded BASIC variable name n$
    call find_basic_variable                         ; locate the named variable in the resident BASIC workspace
    inc hl
    ld a,(hl)
    inc hl
    add a (hl)
    cp $0A  ; fixed string length must be exactly ten
    jr nz,basic_layout_error
    inc hl  ; HL = BASIC string data
    pop de  ; DE = TextMachine filename object
    ex de,hl  ; HL = source, DE = destination
    ld bc,$0007
    ldir  ; publish the editable base name

  ; Six historical NOPs separate the two copies.  They have no state effect,
  ; but remain executable and therefore stay explicit in the preservation source.
    defb $00,$00,$00,$00,$00,$00

    inc hl
    inc hl
    inc hl  ; skip object bytes 7..9
    ld c,$03  ; B is already zero after LDIR
    ldir  ; append FNT/FNS/TMF/UTL/SCR/etc.
    ret


show_busy_message:
    ld hl,busy_message_stream                  ; point HL at busy message stream
    jp ui_continue_text_stream  ; display the compact stream


  ; Input: HL = filename record, DE = transfer address, BC = transfer length,
  ; IX = panel descriptor selected by the caller.
  ; The transfer fields remain resident while BASIC owns control.  This is the
  ; transaction descriptor shared by document, font, utility and picture callers;
  ; the fixed-width editor changes only the first seven name cells in place.
open_file_operation_dialog:
    push hl
    ld (file_name_object_pointer),hl           ; store the updated file name object pointer
    ld (file_transfer_destination),de          ; store file transfer destination
    ld (file_transfer_length),bc               ; store the updated file transfer length
    call ui_draw_panel  ; open the LOAD/SAVE/CAT panel in IX
    ld hl,filename_dialog_stream               ; point HL at filename dialog stream
    call ui_render_text_stream  ; draw prompt and quoted edit field
    pop ix  ; IX = resident filename object
    ld bc,$0107  ; seven characters on one row
    ld d,$06  ; edit-field screen column
    jp edit_fixed_width_field  ; fixed-width editor; NZ means cancel


  ; Input: HL = filename object, DE = destination, BC = expected length.
  ; Installation byte 34000 controls picture loading: zero accepts the stored name
  ; immediately, while nonzero opens the filename editor for confirmation.
prepare_load_operation:
    ld (file_name_object_pointer),hl           ; store the updated file name object pointer
    ld (file_transfer_destination),de          ; store file transfer destination
    ld a,(installation_picture_name_policy)  ; picture-name confirmation option
    or a
    jr z,commit_basic_load_request
    jr request_basic_load


  ; Open the LOAD dialogue.  Installation byte 34001 is independent of picture
  ; name confirmation: nonzero reserves lower-screen room for tape ROM headers.
  ; Disk and RAM-disk installations normally leave it zero.
request_basic_load:
    push hl
    push de
    push bc
    ld a,(installation_tape_header_policy)  ; tape-header display option
    or a
    call nz,refresh_editor_after_file_transaction  ; redraw before BASIC takes screen space
    pop bc
    pop de
    pop hl
    ld ix,file_operation_load_panel            ; select file operation load panel
    call open_file_operation_dialog                  ; collect the filename and route the selected file transaction
    call show_busy_message
    ld a,(installation_tape_header_policy)     ; read installation tape header policy
    or a
    jr z,load_filename_ready  ; no tape-header screen preparation
    ld b,$09
    call rom_prepare_lower_screen  ; ROM lower-screen preparation
    ld hl,$0A00
    ld ($5C88),hl  ; move the BASIC lower-screen boundary
load_filename_ready:
    push ix
    pop hl  ; filename object selected by the dialogue


  ; Publish n$, s and o=100, then suspend the editor.  The final RET is reached
  ; only after BASIC line 5 calls resume_machine_after_basic.
commit_basic_load_request:
    call copy_filename_to_basic_n_string
    ld hl,(file_transfer_destination)          ; load file transfer destination
    ld c,$73  ; BASIC variable s
    call set_basic_integer_variable                  ; publish the transfer value in the resident BASIC variable area
    ld hl,$0064  ; BASIC line 100: LOAD ... CODE s
publish_basic_operation_line:
    ld c,$6F  ; BASIC variable o
    call set_basic_integer_variable                  ; publish the transfer value in the resident BASIC variable area
    call return_to_basic_bridge
    ret  ; resumed machine-code continuation


  ; SAVE is the only common path that explicitly honours the editor's cancel flag.
  ; Cancellation returns immediately but does not roll back name bytes already
  ; changed in the resident record.  An accepted SAVE publishes n$, s, l and
  ; o=200 before yielding to the resident BASIC helper.
request_basic_save:
    ld ix,file_operation_save_panel            ; select file operation save panel
    call open_file_operation_dialog                  ; collect the filename and route the selected file transaction
    ret nz  ; cancelled; edited object bytes remain resident
    call show_busy_message
    push ix
    pop hl
    call copy_filename_to_basic_n_string
    ld hl,(file_transfer_destination)  ; CODE start
    ld c,$73  ; BASIC variable s
    call set_basic_integer_variable                  ; publish the transfer value in the resident BASIC variable area
    ld hl,(file_transfer_length)  ; CODE length
    ld c,$6C  ; BASIC variable l
    call set_basic_integer_variable                  ; publish the transfer value in the resident BASIC variable area
    ld b,$01
    call rom_prepare_lower_screen  ; restore normal BASIC lower-screen state
    ld hl,$00C8  ; BASIC line 200: SAVE ... CODE s,l
    jr publish_basic_operation_line


  ; CAT reuses the filename editor and honours cancellation before interpreting
  ; two leading forms specially:
  ;   ?       all seven base names with the current extension
  ;   *XXX    all seven base names with explicit extension XXX
  ; Ordinary positional '?' characters are copied unchanged.
request_basic_catalog:
    ld ix,file_operation_catalog_panel         ; select file operation catalog panel
    call open_file_operation_dialog                  ; collect the filename and route the selected file transaction
    scf
    ccf  ; historical flag normalization
    ret nz  ; cancelled dialogue
    ld a,(ix+0)
    cp $2A  ; leading '*'
    jr z,catalog_explicit_extension_wildcard
    or (ix+1)
    cp $3F  ; lone leading '?' followed by blank/zero
    jr z,catalog_current_type_wildcard
    push ix
    pop hl
    call copy_filename_to_basic_n_string  ; ordinary name or positional wildcard
catalog_submit:
    ld hl,$012C  ; BASIC line 300: CAT -n$
    jr publish_basic_operation_line

catalog_current_type_wildcard:
    call get_basic_n_string_data
    ld hl,catalog_base_wildcards               ; select catalog base wildcards
    ld bc,$0007
    ldir  ; wildcard every base-name position
    ld hl,(file_name_object_pointer)           ; load file name object pointer
    ld bc,$000A
    add hl,bc  ; extension in object bytes 10..12
    ld c,$03  ; B is zero after LDIR

copy_catalog_extension_and_submit:
    ldir                                       ; copy the complete prepared byte span
    jr catalog_submit

catalog_explicit_extension_wildcard:
    inc ix  ; skip '*' and use the following XXX
    push ix
    pop hl
    ld bc,$0003
    ld de,catalog_extension_workspace          ; select catalog extension workspace as the working area
    ldir  ; overwrite XXX in the shared template
    call get_basic_n_string_data
    ld hl,catalog_wildcard_workspace           ; select catalog wildcard workspace as the working area
    ld bc,$000A
    jr copy_catalog_extension_and_submit


  ; Return DE at the first data byte of BASIC's fixed ten-character n$ string.
  ; CAT uses this strict validator before constructing wildcard values in place.
get_basic_n_string_data:
    ld c,$4E
    call find_basic_variable                         ; locate the named variable in the resident BASIC workspace
    inc hl
    ld a,(hl)
    inc hl
    add a (hl)
    cp $0A
    jp nz,basic_layout_error
    inc hl
    ex de,hl
    ret
