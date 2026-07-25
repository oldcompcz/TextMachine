# Source tree

The authoritative source is `src/core/textmachine_core.asm`. It includes nine address-ordered modules and emits the complete D80 editor core in one symbol space.

Printer overlays and communication additions are independent modules under `src/drivers/`. They intentionally share the fixed installation address. The Font Editor is independent because TextMachine loads utilities at the top of available RAM. Installer programs are represented as readable token-aware BASIC sources; their compiled payloads are verified against both preserved media families.

The publication repository deliberately omits recovery scripts, temporary analysis, review ledgers, progress reports and iteration release notes.
