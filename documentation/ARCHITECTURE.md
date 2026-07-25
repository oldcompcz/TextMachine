# Architecture

TextMachine is divided into a resident asset area, a reusable editor framework, the application executive, an installable printer slot and persistent document state.

The framework supplies compact panel streams, normalized keyboard input, 32- and 64-column screen rendering, cursor overlays, active-line expansion/compression and generic document splicing. The application layer maps the menu system onto line, block, style, file, illustration and page-print transactions. External media operations cross into the tokenized BASIC loader through a saved-stack protocol and return to the machine-code editor without reinitializing its state.

The document is held as a compact stream of variable-length lines. A line is expanded into a 64-cell active buffer while it is edited, then recompressed when the cursor leaves it. Style changes are embedded control codes; runs of spaces are compacted into bytes at or above `$BF`. The fixed `.TMF` prefix contains tabs, marks, illustrations, header/footer text and page parameters.

Printing builds a twelve-scanline raster band, composites styled text and any ScreenMachine illustration slice, then sends the band through the installed printer overlay. The printer slot is deliberately fixed at `$B66C-$BB7F`, allowing the installer to replace the complete backend without moving the editor.
