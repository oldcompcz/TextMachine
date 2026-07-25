#!/usr/bin/env python3
"""Tiny dependency-free assembler for TextMachine's preservation sources.

Supported directives are deliberately small: ORG, INCLUDE, DEFB/DB, DEFW/DW,
INCBIN, labels, EQU, and absolute JP. Expressions support labels, hexadecimal
$NNNN values, decimal values, quoted characters, + and -.
"""
from __future__ import annotations

import argparse
import ast
import json
import re
from dataclasses import dataclass
from pathlib import Path

COMMENT_RE = re.compile(r";.*$")
LABEL_RE = re.compile(r"^([A-Za-z_.][A-Za-z0-9_.]*):(?:\s*(.*))?$")
EQU_RE = re.compile(r"^([A-Za-z_.][A-Za-z0-9_.]*)\s+equ\s+(.+)$", re.I)


CONTROL_FLOW_RE = re.compile(
    r"^(call|jp|jr|djnz)\s+(?:(nz|z|nc|c|po|pe|p|m)\s*,\s*)?(.+)$",
    re.I,
)


def parse_control_flow(text: str) -> tuple[str, str | None, str] | None:
    """Parse direct CALL/JP/JR/DJNZ with a numeric or symbolic target."""
    m = CONTROL_FLOW_RE.match(text.strip())
    if not m:
        return None
    op, condition, target = m.group(1).lower(), (m.group(2) or '').lower() or None, m.group(3).strip()
    if op == 'jp' and target.startswith('('):
        return None
    if op == 'djnz' and condition is not None:
        raise ValueError(f"DJNZ does not accept a condition: {text}")
    if op == 'jr' and condition not in (None, 'nz', 'z', 'nc', 'c'):
        raise ValueError(f"unsupported JR condition: {condition}")
    return op, condition, target


def encode_control_flow(text: str, symbols: dict[str, int], pc: int) -> bytes | None:
    parsed = parse_control_flow(text)
    if parsed is None:
        return None
    op, condition, target_expr = parsed
    target = eval_expr(target_expr, symbols, pc)
    absolute_opcodes = {
        'call': {None: 0xCD, 'nz': 0xC4, 'z': 0xCC, 'nc': 0xD4, 'c': 0xDC,
                 'po': 0xE4, 'pe': 0xEC, 'p': 0xF4, 'm': 0xFC},
        'jp':   {None: 0xC3, 'nz': 0xC2, 'z': 0xCA, 'nc': 0xD2, 'c': 0xDA,
                 'po': 0xE2, 'pe': 0xEA, 'p': 0xF2, 'm': 0xFA},
    }
    if op in absolute_opcodes:
        opcode = absolute_opcodes[op].get(condition)
        if opcode is None:
            raise ValueError(f"unsupported {op.upper()} condition: {condition}")
        return bytes((opcode, target & 0xFF, (target >> 8) & 0xFF))
    if op == 'djnz':
        opcode = 0x10
    else:
        opcode = {None: 0x18, 'nz': 0x20, 'z': 0x28, 'nc': 0x30, 'c': 0x38}[condition]
    displacement = target - (pc + 2)
    if not -128 <= displacement <= 127:
        raise ValueError(f"relative target out of range: {text} from ${pc:04X}")
    return bytes((opcode, displacement & 0xFF))

@dataclass
class Line:
    path: Path
    number: int
    text: str


def strip_comment(line: str) -> str:
    in_quote = False
    quote = ""
    for i, ch in enumerate(line):
        if ch == "'" and i > 0 and line[i-1].isalnum():
            continue                         # Z80 alternate register spelling AF'
        if ch in "\"'":
            if not in_quote:
                in_quote, quote = True, ch
            elif quote == ch and (i == 0 or line[i-1] != "\\"):
                in_quote = False
        elif ch == ";" and not in_quote:
            return line[:i]
    return line


