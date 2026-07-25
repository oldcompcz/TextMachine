#!/usr/bin/env python3
"""Build and verify the complete TextMachine publication repository."""
from __future__ import annotations

import csv
import hashlib
import json
import shutil
import sys
from pathlib import Path

from mdos import parse_image, rebuild as rebuild_d80, write_reports
from rawasm import assemble
from tzx import rebuild as rebuild_tzx
from zx_basic import compile_exact_source

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
EXPECTED = json.loads((ROOT / "extracted/expected-hashes.json").read_text(encoding="utf-8"))


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def asm(source: str, output: str) -> None:
    target = BUILD / "bin" / output
    target.parent.mkdir(parents=True, exist_ok=True)
    low, high = assemble(ROOT / source, target)
    print(f"assembled {target.relative_to(ROOT)}: {target.stat().st_size} bytes, ${low:04X}-${high-1:04X}")


def extract_tzx(source: Path, output: Path) -> None:
    data = source.read_bytes()
    if len(data) < 10 or data[:8] != b"ZXTape!\x1a":
        raise SystemExit("not a TZX file")
    shutil.rmtree(output, ignore_errors=True)
    output.mkdir(parents=True)
    pos = 10
    block_number = 0
    pending: dict[str, object] | None = None
    records: list[dict[str, object]] = []
    text_blocks: list[str] = []

    def checksum(block: bytes) -> int:
        value = 0
        for byte in block:
            value ^= byte
        return value

    def safe_name(raw: bytes) -> str:
        name = raw.decode("latin-1").rstrip(" ")
        return name.replace("/", "_").replace("\\", "_") or "unnamed"

    while pos < len(data):
        block_number += 1
        block_id = data[pos]
        pos += 1
        if block_id == 0x30:
            length = data[pos]
            pos += 1
            text_blocks.append(data[pos:pos + length].decode("latin-1"))
            pos += length
            continue
        if block_id != 0x10:
            raise SystemExit(f"unsupported TZX block ${block_id:02X}")
        pause_ms = int.from_bytes(data[pos:pos + 2], "little")
        length = int.from_bytes(data[pos + 2:pos + 4], "little")
        pos += 4
        block = data[pos:pos + length]
        pos += length
        if len(block) != length or length < 2 or checksum(block) != 0:
            raise SystemExit(f"invalid TZX block {block_number}")
        if block[0] == 0 and length == 19:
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
            raise SystemExit(f"orphan TZX data block {block_number}")
        payload = block[1:-1]
        if len(payload) != int(pending["declared_length"]):
            raise SystemExit(f"TZX length mismatch for {pending['name']}")
        filename = f"{int(pending['block_number']):03d}_{pending['name']}_{int(pending['type'])}.bin"
        (output / filename).write_bytes(payload)
        records.append({**pending, "data_block_number": block_number, "file": filename, "bytes": len(payload)})
        pending = None
    manifest = {
        "format": "TextMachine TZX extraction v1",
        "source": source.name,
        "tzx_version": f"{data[8]}.{data[9]}",
        "text_blocks": text_blocks,
        "files": records,
        "file_count": len(records),
    }
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


def same_tree(reference: Path, actual: Path) -> None:
    def files(root: Path) -> dict[str, str]:
        result = {}
        for path in root.rglob("*"):
            if not path.is_file():
                continue
            relative = path.relative_to(root).as_posix()
            if relative.startswith("layout/") or path.name == "README.md":
                continue
            result[relative] = sha(path)
        return result
    left, right = files(reference), files(actual)
    if left != right:
        missing = sorted(set(left) - set(right))
        extra = sorted(set(right) - set(left))
        changed = sorted(name for name in set(left) & set(right) if left[name] != right[name])
        raise SystemExit(f"extracted-tree mismatch for {reference.name}: missing={missing}, extra={extra}, changed={changed}")


def apply_maintenance_patch(medium: str) -> None:
    recipe = json.loads((ROOT / "src/patches/delete-all-fix/patch.json").read_text(encoding="utf-8"))
    source = BUILD / "bin" / f"textmachine-core-{medium}.bin"
    output = BUILD / "bin" / f"textmachine-core-{medium}-delete-all-fix.bin"
    data = bytearray(source.read_bytes())
    offset = 0xB2EB - 0x7600
    old = bytes.fromhex(recipe["old_bytes"])
    new = bytes.fromhex(recipe["new_bytes"])
    if data[offset:offset + len(old)] != old:
        raise SystemExit(f"maintenance patch source mismatch for {medium}")
    data[offset:offset + len(new)] = new
    output.write_bytes(data)
    expected = recipe["expected_patched_core_sha256"][medium]
    if sha(output) != expected:
        raise SystemExit(f"maintenance variant hash mismatch for {medium}")


