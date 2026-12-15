#!/usr/bin/env python3
"""Build the keyboard's dictionary file (Engine/Sources/Engine/Resources/dictionary.bin).

Valid words come only from SCOWL (size 60 and below, American spelling) plus
Tools/extra-words.txt. Word frequencies come from wordfreq and are used for
ranking only: a word that appears in wordfreq but not in those lists is never
added. See Tools/SOURCES.md for licenses.

Usage (Python 3.9+):

    python3 -m venv .venv && .venv/bin/pip install wordfreq==3.1.1
    .venv/bin/python Tools/build_dictionary.py

The script downloads the pinned SCOWL release and checks its SHA-256. Pass
--scowl PATH to use a tarball you already have.

File format (all integers little-endian):

    Header, 32 bytes
        magic        4 bytes  "ABDC"
        version      UInt32   1
        nodeCount    UInt32
        wordCount    UInt32
        nodesOffset  UInt32
        wordsOffset  UInt32
        textOffset   UInt32
        textLength   UInt32
    Nodes, 12 bytes each, breadth-first, node 0 is the root.
        firstChild   UInt32   index of the first child; children are contiguous
        word         UInt32   index into Words, or 0xFFFFFFFF
        childCount   UInt8
        letter       UInt8    ASCII 'a'-'z' or '\''; 0 for the root
        padding      2 bytes
    Words, 8 bytes each
        textOffset   UInt32   offset of the display spelling in Text
        textLength   UInt16
        zipf         UInt16   zipf frequency x 100
    Text: UTF-8 display spellings ("I'm", "America", "the").

Lookup keys are lowercase. When SCOWL has the same word in several cases, the
all-lowercase spelling is shown if it exists ("id" over "ID").
"""

from __future__ import annotations

import argparse
import hashlib
import io
import os
import re
import struct
import sys
import tarfile
import urllib.request
from collections import deque

SCOWL_VERSION = "2020.12.07"
SCOWL_URL = (
    "https://sourceforge.net/projects/wordlist/files/SCOWL/"
    f"{SCOWL_VERSION}/scowl-{SCOWL_VERSION}.tar.gz/download"
)
SCOWL_SHA256 = "5587667caa20c4891390c2d42dbb4d5c4c3f41bee77af1457ece3ba23fb859cc"
WORDFREQ_VERSION = "3.1.1"

MAX_SIZE = 60
SPELLINGS = ("english", "american")
CATEGORIES = ("words", "upper", "proper-names", "contractions")
VALID = re.compile(r"^[A-Za-z']+$")

TOOLS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS)
DEFAULT_OUT = os.path.join(ROOT, "Engine", "Sources", "Engine", "Resources", "dictionary.bin")


def read_scowl(tar_bytes: bytes) -> list[str]:
    words: list[str] = []
    name_re = re.compile(r"/final/(%s)-(%s)\.(\d+)$" % ("|".join(SPELLINGS), "|".join(CATEGORIES)))
    with tarfile.open(fileobj=io.BytesIO(tar_bytes), mode="r:gz") as tar:
        for member in tar.getmembers():
            m = name_re.search(member.name)
            if not m or int(m.group(3)) > MAX_SIZE or not member.isfile():
                continue
            text = tar.extractfile(member).read().decode("latin-1")
            words.extend(line.strip() for line in text.splitlines() if line.strip())
    return words


def read_extra(path: str) -> list[str]:
    out = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.split("#", 1)[0].strip()
            if line:
                out.append(line)
    return out


def pick_spellings(words: list[str]) -> dict[str, str]:
    """Map lowercase key -> display spelling."""
    forms: dict[str, set[str]] = {}
    for w in words:
        if VALID.match(w) and not w.startswith("'") and not w.endswith("'"):
            forms.setdefault(w.lower(), set()).add(w)
    chosen = {}
    for key, spellings in forms.items():
        # Prefer all-lowercase, then fewest capitals, then alphabetical.
        chosen[key] = sorted(spellings, key=lambda s: (sum(c.isupper() for c in s), s))[0]
    return chosen


def build(entries: dict[str, str], zipf) -> bytes:
    keys = sorted(entries)
    word_index = {k: i for i, k in enumerate(keys)}

    # Build a plain trie, then lay it out breadth-first.
    root: dict = {}
    for k in keys:
        node = root
        for ch in k:
            node = node.setdefault(ch, {})
        node[None] = word_index[k]

    nodes = []  # (letter, word, children dict)
    queue = deque([("\0", root)])
    order = []
    while queue:
        letter, node = queue.popleft()
        order.append((letter, node))
        for ch in sorted(c for c in node if c is not None):
            queue.append((ch, node[ch]))
    # Children of each node are contiguous in BFS order; compute first child.
    next_index = 1
    for letter, node in order:
        children = [c for c in node if c is not None]
        first = next_index if children else 0
        next_index += len(children)
        nodes.append((letter, node.get(None, 0xFFFFFFFF), first, len(children)))

    text = bytearray()
    words = bytearray()
    for k in keys:
        display = entries[k].encode("utf-8")
        z = max(0.0, min(8.0, zipf(entries[k])))
        words += struct.pack("<IHH", len(text), len(display), round(z * 100))
        text += display

    node_bytes = bytearray()
    for letter, word, first, count in nodes:
        if count > 255:
            raise SystemExit("too many children")
        node_bytes += struct.pack("<IIBBH", first, word, count, ord(letter), 0)

    header_size = 32
    nodes_off = header_size
    words_off = nodes_off + len(node_bytes)
    text_off = words_off + len(words)
    header = b"ABDC" + struct.pack("<7I", 1, len(nodes), len(keys), nodes_off, words_off, text_off, len(text))
    return header + bytes(node_bytes) + bytes(words) + bytes(text)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--scowl", help="path to scowl-%s.tar.gz" % SCOWL_VERSION)
    ap.add_argument("--out", default=DEFAULT_OUT)
    args = ap.parse_args()

    import wordfreq
    from importlib.metadata import version

    if version("wordfreq") != WORDFREQ_VERSION:
        raise SystemExit(f"Install wordfreq=={WORDFREQ_VERSION} so the file is reproducible.")

    if args.scowl:
        with open(args.scowl, "rb") as f:
            tar_bytes = f.read()
    else:
        print("Downloading SCOWL", SCOWL_VERSION, file=sys.stderr)
        with urllib.request.urlopen(SCOWL_URL) as r:
            tar_bytes = r.read()
    digest = hashlib.sha256(tar_bytes).hexdigest()
    if digest != SCOWL_SHA256:
        raise SystemExit(f"SCOWL checksum mismatch: {digest}")

    words = read_scowl(tar_bytes) + read_extra(os.path.join(TOOLS, "extra-words.txt"))
    entries = pick_spellings(words)

    def zipf(word: str) -> float:
        return wordfreq.zipf_frequency(word, "en")

    data = build(entries, zipf)
    os.makedirs(os.path.dirname(args.out), exist_ok=True)
    with open(args.out, "wb") as f:
        f.write(data)
    print(f"{len(entries)} words, {len(data)} bytes -> {os.path.relpath(args.out, ROOT)}", file=sys.stderr)
    print("sha256", hashlib.sha256(data).hexdigest(), file=sys.stderr)


if __name__ == "__main__":
    main()