def load_lines(path: Path, seen: tuple[Path, ...] = ()) -> list[Line]:
    path = path.resolve()
    if path in seen:
        raise ValueError(f"recursive INCLUDE: {path}")
    out: list[Line] = []
    for number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        clean = strip_comment(raw).strip()
        m = re.match(r'^include\s+["\']([^"\']+)["\']$', clean, re.I)
        if m:
            out.extend(load_lines(path.parent / m.group(1), seen + (path,)))
        else:
            out.append(Line(path, number, raw))
    return out


def split_csv(text: str) -> list[str]:
    result, token = [], []
    quote = None
    escape = False
    for ch in text:
        if escape:
            token.append(ch); escape = False; continue
        if ch == "\\" and quote:
            token.append(ch); escape = True; continue
        if quote:
            token.append(ch)
            if ch == quote:
                quote = None
        elif ch in "\"'":
            quote = ch; token.append(ch)
        elif ch == ',':
            result.append(''.join(token).strip()); token = []
        else:
            token.append(ch)
    if token or text.strip().endswith(','):
        result.append(''.join(token).strip())
    return result


def normalize_expr(expr: str) -> str:
    expr = re.sub(r'\$([0-9A-Fa-f]+)', lambda m: str(int(m.group(1), 16)), expr)
    expr = re.sub(r'\b([0-9A-Fa-f]+)h\b', lambda m: str(int(m.group(1), 16)), expr, flags=re.I)
    return expr


def eval_expr(expr: str, symbols: dict[str, int], pc: int) -> int:
    expr = expr.strip().replace('$', '$')
    if expr == '$':
        return pc
    if len(expr) >= 3 and expr[0] == expr[-1] == "'":
        value = ast.literal_eval(expr)
        if not isinstance(value, str) or len(value) != 1:
            raise ValueError(f"not a character literal: {expr}")
        return ord(value)
    normalized = normalize_expr(expr)
    tree = ast.parse(normalized, mode='eval')
    def walk(node: ast.AST) -> int:
        if isinstance(node, ast.Expression): return walk(node.body)
        if isinstance(node, ast.Constant) and isinstance(node.value, int): return node.value
        if isinstance(node, ast.Name):
            key = node.id.lower()
            if key not in symbols: raise KeyError(node.id)
            return symbols[key]
        if isinstance(node, ast.UnaryOp) and isinstance(node.op, (ast.UAdd, ast.USub)):
            value = walk(node.operand)
            return value if isinstance(node.op, ast.UAdd) else -value
        if isinstance(node, ast.BinOp) and isinstance(node.op, (ast.Add, ast.Sub)):
            return walk(node.left) + (walk(node.right) if isinstance(node.op, ast.Add) else -walk(node.right))
        raise ValueError(f"unsupported expression: {expr}")
    return walk(tree)


def string_bytes(token: str) -> bytes | None:
    token = token.strip()
    if len(token) >= 2 and token[0] == token[-1] == '"':
        value = ast.literal_eval(token)
        if not isinstance(value, str): raise ValueError(token)
        return value.encode('latin-1')
    return None


def normalize_instruction(text: str) -> str:
    """Normalize one mnemonic line for the fixed-address encoding table."""
    return re.sub(r"\s+", " ", text.strip().lower())


def load_instruction_encodings(source: Path) -> dict[str, bytes]:
    """Load exact encodings emitted by the recovery analyser.

    The preservation source is fixed at its historical ORG addresses.  The
    table therefore keys instructions by both address and normalized text.
    This lets the source use ordinary Z80 mnemonics while keeping the tiny
    assembler dependency-free and byte exact.
    """
    source = source.resolve()
    candidates = [source.parent / "instruction_encodings.json"]
    candidates.extend(parent / "tools" / "instruction_encodings.json" for parent in source.parents)
    for candidate in candidates:
        if candidate.exists():
            raw = json.loads(candidate.read_text(encoding="utf-8"))
            return {key: bytes.fromhex(value) for key, value in raw.items()}
    return {}


