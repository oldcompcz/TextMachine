#!/usr/bin/env python3
"""Small ZX Spectrum BASIC detokenizer used for installer analysis."""
from __future__ import annotations

import argparse
from pathlib import Path

TOKENS = [
    "RND", "INKEY$", "PI", "FN", "POINT", "SCREEN$", "ATTR", "AT", "TAB",
    "VAL$", "CODE", "VAL", "LEN", "SIN", "COS", "TAN", "ASN", "ACS", "ATN",
    "LN", "EXP", "INT", "SQR", "SGN", "ABS", "PEEK", "IN", "USR", "STR$",
    "CHR$", "NOT", "BIN", "OR", "AND", "<=", ">=", "<>", "LINE", "THEN",
    "TO", "STEP", "DEF FN", "CAT", "FORMAT", "MOVE", "ERASE", "OPEN #",
    "CLOSE #", "MERGE", "VERIFY", "BEEP", "CIRCLE", "INK", "PAPER", "FLASH",
    "BRIGHT", "INVERSE", "OVER", "OUT", "LPRINT", "LLIST", "STOP", "READ",
    "DATA", "RESTORE", "NEW", "BORDER", "CONTINUE", "DIM", "REM", "FOR",
    "GO TO", "GO SUB", "INPUT", "LOAD", "LIST", "LET", "PAUSE", "NEXT",
    "POKE", "PRINT", "PLOT", "RUN", "SAVE", "RANDOMIZE", "IF", "CLS", "DRAW",
    "CLEAR", "RETURN", "COPY",
]
TOKEN_MAP = {0xA5 + index: token for index, token in enumerate(TOKENS)}


def render_line(data: bytes) -> str:
    output: list[str] = []
    index = 0
    in_string = False
    while index < len(data):
        value = data[index]
        if value == 0x0D:
            break
        if value == 0x0E and index + 5 < len(data):
            output.append("{number:" + data[index + 1:index + 6].hex() + "}")
            index += 6
            continue
        if value == 0x22:
            in_string = not in_string
            output.append('"')
            index += 1
            continue
        if not in_string and value in TOKEN_MAP:
            token = TOKEN_MAP[value]
            if output and output[-1] and output[-1][-1:].isalnum() and token[:1].isalnum():
                output.append(" ")
            output.append(token)
            if token not in ("<=", ">=", "<>"):
                output.append(" ")
            index += 1
            continue
        if value < 32:
            controls = {
                6: ",", 8: "<LEFT>", 9: "<RIGHT>", 10: "<DOWN>", 11: "<UP>",
                16: "<INK>", 17: "<PAPER>", 18: "<FLASH>", 19: "<BRIGHT>",
                20: "<INVERSE>", 21: "<OVER>", 22: "<AT>", 23: "<TAB>",
            }
            output.append(controls.get(value, f"<{value:02X}>"))
            parameter_count = 2 if value in (22, 23) else (1 if 16 <= value <= 21 else 0)
            if parameter_count and index + parameter_count < len(data):
                parameters = data[index + 1:index + 1 + parameter_count]
                output.append("(" + ",".join(str(x) for x in parameters) + ")")
                index += parameter_count
        else:
            output.append(bytes([value]).decode("latin1"))
        index += 1
    return "".join(output).rstrip()


def detokenize(raw: bytes, program_length: int | None = None) -> tuple[list[tuple[int, str]], int]:
    if program_length is not None:
        raw = raw[:program_length]
    offset = 0
    lines: list[tuple[int, str]] = []
    while offset + 4 <= len(raw):
        line_number = (raw[offset] << 8) | raw[offset + 1]
        line_length = raw[offset + 2] | (raw[offset + 3] << 8)
        if line_length == 0 or offset + 4 + line_length > len(raw):
            break
        body = raw[offset + 4:offset + 4 + line_length]
        if not body or body[-1] != 0x0D:
            break
        lines.append((line_number, render_line(body)))
        offset += 4 + line_length
    return lines, offset


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("input", type=Path)
    parser.add_argument("--program-length", type=int)
    args = parser.parse_args()
    raw = args.input.read_bytes()
    lines, consumed = detokenize(raw, args.program_length)
    print(f"# {args.input.name}: {len(lines)} lines, {consumed}/{len(raw)} bytes consumed")
    for number, text in lines:
        print(f"{number} {text}")


