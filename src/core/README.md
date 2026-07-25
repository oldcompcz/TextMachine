# TextMachine main core

`textmachine_core.asm` is the authoritative whole-program entry. It assembles the complete `$7600-$BFA7` D80 core from nine address-ordered modules in one symbol space and contains no binary includes.

The source uses prose before transactions and concise line-end comments for local intent, invariants and non-obvious state transfers. Fixed strings, tables, mutable operands and reserved storage remain explicitly typed data. The cassette core is derived by the seven documented substitutions in `../patches/tape-core.csv`.
