#!/usr/bin/env python3
"""Inspect, extract and verify the MDOS filesystem used by TextMachine D80 images.

The format is not PC FAT12. MDOS stores one five-sector FAT and restarts the
12-bit packing in every 512-byte FAT sector. Each FAT sector contains 341
entries: 170 pairs and one final even entry. In a pair the middle byte stores
high(even) in its high nibble and high(odd) in its low nibble.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import struct
from dataclasses import asdict, dataclass
from pathlib import Path

SECTOR_SIZE = 512
FAT_START_SECTOR = 1
FAT_SECTORS = 5
DIRECTORY_START_SECTOR = 6
DIRECTORY_SECTORS = 8
DIRECTORY_ENTRIES = DIRECTORY_SECTORS * SECTOR_SIZE // 32
ENTRIES_PER_FAT_SECTOR = 341


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def fat12_get(fat: bytes, sector_number: int) -> int:
    fat_sector = sector_number // ENTRIES_PER_FAT_SECTOR
    local = sector_number % ENTRIES_PER_FAT_SECTOR
    if not 0 <= fat_sector < FAT_SECTORS:
        raise IndexError(f"sector {sector_number} lies outside the five-sector MDOS FAT")
    base = fat_sector * SECTOR_SIZE + (local // 2) * 3
    if local & 1:
        return fat[base + 2] | ((fat[base + 1] & 0x0F) << 8)
    return fat[base] | ((fat[base + 1] & 0xF0) << 4)


@dataclass
class DirectoryEntry:
    index: int
    type_byte: int
    type: str
    name: str
    length: int
    parameter1: int
    parameter2: int
    first_sector: int
    attributes: int
    sectors: list[int]
    eof_marker: int | None
    status: str
    sha256: str
    output_file: str


def safe_name(name: str) -> str:
    value = "".join(c if c.isalnum() or c in "._-" else "_" for c in name)
    return value or "NONAME"


def parse_image(image_path: Path, output_dir: Path | None = None) -> tuple[dict, list[DirectoryEntry]]:
    image = image_path.read_bytes()
    if len(image) != 80 * 2 * 9 * SECTOR_SIZE:
        raise ValueError(f"unexpected D80 length: {len(image)}")

    boot = image[:SECTOR_SIZE]
    fat = image[FAT_START_SECTOR * SECTOR_SIZE:(FAT_START_SECTOR + FAT_SECTORS) * SECTOR_SIZE]
    total_sectors = len(image) // SECTOR_SIZE

    metadata = {
        "image": image_path.name,
        "size": len(image),
        "sha256": sha256(image),
        "tracks": boot[178],
        "sectors_per_track": boot[179],
        "flags": boot[177],
        "disk_name": boot[192:202].split(b"\0", 1)[0].decode("latin1"),
        "disk_id_hex": boot[202:204].hex(),
        "signature": boot[204:208].decode("latin1", "replace"),
        "fat_fold_nibbles": [fat[n * SECTOR_SIZE + 511] & 0x0F for n in range(FAT_SECTORS)],
    }

    if output_dir:
        output_dir.mkdir(parents=True, exist_ok=True)

    entries: list[DirectoryEntry] = []
    claimed: dict[int, int] = {}
    directory_offset = DIRECTORY_START_SECTOR * SECTOR_SIZE

    for index in range(DIRECTORY_ENTRIES):
        raw_entry = image[directory_offset + index * 32:directory_offset + (index + 1) * 32]
        type_byte = raw_entry[0]
        if type_byte in (0x00, 0xE5):
            continue

        type_name = chr(type_byte) if 32 <= type_byte < 127 else f"0x{type_byte:02X}"
        name = raw_entry[1:11].split(b"\0", 1)[0].decode("latin1", "replace")
        length = struct.unpack_from("<H", raw_entry, 11)[0] | (raw_entry[21] << 16)
        parameter1 = struct.unpack_from("<H", raw_entry, 13)[0]
        parameter2 = struct.unpack_from("<H", raw_entry, 15)[0]
        first_sector = struct.unpack_from("<H", raw_entry, 17)[0]
        attributes = raw_entry[20]

        chain: list[int] = []
        seen: set[int] = set()
        payload = bytearray()
        eof_marker: int | None = None
        status = "ok"

        if length == 0:
            status = "empty" if first_sector == 0xC00 else f"empty-with-marker-{first_sector:03X}"
        else:
            current = first_sector
            while True:
                if current in seen:
                    status = f"loop-at-{current:03X}"
                    break
                if not 0 <= current < total_sectors:
                    status = f"sector-out-of-range-{current:03X}"
                    break
                if current in claimed:
                    status = f"cross-linked-with-entry-{claimed[current]}-at-{current:03X}"
                    break

                seen.add(current)
                claimed[current] = index
                chain.append(current)
                payload.extend(image[current * SECTOR_SIZE:(current + 1) * SECTOR_SIZE])
                next_value = fat12_get(fat, current)

                if 0xE00 <= next_value <= 0xFFF:
                    eof_marker = next_value
                    expected_remainder = length % SECTOR_SIZE
                    actual_remainder = next_value - 0xE00
                    if actual_remainder != expected_remainder:
                        status = (
                            f"EOF-remainder-{actual_remainder}-does-not-match-"
                            f"length-remainder-{expected_remainder}"
                        )
                    break
                if next_value in (0x000, 0xC00, 0xDDD, 0xDFF):
                    status = f"unexpected-FAT-value-{next_value:03X}"
                    break
                current = next_value
                if len(chain) > total_sectors:
                    status = "chain-too-long"
                    break

        content = bytes(payload[:length])
        output_file = f"{index:03d}_{type_name}_{safe_name(name)}.bin"
        if output_dir:
            (output_dir / output_file).write_bytes(content)

        entries.append(DirectoryEntry(
            index=index,
            type_byte=type_byte,
            type=type_name,
            name=name,
            length=length,
            parameter1=parameter1,
            parameter2=parameter2,
            first_sector=first_sector,
            attributes=attributes,
            sectors=chain,
            eof_marker=eof_marker,
            status=status,
            sha256=sha256(content),
            output_file=output_file,
        ))

    return metadata, entries


def write_reports(output_dir: Path, metadata: dict, entries: list[DirectoryEntry]) -> None:
    manifest = {"metadata": metadata, "files": [asdict(entry) for entry in entries]}
    (output_dir / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    with (output_dir / "manifest.csv").open("w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow([
            "index", "type", "name", "length", "parameter1", "parameter2",
            "first_sector", "sector_count", "eof_marker", "status", "sha256", "output_file",
        ])
        for entry in entries:
            writer.writerow([
                entry.index, entry.type, entry.name, entry.length, entry.parameter1,
                entry.parameter2, entry.first_sector, len(entry.sectors),
                "" if entry.eof_marker is None else f"0x{entry.eof_marker:03X}",
                entry.status, entry.sha256, entry.output_file,
            ])


def decompose(image_path: Path, output_dir: Path) -> None:
    image = image_path.read_bytes()
    output_dir.mkdir(parents=True, exist_ok=True)
    (output_dir / "boot.bin").write_bytes(image[:SECTOR_SIZE])
    (output_dir / "fat.bin").write_bytes(
        image[FAT_START_SECTOR * SECTOR_SIZE:(FAT_START_SECTOR + FAT_SECTORS) * SECTOR_SIZE]
    )
    (output_dir / "directory.bin").write_bytes(
        image[DIRECTORY_START_SECTOR * SECTOR_SIZE:
              (DIRECTORY_START_SECTOR + DIRECTORY_SECTORS) * SECTOR_SIZE]
    )
    (output_dir / "data-region.bin").write_bytes(
        image[(DIRECTORY_START_SECTOR + DIRECTORY_SECTORS) * SECTOR_SIZE:]
    )
    recipe = {
        "image_name": image_path.name,
        "sha256": sha256(image),
        "parts": ["boot.bin", "fat.bin", "directory.bin", "data-region.bin"],
    }
    (output_dir / "rebuild.json").write_text(json.dumps(recipe, indent=2), encoding="utf-8")


def rebuild(parts_dir: Path, output_path: Path) -> None:
    recipe = json.loads((parts_dir / "rebuild.json").read_text(encoding="utf-8"))
    image = b"".join((parts_dir / name).read_bytes() for name in recipe["parts"])
    actual = sha256(image)
    if actual != recipe["sha256"]:
        raise ValueError(f"rebuilt SHA-256 {actual} does not match expected {recipe['sha256']}")
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_bytes(image)


def main() -> None:
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)

    extract_parser = sub.add_parser("extract")
    extract_parser.add_argument("image", type=Path)
    extract_parser.add_argument("output", type=Path)

    verify_parser = sub.add_parser("verify")
    verify_parser.add_argument("image", type=Path)

    decompose_parser = sub.add_parser("decompose")
    decompose_parser.add_argument("image", type=Path)
    decompose_parser.add_argument("output", type=Path)

    rebuild_parser = sub.add_parser("rebuild")
    rebuild_parser.add_argument("parts", type=Path)
    rebuild_parser.add_argument("output", type=Path)

    args = parser.parse_args()
    if args.command == "extract":
        metadata, entries = parse_image(args.image, args.output)
        write_reports(args.output, metadata, entries)
        bad = [entry for entry in entries if entry.status not in ("ok", "empty")]
        print(f"{args.image.name}: {len(entries)} live files, {len(bad)} chain errors")
        if bad:
            raise SystemExit(1)
    elif args.command == "verify":
        metadata, entries = parse_image(args.image)
        bad = [entry for entry in entries if entry.status not in ("ok", "empty")]
        print(json.dumps(metadata, indent=2))
        print(f"live files: {len(entries)}; invalid chains: {len(bad)}")
        if bad:
            for entry in bad:
                print(entry.index, entry.name, entry.status)
            raise SystemExit(1)
    elif args.command == "decompose":
        decompose(args.image, args.output)
    elif args.command == "rebuild":
        rebuild(args.parts, args.output)
        print(f"rebuilt {args.output}")


if __name__ == "__main__":
    main()