if __name__ == "__main__":
    main()

REVERSE_TOKEN_MAP = {name: value for value, name in TOKEN_MAP.items()}


def encode_exact_body(data: bytes) -> str:
    """Encode one tokenised BASIC line body without losing any byte."""
    out: list[str] = []
    index = 0
    in_string = False
    while index < len(data):
        value = data[index]
        if value == 0x0D:
            break
        if value == 0x0E and index + 5 < len(data):
            out.append("{N:" + data[index + 1:index + 6].hex() + "}")
            index += 6
            continue
        if value == 0x22:
            out.append('"'); in_string = not in_string; index += 1; continue
        if not in_string and value in TOKEN_MAP:
            out.append("{T:" + TOKEN_MAP[value] + "}")
            index += 1; continue
        if 0x20 <= value <= 0x7E and chr(value) not in "\\{}":
            out.append(chr(value))
        else:
            out.append(f"\\x{value:02X}")
        index += 1
    return "".join(out)


def decode_exact_body(text: str) -> bytes:
    """Compile the exact-source representation of one line body."""
    out = bytearray(); index = 0
    while index < len(text):
        if text.startswith("{T:", index):
            end = text.find("}", index + 3)
            if end < 0: raise ValueError("unterminated token marker")
            name = text[index + 3:end]
            if name not in REVERSE_TOKEN_MAP: raise ValueError(f"unknown token {name!r}")
            out.append(REVERSE_TOKEN_MAP[name]); index = end + 1; continue
        if text.startswith("{N:", index):
            end = text.find("}", index + 3)
            if end < 0: raise ValueError("unterminated number marker")
            payload = bytes.fromhex(text[index + 3:end])
            if len(payload) != 5: raise ValueError("numeric marker must contain five bytes")
            out.append(0x0E); out.extend(payload); index = end + 1; continue
        if text.startswith("\\x", index):
            if index + 4 > len(text): raise ValueError("short hexadecimal escape")
            out.append(int(text[index + 2:index + 4], 16)); index += 4; continue
        if text[index] == "\\":
            if index + 1 >= len(text): raise ValueError("trailing escape")
            out.append(ord(text[index + 1])); index += 2; continue
        out.append(ord(text[index])); index += 1
    out.append(0x0D)
    return bytes(out)


def exact_source(raw: bytes) -> str:
    offset = 0; output = ["# ZX Spectrum BASIC exact source v1"]
    while offset + 4 <= len(raw):
        number = raw[offset] << 8 | raw[offset + 1]
        length = raw[offset + 2] | raw[offset + 3] << 8
        body = raw[offset + 4:offset + 4 + length]
        if len(body) != length or not body or body[-1] != 0x0D:
            raise ValueError(f"invalid BASIC record at offset {offset}")
        output.append(f"{number}\t{encode_exact_body(body)}")
        offset += 4 + length
    if offset != len(raw): raise ValueError(f"unparsed trailing bytes at offset {offset}")
    return "\n".join(output) + "\n"


def compile_exact_source(text: str) -> bytes:
    out = bytearray()
    for source_line in text.splitlines():
        if not source_line or source_line.startswith("#"): continue
        if "\t" not in source_line: raise ValueError("exact BASIC line requires line-number TAB body")
        number_text, body_text = source_line.split("\t", 1)
        number = int(number_text)
        if not 0 <= number <= 9999: raise ValueError(f"invalid BASIC line number {number}")
        body = decode_exact_body(body_text)
        out.extend(((number >> 8) & 0xFF, number & 0xFF, len(body) & 0xFF, len(body) >> 8))
        out.extend(body)
    return bytes(out)
