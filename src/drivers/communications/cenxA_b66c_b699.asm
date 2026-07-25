; TextMachine 3.0D — Centronics interface A
; Address range: $B66C-$B699 (46 bytes)
; Historical module cenxA; exact load range $B66C-$B699.
; Installs the mode-1 Centronics-A byte transmitter in Spectrum channel 3.
; Printer data uses port $1F; the 8255 handshake is observed on port $5F,
; bit 6.  BREAK remains responsive while the interface is not ready.

org $B66C


cenxa_install_channel_output:
    push bc
    ld a,$A0
    out ($7F),a                                ; select the Centronics-A 8255 mode
    ld a,$0F
    out ($7F),a                                ; select the Centronics-A 8255 mode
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

cenxa_output_byte:
    ld b,a

cenxa_wait_for_ready_or_break:
    ld a,$FE
    in a,($FE)                                 ; keep BREAK active during a stalled printer
    rra
    jr c,cenxa_wait_for_ready_line
    rst $08
    ld (de),a

cenxa_wait_for_ready_line:
    in a,($5F)                                 ; poll the mode-1 ready/acknowledge line
    bit 6,a
    jr z,cenxa_wait_for_ready_or_break
    ld a,b
    out ($1F),a                                ; latch the accepted byte on printer data port A
    ret
