# Build and media reconstruction

Run:

```sh
python3 tools/build.py
```

or `make build`. Python 3.10 or newer is sufficient; no external assembler or package is required.

The build:

1. assembles the complete D80 core;
2. derives the cassette core through the seven documented substitutions;
3. assembles the Font Editor, four complete printer overlays and three communications modules;
4. compiles the four installer BASIC payloads exactly;
5. verifies all fourteen historical SHA-256 fingerprints;
6. applies and verifies the optional `Pics / Delete all` maintenance variant without altering the preservation build;
7. reconstructs the original TZX and both D80 images from frozen structural decompositions;
8. extracts the original media again and compares every logical payload with `extracted/`;
9. runs the publication-tree audit.

Generated products are written only below `build/`.
