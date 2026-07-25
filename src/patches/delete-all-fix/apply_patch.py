#!/usr/bin/env python3
"""Apply the optional Pics/Delete all fix to a TextMachine binary image."""
from __future__ import annotations
import argparse, hashlib, json
from pathlib import Path

ADDRESS = 0xB2EB
OLD = bytes.fromhex("2a6094545d2301ff013600edb0c9")
NEW = bytes.fromhex("2a60943600545d1301ff01edb0c9")

def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()

def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("input", type=Path)
    ap.add_argument("output", type=Path)
    ap.add_argument("--origin", type=lambda value: int(value, 0), default=0x7600)
    args = ap.parse_args()
    data = bytearray(args.input.read_bytes())
    offset = ADDRESS - args.origin
    if offset < 0 or offset + len(OLD) > len(data):
        raise SystemExit(f"patch address ${ADDRESS:04X} is outside the supplied image")
    actual = bytes(data[offset:offset + len(OLD)])
    if actual == NEW:
        raise SystemExit("input already contains the maintenance patch")
    if actual != OLD:
        raise SystemExit(f"unexpected bytes at offset ${offset:04X}: {actual.hex()}")
    data[offset:offset + len(NEW)] = NEW
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(data)
    print(json.dumps({
        "input": str(args.input), "output": str(args.output),
        "origin_hex": f"{args.origin:04X}", "address_hex": f"{ADDRESS:04X}",
        "old_bytes": OLD.hex(), "new_bytes": NEW.hex(),
        "input_sha256": sha(args.input.read_bytes()), "output_sha256": sha(bytes(data)),
    }, indent=2))

if __name__ == "__main__":
    main()
