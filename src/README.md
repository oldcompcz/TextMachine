# Source tree

`core/textmachine_core.asm` is the authoritative whole-program entry. It assembles the complete `$7600-$BFA7` editor core in address order.

## Reading order

1. `core/textmachine_core.asm`
2. the nine modules included by that file
3. `drivers/printers/` and `drivers/communications/`
4. `utilities/font_editor_ee48_fde7.asm`
5. token-aware installer sources under `basic/`

## Directory map

```text
basic/                    exact D80 and tape installer BASIC sources
core/                     complete editor and shared framework
drivers/communications/  Centronics STROBE A/B and ZX Interface 1 RS-232
drivers/printers/        BT-100 and GAMACENTRUM printer overlays
patches/                  cassette substitutions and optional maintenance fix
utilities/                Font Editor utility
```

## Address-ordered core modules

| Range | Source | Purpose |
|---|---|---|
| `$7600-$84FF` | `00_resident_assets_7600_84ff.asm` | fonts, fixed assets and resident display data |
| `$8500-$8577` | `10_framework_vectors_8500_8577.asm` | public framework jump vectors |
| `$8578-$8765` | `20_framework_ui_data_8578_8765.asm` | panel streams, key maps and framework state |
| `$8766-$88D6` | `30_basic_bridge_8766_88d6.asm` | BASIC hand-off and external-file transactions |
| `$88D7-$A027` | `40_framework_core_88d7_a027.asm` | display, input and active-line editing framework |
| `$A028-$A0BD` | `50_application_vectors_a028_a0bd.asm` | editor service vectors |
| `$A0BE-$B66B` | `60_application_core_a0be_b66b.asm` | commands, document operations and layout |
| `$B66C-$BB7F` | `70_printer_slot_b66c_bb7f.asm` | installed printer slot |
| `$BB80-$BFA7` | `80_tail_data_bb80_bfa7.asm` | persistent `.TMF` state and initial document |

Keep fixed addresses, exported labels, self-modified fields and stack contracts stable unless the complete installed memory model is intentionally changed.