def main() -> None:
    shutil.rmtree(BUILD, ignore_errors=True)
    (BUILD / "bin").mkdir(parents=True)

    asm("src/core/textmachine_core.asm", "textmachine-core-d80.bin")
    tape = bytearray((BUILD / "bin/textmachine-core-d80.bin").read_bytes())
    with (ROOT / "src/patches/tape-core.csv").open(newline="", encoding="utf-8") as handle:
        for row in csv.DictReader(handle):
            offset = int(row["offset"])
            tape_bytes = bytes.fromhex(row["left_hex"])
            d80_bytes = bytes.fromhex(row["right_hex"])
            if tape[offset:offset + len(d80_bytes)] != d80_bytes:
                raise SystemExit(f"cassette substitution source mismatch at {offset}")
            tape[offset:offset + len(d80_bytes)] = tape_bytes
    (BUILD / "bin/textmachine-core-tape.bin").write_bytes(tape)

    asm("src/utilities/font_editor_ee48_fde7.asm", "font-editor.bin")
    modules = {
        "Tmbt01D.bin": "src/drivers/printers/Tmbt01D_b66c_bb7f.asm",
        "Tmbt01U.bin": "src/drivers/printers/Tmbt01U_b66c_bb7f.asm",
        "Tmgc01D.bin": "src/drivers/printers/Tmgc01D_b66c_bb7f.asm",
        "Tmgc01U.bin": "src/drivers/printers/Tmgc01U_b66c_bb7f.asm",
        "cenxA.bin": "src/drivers/communications/cenxA_b66c_b699.asm",
        "cenxB.bin": "src/drivers/communications/cenxB_b66c_b699.asm",
        "rs232.bin": "src/drivers/communications/rs232_b66c_b6bd.asm",
    }
    for output, source in modules.items():
        asm(source, output)

    for medium, name in (("d80", "TMINSTAL"), ("d80", "instal2"), ("tape", "TMINSTAL"), ("tape", "instal2")):
        source = (ROOT / f"src/basic/{medium}/{name}.zxbas").read_text(encoding="utf-8")
        (BUILD / "bin" / f"{medium}-{name}.bin").write_bytes(compile_exact_source(source))

    apply_maintenance_patch("d80")
    apply_maintenance_patch("tape")

    failures = []
    for name, expected in EXPECTED["historical_binaries"].items():
        actual = sha(BUILD / "bin" / name)
        print(("OK  " if actual == expected else "BAD ") + f"{name}: {actual}")
        if actual != expected:
            failures.append(name)
    if failures:
        raise SystemExit("historical binary mismatch: " + ", ".join(failures))

    media = BUILD / "media"
    media.mkdir(parents=True)
    rebuild_d80(ROOT / "extracted/d80-install/layout", media / "TextMachine-installation-rebuilt.d80")
    rebuild_d80(ROOT / "extracted/d80-run/layout", media / "TextMachine-run-rebuilt.d80")
    rebuild_tzx(ROOT / "extracted/tzx/layout", media / "TextMachine-distribution-rebuilt.tzx")
    comparisons = (
        (ROOT / "original/TextMachineInstall.d80", media / "TextMachine-installation-rebuilt.d80"),
        (ROOT / "original/TextMachineRun.d80", media / "TextMachine-run-rebuilt.d80"),
        (ROOT / "original/TextMachine.tzx", media / "TextMachine-distribution-rebuilt.tzx"),
    )
    for original, rebuilt in comparisons:
        if original.read_bytes() != rebuilt.read_bytes():
            raise SystemExit(f"media reconstruction mismatch: {original.name}")
        print(f"OK  exact media: {rebuilt.relative_to(ROOT)}")

    check = BUILD / "extracted-check"
    for image_name, directory in (("TextMachineInstall.d80", "d80-install"), ("TextMachineRun.d80", "d80-run")):
        output = check / directory
        metadata, entries = parse_image(ROOT / "original" / image_name, output)
        write_reports(output, metadata, entries)
    extract_tzx(ROOT / "original/TextMachine.tzx", check / "tzx")
    for name in ("d80-install", "d80-run", "tzx"):
        same_tree(ROOT / "extracted" / name, check / name)

    for name, expected in EXPECTED["original_media"].items():
        actual = sha(ROOT / "original" / name)
        if actual != expected:
            raise SystemExit(f"original-media hash mismatch for {name}: {actual}")

    report = {
        "schema": 1,
        "historical_binaries": len(EXPECTED["historical_binaries"]),
        "all_historical_binaries_exact": True,
        "media_reconstructed_exactly": ["TextMachine.tzx", "TextMachineInstall.d80", "TextMachineRun.d80"],
        "original_media_verified": len(EXPECTED["original_media"]),
        "extracted_reference_trees_verified": 3,
    }
    (BUILD / "build-report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
