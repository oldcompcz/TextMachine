# Optional `Pics / Delete all` maintenance patch

This patch is **not part of the byte-exact preservation build**. TextMachine
3.0D's historical routine at `$B2EB` shifts the 512-byte illustration table by
one byte instead of clearing it. The replacement occupies the same fourteen
bytes and genuinely clears all 32 records.

Historical bytes:

```text
2A 60 94 54 5D 23 01 FF 01 36 00 ED B0 C9
```

Patched bytes:

```text
2A 60 94 36 00 54 5D 13 01 FF 01 ED B0 C9
```

Apply it to a core loaded at `$7600`:

```sh
python3 apply_patch.py Tm30-core.bin Tm30-core-fixed.bin
```

Apply it to a complete 25,000-byte installed image loaded at `$5E00`:

```sh
python3 apply_patch.py Tm30-installed.bin Tm30-installed-fixed.bin --origin 0x5E00
```

The recovery bundle also builds patched core, TAP/TZX and prepared D80 examples.
Those are explicitly maintenance outputs and must not be mistaken for original
historical media.