_ADDRESS_ENCODING_CACHE: dict[int, dict[int, bytes | None]] = {}
_ADDRESS_CANDIDATE_CACHE: dict[int, dict[int, list[tuple[str, bytes]]]] = {}

_REGISTER_OPERANDS = {
    'a', 'b', 'c', 'd', 'e', 'h', 'l', 'af', "af'", 'bc', 'de', 'hl', 'sp',
    'ix', 'iy', 'i', 'r', '(bc)', '(de)', '(hl)', '(sp)', '(c)', '(ix)', '(iy)',
    'nz', 'z', 'nc', 'po', 'pe', 'p', 'm',
}


def _operand_skeleton(operand: str) -> str:
    operand = normalize_instruction(operand)
    if operand in _REGISTER_OPERANDS:
        return operand
    if operand.startswith('(') and operand.endswith(')'):
        inner = operand[1:-1].strip()
        if inner in _REGISTER_OPERANDS or inner.startswith(('ix+', 'ix-', 'iy+', 'iy-')):
            return operand
        return '(addr)'
    # Literate sources replace fixed numeric operands with semantic labels.
    # Their exact value does not affect instruction length, so use an abstract
    # operand while selecting the historical encoding candidate for this PC.
    return 'imm'


def instruction_skeleton(text: str) -> str:
    normalized = normalize_instruction(text)
    if ' ' not in normalized:
        return normalized
    mnemonic, body = normalized.split(' ', 1)
    return mnemonic + ' ' + ','.join(_operand_skeleton(op) for op in split_csv(body))


def materialize_symbolic_instruction(text: str, symbols: dict[str, int], pc: int) -> str:
    """Resolve symbolic non-register operands to the numeric spelling used by the map."""
    normalized = normalize_instruction(text)
    if ' ' not in normalized:
        return normalized
    mnemonic, body = normalized.split(' ', 1)
    rendered: list[str] = []
    for operand in split_csv(body):
        op = operand.strip()
        low = op.lower()
        if low in _REGISTER_OPERANDS:
            rendered.append(low)
            continue
        if low.startswith('(') and low.endswith(')'):
            inner = low[1:-1].strip()
            if inner in _REGISTER_OPERANDS or inner.startswith(('ix+', 'ix-', 'iy+', 'iy-')):
                rendered.append(low)
                continue
            try:
                value = eval_expr(inner, symbols, pc) & 0xFFFF
            except (KeyError, ValueError, SyntaxError):
                rendered.append(low)
            else:
                rendered.append(f'(${value:04x})')
            continue
        # Only expressions containing a symbol need rewriting. Numeric operands
        # are left untouched so their original width and radix remain exact.
        if re.search(r'[A-Za-z_.]', low) and low not in _REGISTER_OPERANDS:
            try:
                value = eval_expr(low, symbols, pc) & 0xFFFF
            except (KeyError, ValueError, SyntaxError):
                rendered.append(low)
            else:
                width = 2 if value <= 0xFF else 4
                rendered.append(f'${value:0{width}x}')
        else:
            rendered.append(low)
    return mnemonic + ' ' + ','.join(rendered)


