; TextMachine 3.0D — Centronics interface B
; Address range: $B66C-$B699 (46 bytes)
; Historical module cenxB; exact load range $B66C-$B699.
; Installs the mode-1 Centronics-B byte transmitter in Spectrum channel 3.
; Printer data uses port $3F; the 8255 handshake is observed on port $5F,
; bit 2.  BREAK remains responsive while the interface is not ready.

org $B66C


cenxb_install_channel_output:
    push bc
    ld a,$94
    out ($7F),a                                ; select the Centronics-B 8255 mode
    ld a,$03
    out ($7F),a                                ; select the Centronics-B 8255 mode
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

cenxb_output_byte:
    ld b,a

cenxb_wait_for_ready_or_break:
    ld a,$FE
    in a,($FE)                                 ; keep BREAK active during a stalled printer
    rra
    jr c,cenxb_wait_for_ready_line
    rst $08
    ld (de),a

cenxb_wait_for_ready_line:
    in a,($5F)                                 ; poll the alternate ready/acknowledge line
    bit 2,a
    jr z,cenxb_wait_for_ready_or_break
    ld a,b
    out ($3F),a                                ; latch the accepted byte on printer data port B
    ret
