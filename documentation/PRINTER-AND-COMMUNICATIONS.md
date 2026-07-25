# Printer and communications additions

The installer writes one complete 1,300-byte printer overlay into `$B66C-$BB7F` and may add a smaller communications routine at the beginning of the same region.

Preserved complete overlays:

- BT-100 / Didaktik;
- BT-100 / UR4;
- GAMACENTRUM 01 / Didaktik;
- GAMACENTRUM 01 / UR4.

Preserved communications modules:

- Centronics STROBE A;
- Centronics STROBE B;
- ZX Interface 1 RS-232.

The sources name the runtime ABI, raster conversion, READY polling, strobe phases, stack relocation and abort paths. Deliberate byte-overlapping entry points are documented rather than normalized into conventional routines.