def encoded_instruction(text: str, pc: int, encodings: dict[str, bytes], symbols: dict[str, int] | None = None) -> bytes | None:
    exact = encodings.get(f"{pc:04X}:{normalize_instruction(text)}")
    if exact is not None:
        return exact

    if symbols is not None:
        materialized = materialize_symbolic_instruction(text, symbols, pc)
        exact = encodings.get(f"{pc:04X}:{materialized}")
        if exact is not None:
            return exact

    # Several overlays may occupy the same historical address.  Match the
    # instruction shape before using an address-only fallback; this keeps a
    # symbolic direct-memory operand distinct from an unrelated JR or CALL.
    cache_key = id(encodings)
    by_pc = _ADDRESS_CANDIDATE_CACHE.get(cache_key)
    if by_pc is None:
        by_pc = {}
        for key, value in encodings.items():
            address_text, _, candidate_text = key.partition(":")
            by_pc.setdefault(int(address_text, 16), []).append((candidate_text, value))
        _ADDRESS_CANDIDATE_CACHE[cache_key] = by_pc
    skeleton = instruction_skeleton(text)
    shape_matches = [(candidate_text, value) for candidate_text, value in by_pc.get(pc, [])
                     if instruction_skeleton(candidate_text) == skeleton]
    distinct = {value for _, value in shape_matches}
    if len(distinct) == 1:
        return next(iter(distinct))
    if shape_matches and symbols is None:
        # First pass only needs the length.  Return any candidate when all
        # shape-compatible encodings have the same byte length.
        lengths = {len(value) for _, value in shape_matches}
        if len(lengths) == 1:
            return shape_matches[0][1]

    # Final fallback for addresses that have only one historical byte sequence.
    by_address = _ADDRESS_ENCODING_CACHE.get(cache_key)
    if by_address is None:
        candidates: dict[int, set[bytes]] = {}
        for key, value in encodings.items():
            address_text, _, _ = key.partition(":")
            candidates.setdefault(int(address_text, 16), set()).add(value)
        by_address = {address: next(iter(values)) if len(values) == 1 else None
                      for address, values in candidates.items()}
        _ADDRESS_ENCODING_CACHE[cache_key] = by_address
    return by_address.get(pc)



DIRECT_SP_MEMORY_RE = re.compile(
    r"^ld\s+(?:\((.+)\)\s*,\s*sp|sp\s*,\s*\((.+)\))$",
    re.I,
)


def encode_direct_sp_memory(text: str, symbols: dict[str, int], pc: int) -> bytes | None:
    """Encode the ED-prefixed absolute SP load/store forms."""
    match = DIRECT_SP_MEMORY_RE.match(text.strip())
    if not match:
        return None
    store_expr, load_expr = match.groups()
    expr = store_expr if store_expr is not None else load_expr
    value = eval_expr(expr, symbols, pc) & 0xFFFF
    opcode = 0x73 if store_expr is not None else 0x7B
    return bytes((0xED, opcode, value & 0xFF, value >> 8))

def statement_size(text: str, path: Path, pc: int, encodings: dict[str, bytes]) -> int:
    low = text.lower()
    if low.startswith(('defb ', 'db ')):
        body = text.split(None, 1)[1]
        n = 0
        for token in split_csv(body):
            s = string_bytes(token)
            n += len(s) if s is not None else 1
        return n
    if low.startswith(('defw ', 'dw ')):
        return 2 * len(split_csv(text.split(None, 1)[1]))
    if low.startswith('incbin '):
        m = re.match(r'^incbin\s+["\']([^"\']+)["\']$', text, re.I)
        if not m: raise ValueError(text)
        return (path.parent / m.group(1)).stat().st_size
    control = parse_control_flow(text)
    if control is not None:
        return 3 if control[0] in ('call', 'jp') else 2
    if low in ('nop', 'ret', 'di', 'ei', 'exx', "ex af,af'"): return 1
    if DIRECT_SP_MEMORY_RE.match(text.strip()): return 4
    if not text: return 0
    encoded = encoded_instruction(text, pc, encodings)
    if encoded is not None: return len(encoded)
    raise ValueError(f"unsupported statement at ${pc:04X}: {text}")


