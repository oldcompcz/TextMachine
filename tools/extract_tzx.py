#!/usr/bin/env python3
"""Extract Spectrum header/data pairs from the preserved standard-speed TZX."""
from __future__ import annotations

import argparse
import json
import shutil
from pathlib import Path


def xor_checksum(block: bytes) -> int:
    value = 0
    for byte in block:
        value ^= byte
    return value


def safe_name(raw: bytes) -> str:
    name = raw.decode("latin-1").rstrip(" ")
    return name.replace("/", "_").replace("\\", "_") or "unnamed"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()

    data = args.source.read_bytes()
    if len(data) < 10 or data[:8] != b"ZXTape!\x1a":
        raise SystemExit("not a TZX file")

    shutil.rmtree(args.output, ignore_errors=True)
    args.output.mkdir(parents=True)

    pos = 10
    block_number = 0
    pending: dict[str, object] | None = None
    records: list[dict[str, object]] = []
    text_blocks: list[str] = []

    while pos < len(data):
        block_number += 1
        block_id = data[pos]
        pos += 1

        if block_id == 0x30:  # Text description.
            length = data[pos]
            pos += 1
            text_blocks.append(data[pos:pos + length].decode("latin-1"))
            pos += length
            continue

        if block_id != 0x10:
            raise SystemExit(f"unsupported TZX block ${block_id:02X} at block {block_number}")

        if pos + 4 > len(data):
            raise SystemExit("truncated standard-speed block header")
        pause_ms = int.from_bytes(data[pos:pos + 2], "little")
        length = int.from_bytes(data[pos + 2:pos + 4], "little")
        pos += 4
        block = data[pos:pos + length]
        pos += length
        if len(block) != length:
            raise SystemExit(f"truncated TZX block {block_number}")
        if length < 2 or xor_checksum(block) != 0:
            raise SystemExit(f"invalid Spectrum checksum in TZX block {block_number}")

        if block[0] == 0x00 and length == 19:
            pending = {
                "block_number": block_number,
                "type": block[1],
                "name": safe_name(block[2:12]),
                "declared_length": int.from_bytes(block[12:14], "little"),
                "parameter_1": int.from_bytes(block[14:16], "little"),
                "parameter_2": int.from_bytes(block[16:18], "little"),
                "pause_ms": pause_ms,
            }
            continue

        if block[0] != 0xFF or pending is None:
            raise SystemExit(f"orphan/nonstandard Spectrum data block {block_number}")

        payload = block[1:-1]
        declared = int(pending["declared_length"])
        if len(payload) != declared:
            raise SystemExit(
                f"length mismatch for {pending['name']!r}: header {declared}, data {len(payload)}"
            )
        filename = f"{int(pending['block_number']):03d}_{pending['name']}_{int(pending['type'])}.bin"
        (args.output / filename).write_bytes(payload)
        records.append({**pending, "data_block_number": block_number, "file": filename, "bytes": len(payload)})
        pending = None

    if pending is not None:
        raise SystemExit("TZX ends after a header without its data block")

    manifest = {
        "format": "TextMachine TZX extraction v1",
        "source": args.source.name,
        "tzx_version": f"{data[8]}.{data[9]}",
        "text_blocks": text_blocks,
        "files": records,
        "file_count": len(records),
    }
    (args.output / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"{args.source.name}: {len(records)} files, all checksums and lengths valid")


if __name__ == "__main__":
    main()
