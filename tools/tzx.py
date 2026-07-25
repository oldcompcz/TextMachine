#!/usr/bin/env python3
"""Exact block-level reconstruction of the preserved TextMachine TZX."""
from __future__ import annotations
import argparse, hashlib, json
from pathlib import Path

def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

def rebuild(parts: Path, output: Path) -> None:
    recipe=json.loads((parts/'rebuild.json').read_text(encoding='utf-8'))
    data=bytearray((parts/recipe['header']).read_bytes())
    for block in recipe['blocks']:
        data.extend((parts/block['file']).read_bytes())
    actual=hashlib.sha256(data).hexdigest()
    if len(data)!=recipe['size'] or actual!=recipe['sha256']:
        raise SystemExit(f'TZX reconstruction mismatch: size={len(data)} sha256={actual}')
    output.parent.mkdir(parents=True,exist_ok=True); output.write_bytes(data)

def main() -> None:
    ap=argparse.ArgumentParser(); ap.add_argument('parts',type=Path); ap.add_argument('output',type=Path)
    a=ap.parse_args(); rebuild(a.parts,a.output); print(f'rebuilt {a.output}')
if __name__=='__main__': main()
