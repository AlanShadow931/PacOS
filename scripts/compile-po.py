#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Compile a gettext .po file to .mo when msgfmt is not installed.

Handles what po/*.po uses: msgid/msgstr pairs with escaped, possibly
multi-line strings. No plurals or contexts.
"""
import ast
import struct
import sys


def parse(path):
    messages, key, field = {}, None, None
    entry = {}

    def flush():
        if "msgid" in entry and "msgstr" in entry and entry["msgstr"]:
            messages[entry["msgid"]] = entry["msgstr"]

    for line in open(path, encoding="utf-8"):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("msgid "):
            flush()
            entry, field = {}, "msgid"
            line = line[6:]
        elif line.startswith("msgstr "):
            field = "msgstr"
            line = line[7:]
        elif not line.startswith('"'):
            raise SystemExit(f"{path}: unsupported line: {line}")
        entry[field] = entry.get(field, "") + ast.literal_eval(line)
    flush()
    return messages


def write(messages, path):
    keys = sorted(messages)
    ids = [k.encode() for k in keys]
    strs = [messages[k].encode() for k in keys]
    n = len(keys)
    start = 7 * 4 + 16 * n
    offsets, data = [], b""
    for blob in ids + strs:
        offsets.append((len(blob), start + len(data)))
        data += blob + b"\0"
    header = struct.pack("<7I", 0x950412DE, 0, n, 28, 28 + 8 * n, 0, start)
    table = b"".join(struct.pack("<2I", *o) for o in offsets)
    with open(path, "wb") as out:
        out.write(header + table + data)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("usage: compile-po.py FILE.po FILE.mo")
    write(parse(sys.argv[1]), sys.argv[2])
