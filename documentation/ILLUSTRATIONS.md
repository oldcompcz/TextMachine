# ScreenMachine illustration editing and composition

TextMachine treats an illustration as a reference to a ScreenMachine screen,
not as bitmap data embedded in the document.  The `.TMF` header stores placement
records.  Printing loads the named 6,912-byte screen only when the first row of
a placement is reached, then copies the selected full, half or quarter region
into the print raster one 12-dot text line at a time.

This arrangement explains three visible properties described by the manual:

- up to 32 illustrations can be placed without consuming text memory for their
  pixels;
- one ScreenMachine file can hold two half-screen or four quarter-screen images;
- picture pixels take priority over text only inside the reserved rectangle.

## The 16-byte placement record

The `.TMF` header contains 32 records at `$BBC8-$BDC7`.  The live editor reaches
them through the table pointer at `$9460`.

```text
+0       region selector, 0 = unused, 1..7 = ScreenMachine region
+1..+2   zero-based first document line, little endian
+3       inclusive last-line offset: 15 for full screen, 7 otherwise
+4       left logical text column
+5       width in 8-pixel bytes/text columns: 32 or 16
+6..+15  ten-byte, space-padded ScreenMachine base-name field
```

The record deliberately has no `SCR` suffix.  The printer slot owns a filename
object whose ten-byte cache is immediately followed by the fixed letters `SCR`.
The common BASIC bridge publishes only the first seven base bytes plus that
suffix.

Selector zero is the allocation bit.  Deleting one illustration therefore needs
only to clear byte `+0`; stale geometry and name bytes are harmless until the
slot is reused.

## Edit and allocation transaction

`Pics/Edit` first asks the line classifier whether the cursor is already inside
an illustration.  If so, it edits that record.  Otherwise it scans the 32 slots
in ascending order and takes the first selector-zero record.

A new record receives ten spaces in its base-name field.  The shared fixed-width
editor then edits those ten display bytes.  The external filename is still
limited to seven significant base characters by the BASIC bridge.

After the name is accepted, the seven-item region menu returns a selector.  A
compact geometry table supplies the record's vertical extent and width:

| Selector | Region | Source origin | Document lines | Width |
|---:|---|---:|---:|---:|
| 1 | full screen | `$4000` | 16 | 32 |
| 2 | upper half | `$4000` | 8 | 32 |
| 3 | lower half | `$4880` | 8 | 32 |
| 4 | upper-left quarter | `$4000` | 8 | 16 |
| 5 | upper-right quarter | `$4010` | 8 | 16 |
| 6 | lower-left quarter | `$4880` | 8 | 16 |
| 7 | lower-right quarter | `$4890` | 8 | 16 |

The requested left edge is clamped to `64-width`.  A 32-column picture inserted
at column 60 is stored at column 32; a 16-column picture is stored at column 48.
The upper-left line is copied from the current document-line counter.

Cancellation occurs before selector/geometry replacement.  As with other
fixed-width filename editors, characters already changed in the resident field
are not rolled back.

## Line classification and editor display

Every decoded document line receives a layout byte.  The bits used by this path
are:

```text
bit 0   the line contains transient display decoration
bit 1   physical page start
bit 2   selected Block line
bit 3   illustration continuation line
bit 4   illustration first line
```

The classifier compares the current line with every active placement's
inclusive range.  A matching record is published through `$94FF` for the screen
and printer continuations.

For all picture rows, style bit 7 is set across the stored column/width span,
which draws the inverse reservation rectangle without modifying the document
stream.  On the first row, the editor additionally writes the ten-byte base
name and a compact region marker into the decoded line.  These characters are
presentation only.  The active-line decoration routine clears and rebuilds them
after ordinary editing.  When the first picture row is serialized, the encoder
blanks this synthetic annotation span; continuation rows contain no synthetic
character bytes.

The same classification byte gives the printer an important distinction:

- bit 4 means this is the first 12-row slice, so select a source origin and check
  whether the `.SCR` file must be loaded;
- bit 3 means continue with the source pointer left by the preceding logical
  line.

## Print raster transaction

One physical TextMachine `Dline` contains two 12-dot logical lines.  The generic
printer slot builds it as a 24 × 64-byte linear raster at `$7600`.

For each logical line:

1. decode the compact document line into 64 character/style cells;
2. render all 64 styled glyphs through the shared 8×12 WYSIWYG renderer;
3. inspect the layout byte;
4. load or reuse the relevant ScreenMachine screen on a picture start;
5. overwrite the declared rectangle with twelve bitmap scanlines.

Rendering text first is deliberate.  The picture copy is the final compositor
stage, so it replaces text inside the rectangle but leaves bytes to its left and
right untouched.

### Screen source traversal

A Spectrum bitmap is not linear by scanline.  The source pointer begins at the
selector-specific address and advances with the shared Spectrum next-scanline
routine.  The destination is linear and advances by 64 bytes.

```text
repeat 12 times:
    copy record.width bytes from screen_source to band_line + record.left
    screen_source = next_spectrum_bitmap_scanline(screen_source)
    band_line += 64
```

After twelve rows, the source pointer is saved.  A continuation line therefore
picks up the next twelve bitmap rows without recomputing its origin.  Full-screen
placements consume 16 logical lines; halves and quarters consume eight.

## Filename cache and loading policy

On the first row, the record's ten name bytes are compared with the cache at
`$B7B0` while simultaneously replacing that cache.  Any difference invokes the
common LOAD service with:

```text
destination  $4000
length       $1B00
file object  ten cached bytes + "SCR"
```

An equal name leaves the existing screen in memory.  This is the mechanism that
makes four adjacent quarter records from one ScreenMachine file practical: only
the first placement performs external I/O.

Installation byte 34000 selects how the shared LOAD service treats the cached
name:

```text
0   load immediately from the name stored in the placement record
1   open the filename editor before LOAD
```

The first mode suits disks and RAM disks; the confirmation mode suits cassette
operation, where the user must already control tape positioning.

## `Pics/Delete all` preservation defect

The historical routine does not zero the 512-byte table.  It clears byte
`table+1`, then copies 511 bytes from `table+1` to `table`.  A populated table is
shifted left by one byte and loses its 16-byte record alignment.

The preservation source retains those exact bytes and explains the failure at
the instruction site.  The optional maintenance variant contains the explicit
512-byte clear.  Keeping the repair separate prevents a modern correction from
being mistaken for recovered historical behaviour.

## Executed evidence

The bounded Z80 scenarios cover:

- first-free allocation and full-table failure;
- geometry lookup and right-edge clamping for all seven selectors;
- automatic and confirmed filename paths;
- changed-name LOAD and same-name reuse;
- twelve-row raster copying for every full/half/quarter source;
- left/right sentinels around the copied rectangle;
- mixed styled text and picture composition in one physical print band;
- the historical `Delete all` result and the optional corrected variant.

Machine-readable results are under `analysis/picture-editor/`,
`analysis/illustrations/`, `analysis/file-operations/` and
`analysis/printing/`.
