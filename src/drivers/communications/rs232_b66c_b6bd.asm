; TextMachine 3.0D — RS-232 software transmitter
; Address range: $B66C-$B6BD (82 bytes)
; Historical module rs232; exact load range $B66C-$B6BD.
; Installs a timing-driven serial transmitter in Spectrum channel 3.
; Each character is complemented into a start/data/stop shift register;
; the code waits for the interface-ready input, disables interrupts for
; the eleven fixed-width bit cells, then returns both control ports idle.

org $B66C


rs232_install_channel_output:
    push bc
    pop hl
    ld bc,$0012
    add hl,bc
    ex de,hl
    ld bc,$000F
    ld hl,($5C4F)
    add hl,bc
    ld (hl),e
    inc hl
    ld (hl),d
    ret

rs232_output_byte:
    ld b,$0B
    cpl
    ld c,a
    ld a,$EF
    out ($EF),a                                ; establish the serial control-line state
    cpl
    out ($F7),a                                ; drive the serial line to its initial level
    ld hl,$000C
    ld d,h
    ld e,l

rs232_initial_bit_delay:
    dec de
    ld a,d
    or e
    jr nz,rs232_initial_bit_delay

rs232_wait_for_ready_input_or_break:
    ld a,$FE
    in a,($FE)                                 ; allow BREAK before timing becomes critical
    rra
    ret nc
    in a,($EF)                                 ; wait for the external ready input
    and $08
    jr z,rs232_wait_for_ready_input_or_break
    scf
    di                                         ; protect the timing-critical printer transaction

rs232_emit_next_serial_bit:
    adc a $00
    out ($F7),a                                ; emit the current start/data/stop bit
    ld d,h
    ld e,l

rs232_bit_cell_delay:
    dec de
    ld a,d
    or e
    jr nz,rs232_bit_cell_delay
    dec d
    xor a
    srl c
    djnz rs232_emit_next_serial_bit
    ei                                         ; restore interrupts after the printer transaction
    ld a,$01
    ld c,$EF
    ld b,$EE
    out ($F7),a                                ; return the serial data line idle
    out (c),b                                  ; restore the companion control latch
    ret
