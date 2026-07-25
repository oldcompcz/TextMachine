# Extracted reference payloads

This directory contains deterministic inventories and payloads extracted from the frozen TZX and D80 images. The build uses them as independent references for source equality and exact media reconstruction.

Each D80 directory contains the live MDOS files plus a `layout/` decomposition of the complete image. The TZX directory contains logical Spectrum files plus a block-level `layout/` decomposition. These are archival inputs, not generated build products.
