# Tools

The normal entry point is `build.py`. Supporting tools provide:

- dependency-free Z80 assembly (`rawasm.py`);
- exact token-aware ZX BASIC compilation (`zx_basic.py`);
- MDOS D80 extraction and reconstruction (`mdos.py`);
- TZX logical extraction and exact block reconstruction (`extract_tzx.py`, `tzx.py`);
- fail-closed publication-tree auditing (`verify_repository.py`).

All tools use only the Python standard library.
