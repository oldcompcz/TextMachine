# Font Editor utility

The two-byte `fe UTH` file contains `$0FA0`, so the 4,000-byte `fe UTL` utility loads at `$EE48`. `src/utilities/font_editor_ee48_fde7.asm` represents the complete utility and rebuilds it byte for byte.

## Resident fonts

TextMachine keeps four `$0600`-byte fonts at `$5E00`, `$6400`, `$6A00` and `$7000`. Each font contains 128 glyphs of twelve raster rows. Font Editor modifies these resident glyphs directly, so edits remain visible after returning to the main editor.

## Panel and input model

The utility maintains a 32×24 logical panel shadow and maps panel selectors to editor operations. Cursor motion uses 8.8 fixed-point state, acceleration and repeat delay. LEFT, RIGHT, DOWN, UP, F1 and F2 are six configurable Spectrum keyboard-matrix bindings.

A private sixteen-entry deferred-write queue batches scattered panel updates without using the live return stack. Each four-byte record is deliberately arranged for `POP AF`, `POP HL` and `LD (HL),A`.

## Glyph operations

The operation tables cover circular shifts in four directions, horizontal and vertical mirrors, inversion, clearing, ROM restoration, copy/paste, whole-font mode and copying to any of the four resident slots. F1 sets a pixel in the magnified 8×12 grid; F2 clears it. The live preview renders normal, bold, italic and bold-italic forms.

ROM restoration includes the Czech and Slovak diacritic synthesis path rather than limiting restoration to the 96 printable ROM glyphs. Whole-font mode applies the selected transform to all 128 glyphs while preserving the panel and current-font contracts.