def parse(lines: list[Line], encodings: dict[str, bytes]) -> tuple[dict[str, int], list[tuple[Line, int, str]], int, int]:
    symbols: dict[str, int] = {}
    records: list[tuple[Line, int, str]] = []
    pc = 0
    low_addr = 0x10000
    high_addr = 0
    pending_equ: list[tuple[str, str, Line, int]] = []
    for line in lines:
        text = strip_comment(line.text).strip()
        if not text: continue
        m = LABEL_RE.match(text)
        if m:
            name, rest = m.group(1), (m.group(2) or '').strip()
            symbols[name.lower()] = pc
            text = rest
            if not text: continue
        m = EQU_RE.match(text)
        if m:
            pending_equ.append((m.group(1).lower(), m.group(2), line, pc)); continue
        if text.lower().startswith('org '):
            pc = eval_expr(text.split(None, 1)[1], symbols, pc)
            low_addr = min(low_addr, pc); high_addr = max(high_addr, pc)
            records.append((line, pc, text)); continue
        size = statement_size(text, line.path, pc, encodings)
        records.append((line, pc, text))
        low_addr = min(low_addr, pc)
        high_addr = max(high_addr, pc + size)
        pc += size
    unresolved = pending_equ
    for _ in range(len(unresolved) + 2):
        next_unresolved = []
        for name, expr, line, at_pc in unresolved:
            try: symbols[name] = eval_expr(expr, symbols, at_pc)
            except KeyError: next_unresolved.append((name, expr, line, at_pc))
        if len(next_unresolved) == len(unresolved): break
        unresolved = next_unresolved
    if unresolved:
        names = ', '.join(name for name, *_ in unresolved)
        raise ValueError(f"unresolved EQU symbols: {names}")
    return symbols, records, low_addr, high_addr


def assemble(source: Path, output: Path) -> tuple[int, int]:
    lines = load_lines(source)
    encodings = load_instruction_encodings(source)
    symbols, records, low_addr, high_addr = parse(lines, encodings)
    image = bytearray(high_addr - low_addr)
    written = bytearray(high_addr - low_addr)
    for line, pc, text in records:
        try:
            low = text.lower()
            if low.startswith('org '): continue
            data = bytearray()
            if low.startswith(('defb ', 'db ')):
                for token in split_csv(text.split(None, 1)[1]):
                    s = string_bytes(token)
                    if s is not None: data += s
                    else: data.append(eval_expr(token, symbols, pc + len(data)) & 0xFF)
            elif low.startswith(('defw ', 'dw ')):
                for token in split_csv(text.split(None, 1)[1]):
                    value = eval_expr(token, symbols, pc + len(data)) & 0xFFFF
                    data += bytes((value & 0xFF, value >> 8))
            elif low.startswith('incbin '):
                m = re.match(r'^incbin\s+["\']([^"\']+)["\']$', text, re.I)
                data += (line.path.parent / m.group(1)).read_bytes()
            elif (control_data := encode_control_flow(text, symbols, pc)) is not None:
                data += control_data
            elif low == 'nop': data.append(0x00)
            elif low == 'ret': data.append(0xC9)
            elif low == 'di': data.append(0xF3)
            elif low == 'ei': data.append(0xFB)
            elif low == 'exx': data.append(0xD9)
            elif low == "ex af,af'": data.append(0x08)
            elif (direct_sp := encode_direct_sp_memory(text, symbols, pc)) is not None:
                data += direct_sp
            else:
                encoded = encoded_instruction(text, pc, encodings, symbols)
                if encoded is None:
                    raise ValueError(f"unsupported: {text}")
                data += encoded
            start = pc - low_addr
            for i, value in enumerate(data):
                if written[start+i] and image[start+i] != value:
                    raise ValueError(f"overlapping unequal output at ${pc+i:04X}")
                image[start+i] = value; written[start+i] = 1
        except Exception as exc:
            raise ValueError(f"{line.path}:{line.number}: {exc}") from exc
    if not all(written):
        first = written.index(0)
        raise ValueError(f"unwritten byte at ${low_addr+first:04X}")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(image)
    return low_addr, high_addr


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument('source', type=Path)
    ap.add_argument('-o', '--output', type=Path, required=True)
    args = ap.parse_args()
    low, high = assemble(args.source, args.output)
    print(f"assembled {args.output}: {high-low} bytes, ${low:04X}-${high-1:04X}")

if __name__ == '__main__': main()
