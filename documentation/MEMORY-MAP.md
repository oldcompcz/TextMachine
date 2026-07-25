# Memory map

| Range | Size | Role |
|---|---:|---|
| `$7600-$84FF` | 3,840 | resident fonts, assets and display data |
| `$8500-$A027` | 6,952 | public framework vectors, UI data, BASIC bridge and framework core |
| `$A028-$B66B` | 5,700 | TextMachine application vectors and editor commands |
| `$B66C-$BB7F` | 1,300 | replaceable printer/communications overlay |
| `$BB80-$BFA7` | 1,064 | persistent document state and initial text |
| `$BFA8...` | dynamic | compact document stream and optional utility space |
| `$EE48-$FDE7` | 4,000 | Font Editor utility when loaded |

The complete D80 core occupies `$7600-$BFA7` and is 18,856 bytes. The cassette core has the same extent and differs at seven installer/medium-specific byte ranges.
