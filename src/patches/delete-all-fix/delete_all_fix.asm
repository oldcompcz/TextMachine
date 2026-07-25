; Optional TextMachine 3.0D maintenance patch
; Address: $B2EB-$B2F8 (14 bytes, same length as the historical routine)
;
; The preservation source intentionally retains the original backwards copy,
; which shifts the picture table by one byte. This replacement seeds the first
; byte with zero and propagates it forward through all 512 bytes.

org $B2EB

delete_all_illustrations_fixed:
    ld hl,($9460)              ; beginning of the 32 x 16-byte picture table
    ld (hl),$00                ; seed the fill value
    ld d,h
    ld e,l
    inc de                     ; destination follows the zero seed
    ld bc,$01FF                ; propagate through the remaining 511 bytes
    ldir
    ret
