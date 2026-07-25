# TextMachine `.TMF` document format

## Container boundary

TextMachine loads a document directly at `$BB80`. The 3.0D manual states that
the first 910 bytes form an extended header and that text begins at byte 910.
The recovered save/load code independently proves the same `$038E` boundary:

```text
file offset       memory          length       meaning
$0000-$038D       $BB80-$BF0D       910 bytes  persistent document header
$038E-...         $BF0E-...         variable   compact document stream
```

The header is not a generic operating-system header. It is a snapshot of the
editor state that must travel with the document: marks, tabulation, pictures,
page geometry, header/footer content and stream length.  Most of it is edited
in place; SAVE copies the live vertical-marker table and writes the two derived
length/index words immediately before transferring the contiguous arena.

## Recovered 910-byte header

| File offset | Memory | Size | Field |
|---:|---:|---:|---|
| `$000` | `$BB80` | 8 | four little-endian vertical marks, `Set #1` through `Set #4` |
| `$008` | `$BB88` | 64 | horizontal ruler: one byte per text column |
| `$048` | `$BBC8` | 512 | 32 illustration records × 16 bytes |
| `$248` | `$BDC8` | 60 | reserved pass-through snapshot; no active 3.0D fields reference it |
| `$284` | `$BE04` | 2 | saved last logical document-line index |
| `$286` | `$BE06` | 2 | total file length, including the 910-byte header |
| `$288` | `$BE08` | 5 | page-format values |
| `$28D` | `$BE0D` | 128 | 64 character/style cells for the page header |
| `$30D` | `$BE8D` | 128 | 64 character/style cells for the page footer |
| `$38D` | `$BF0D` | 1 | `$0D` sentinel |
| `$38E` | `$BF0E` | — | first serialized text token |

The 60-byte area is preserved as an indivisible compatibility snapshot. A fresh
scan of every decoded instruction found **no direct reference** to any address in
`$BDC8-$BE03`; the save/load path transfers it only because the complete 910-byte
header is persisted. Installation/manual documents contain the default pattern,
while the two demonstration files share the same non-default blob. Those bytes
may be stale data from an earlier build or a reserved extension, but they do not
participate in any recovered 3.0D document operation. Assigning subfields would
therefore be speculative.

## Vertical marks and horizontal ruler

The first eight bytes are four saved line numbers. They are the manual's
persistent `Set #1`–`Set #4` positions used by `Go to #1`–`Go to #4`.

The 64-byte ruler uses the following values in the recovered editor:

```text
$A9   ordinary column
$AA   tab stop
$AB   margin marker
```

`Switch tab` toggles `$A9/$AA` at the current column. `Reset tabs` restores the
interior ruler positions to `$A9`; the margin mechanism is managed separately.

## Illustration record

The table holds at most 32 ScreenMachine illustrations, matching the limit in
the manual. Each 16-byte record is:

```text
offset  size  meaning
0       1     format/selected ScreenMachine region
1       2     starting logical text line, little endian
3       1     last-line offset; 15 means sixteen occupied text lines
4       1     left text column
5       1     width in text columns
6       10    editable base-name field; `SCR` is supplied by printer slot `$B7BA`
```

The record does not store the letters `SCR`; those bytes are appended only when the BASIC `n$` value is prepared.

The seven accepted format codes select these Spectrum screen slices:

| Code | Region | Screen source | Text rows | Columns |
|---:|---|---:|---:|---:|
| 1 | full screen | `$4000` | 16 | 32 |
| 2 | top half | `$4000` | 8 | 32 |
| 3 | bottom half | `$4880` | 8 | 32 |
| 4 | top-left quarter | `$4000` | 8 | 16 |
| 5 | top-right quarter | `$4010` | 8 | 16 |
| 6 | bottom-left quarter | `$4880` | 8 | 16 |
| 7 | bottom-right quarter | `$4890` | 8 | 16 |

`demo2.TMF` contains two well-formed full-screen records:

```text
slot 0   line 12   column 0    width 32   demo2a
slot 1   line 40   column 28   width 32   demo2b
```

Other nonzero bytes in unused slots are retained as stale record contents, not
reported as active pictures unless format, geometry and filename all validate.

## Page settings

The five bytes at `$BE08` are now matched to both menu code and the manual:

```text
$BE08   H-T Space       blank 8-dot units after the page header
$BE09   T-F Space       blank 8-dot units before the page footer
$BE0A   Dlines          pairs of 12-dot text lines per page
$BE0B   1st page        first printed page number
$BE0C   Skip            blank 8-dot units between footer and next header
```

The page header and footer each use the same 64-cell representation as an
editor line. `#` is interpreted by the print path as a page-number placeholder.

## In-memory line representation

The active line is expanded into 64 two-byte cells:

```text
byte 0   character
byte 1   style/flags
```

The active line buffer starts at `$917F`. The serializer trims eligible trailing
spaces and writes a variable-length stream ending in `$0D`.

## Stream grammar

| Token | Meaning | Cells produced |
|---:|---|---:|
| `$0D` | end the logical line | 0 |
| `$00-$0F` | change the high style field | 0 |
| `$10-$1F` | change the low style field | 0 |
| `$20-$9F` | literal ASCII or Czech/Slovak character | 1 |
| `$A0-$BD` | expand one of 30 two-character dictionary entries at `$94C2` | 2 |
| `$BF-$FF` | emit `token-$BE` spaces | 1–65 |
| `$BE` | reserved/invalid in all supplied documents | — |

The manual explicitly documents `$BF` as one compressed space, `$C0` as two,
and `$C1` as three. The recovered decoder proves the general expression
`count = token - $BE`.

The manual publishes the Czech and Slovak meanings of `$80-$9F`. The binary
keeps those mappings in the selected language resource block rather than in the
serialized document itself.

## Validation outputs

All four preserved documents decode without an over-width line or a reserved
`$BE` token. Machine-readable results are in `analysis/tmf/`:

- `header-fields.csv`
- `vertical-markers.csv`
- `horizontal-ruler.csv`
- `illustrations.csv`
- `header-footer-cells.csv`
- `reserved-snapshot.csv` (`legacy-extension.csv` remains as a compatibility alias)
- `stream-events.csv`
- `decoded-lines.csv`
- `tmf-analysis.json`

See `FILE_TRANSACTION_AND_TMF_STATE.md` for the exact SAVE, CAT and destructive LOAD sequences.
