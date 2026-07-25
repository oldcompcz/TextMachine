  ; TextMachine 3.0D — complete resident core
  ; Modules follow the runtime memory map: resident assets, framework,
  ; BASIC bridge, editor application, printer slot and persistent TMF state.

include "00_resident_assets_7600_84ff.asm"
include "10_framework_vectors_8500_8577.asm"
include "20_framework_ui_data_8578_8765.asm"
include "30_basic_bridge_8766_88d6.asm"
include "40_framework_core_88d7_a027.asm"
include "50_application_vectors_a028_a0bd.asm"
include "60_application_core_a0be_b66b.asm"
include "70_printer_slot_b66c_bb7f.asm"
include "80_tail_data_bb80_bfa7.asm"
