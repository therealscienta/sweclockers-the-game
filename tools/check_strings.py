#!/usr/bin/env python3
"""Validate the in-game text sections and optionally assemble locale/strings.csv.

Usage:
    python tools/check_strings.py                 check every locale/sections/*.csv
    python tools/check_strings.py FILE [FILE...]  check only these files
    python tools/check_strings.py --assemble      check, then write locale/strings.csv

Each section file has the columns key,sv,_context,_max_chars (Godot imports every
other column of a translation CSV as a locale, so the dev columns start with an
underscore). In `sv` a line break is the two characters \\n, never a real newline.
`_max_chars` counts visible characters (line breaks excluded). Placeholders like
{rank} are counted at their worst-case width (PLACEHOLDER_WIDTH below).

Prints one line per file: "CHECK: <row count>, <rows over max_chars: none or list>".
Exits 1 on any error.
"""
import csv
import io
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SECTION_DIR = ROOT / "locale" / "sections"
ASSEMBLED = ROOT / "locale" / "strings.csv"

HEADER = ["key", "sv", "_context", "_max_chars"]
LINE_MAX = 36
LINES_MAX = 3
ROWS_MAX = 120
BOX_MAX = LINE_MAX * LINES_MAX

KEY_RE = re.compile(r"^[a-z][a-z0-9]*(_[a-z0-9]+)+$")
PLACEHOLDER_RE = re.compile(r"\{([a-z_]+)\}")

# Worst-case visible width of each placeholder (longest value the game can insert).
PLACEHOLDER_WIDTH = {
    "n": 3, "page": 2, "pages": 2, "count": 3, "price": 4, "likes": 5, "points": 5,
    "hp": 3, "stars": 1, "percent": 3, "time": 5, "turn": 2, "level": 2,
    "rank": 12,       # Hedersmedlem
    "tone": 7,        # Saklig, Snäll, Syrlig
    "area": 25,       # Kylning och överklockning
    "boss": 19,       # GrillForce Ugn 9000
    "retailer": 10,   # NetOffNet, Inkomplett
    "seller": 15,     # Bara_Idag_Kalle
    "enemy": 13,      # Nvidja-fanboy
    "item": 20,       # Överklockad dualcore, Guldkabeln Järv 3000
    "grade": 12,      # Missar målet, Bra produkt
    "place": 25,      # area or short thread title
    "title": 36,
    "a": 9, "b": 10,   # a pad button name: Kryss (A) for a, Cirkel (B) for b
    "start": 7,       # Options
    "map": 12,        # Share/Create, the pad's name for the select button
    "special": 14,    # a Special's name: Källhänvisning
    "need": 1,        # the gold Likes that charge Stortrollet's Källhänvisning
    "first": 14, "second": 14, "third": 14,   # a battle menu row name: Källhänvisning (Glödvolt's lanes)
}
DEFAULT_PLACEHOLDER_WIDTH = 15

# Pixel font: printable ASCII plus å ä ö Å Ä Ö (the M0 font test covers only those).
ALLOWED_CHARS = set(chr(c) for c in range(32, 127)) | set("åäöÅÄÖ")

# Real brands and staff-adjacent names must never appear; parody names only.
FORBIDDEN = [
    (r"\bintel\b", "real brand Intel (use Intal)"),
    (r"\bamd\b", "real brand AMD (use AMDÖ)"),
    (r"\bnvidia\b", "real brand Nvidia (use Nvidja)"),
    (r"\bwebhallen\b", "real retailer Webhallen (use Webhallon)"),
    (r"\binet\b", "real retailer Inet (use Unet)"),
    (r"\belgiganten\b", "real retailer Elgiganten (use Eljätten)"),
    (r"\bkomplett\b", "real retailer Komplett (use Inkomplett)"),
    (r"\bnetonnet\b", "real retailer NetOnNet (use NetOffNet)"),
    (r"\bswish\b", "real payment brand Swish"),
    (r"\bwindows\b", "real product Windows (say datorn, not the operating system)"),
    (r"\brum\w*", "'rum' for a map screen (use tråd, sida)"),
]

# Common compounds that are easy to split by mistake (särskrivning). A row whose
# context contains "[gag]" may split on purpose.
SPLIT_COMPOUNDS = [
    "grafik kort", "moder kort", "nät agg", "ström kabel", "kyl pasta", "dator skärm",
    "tangent bord", "hård disk", "minnes kort", "bygg guide", "köp råd", "lager saldo",
    "upp tumme", "upp tummar", "forum tråd", "klockfrekvens test",
]


def read_rows(path):
    errors = []
    with path.open(encoding="utf-8", newline="") as f:
        raw = f.read()
    if "\r" in raw:
        errors.append(f"{path.name}: use LF line endings")
    rows = list(csv.reader(io.StringIO(raw, newline="")))
    return rows, errors


def width(sv):
    """Visible width of each line with placeholders at worst-case width."""
    lines = sv.split("\\n")
    out = []
    for line in lines:
        w = len(PLACEHOLDER_RE.sub("", line))
        for name in PLACEHOLDER_RE.findall(line):
            w += PLACEHOLDER_WIDTH.get(name, DEFAULT_PLACEHOLDER_WIDTH)
        out.append(w)
    return out


def check_file(path, seen_keys):
    errors, over = [], []
    rows, errs = read_rows(path)
    errors += errs
    if not rows or rows[0] != HEADER:
        errors.append(f"{path.name}: header must be {','.join(HEADER)}")
        return 0, over, errors, []
    body = rows[1:]
    if len(body) > ROWS_MAX:
        errors.append(f"{path.name}: {len(body)} rows, maximum is {ROWS_MAX}")
    keys = set()
    for i, row in enumerate(body, start=2):
        where = f"{path.name}:{i}"
        if len(row) != 4:
            errors.append(f"{where}: expected 4 columns, got {len(row)}")
            continue
        key, sv, context, max_chars = row
        if not KEY_RE.match(key):
            errors.append(f"{where}: key '{key}' is not English snake_case with a prefix")
        if key in seen_keys:
            errors.append(f"{where}: duplicate key '{key}' (also in {seen_keys[key]})")
        seen_keys[key] = path.name
        keys.add(key)
        if not sv.strip():
            errors.append(f"{where}: empty sv")
            continue
        if not context.strip():
            errors.append(f"{where}: empty context")
        try:
            limit = int(max_chars)
        except ValueError:
            errors.append(f"{where}: max_chars '{max_chars}' is not an integer")
            continue
        if not 1 <= limit <= BOX_MAX:
            errors.append(f"{where}: max_chars {limit} outside 1..{BOX_MAX}")
        if "\n" in sv or "\t" in sv:
            errors.append(f"{where}: real line break or tab in sv; write \\n")
        bad = sorted({c for c in sv if c not in ALLOWED_CHARS})
        if bad:
            errors.append(f"{where}: characters outside the pixel font: {''.join(bad)}")
        widths = width(sv)
        if len(widths) > LINES_MAX:
            errors.append(f"{where}: {len(widths)} lines, maximum is {LINES_MAX}")
        for n, w in enumerate(widths, start=1):
            if w > LINE_MAX:
                errors.append(f"{where}: line {n} is {w} characters, maximum is {LINE_MAX}")
        for name in set(PLACEHOLDER_RE.findall(sv)):
            if name not in PLACEHOLDER_WIDTH:
                errors.append(f"{where}: placeholder {{{name}}} has no width in PLACEHOLDER_WIDTH")
        if sum(widths) > limit:
            over.append(f"{key} ({sum(widths)}>{limit})")
        low = sv.lower()
        for pattern, why in FORBIDDEN:
            if re.search(pattern, low):
                errors.append(f"{where}: {why}")
        if "[gag]" not in context:
            for pair in SPLIT_COMPOUNDS:
                if pair in low:
                    errors.append(f"{where}: särskrivning '{pair}'")
        if re.search(r"\s{2,}|\s\\n|\\n\s", sv):
            errors.append(f"{where}: stray whitespace around a line break")
    for key in keys:
        if key.endswith("_one") and key[:-4] + "_other" not in keys:
            errors.append(f"{path.name}: {key} has no _other")
        if key.endswith("_other") and key[:-6] + "_one" not in keys:
            errors.append(f"{path.name}: {key} has no _one")
    return len(body), over, errors, body


def check_addresses(houses_path, texts):
    """The titles of the houses of data/houses.csv (`thread_<id>_title`, the address of the house, docs/GDD-tech.md section 25) exist, fit
    one line and are pairwise different, compared case-insensitively. Locked houses count: they are threads too."""
    errors, seen = [], {}
    with houses_path.open(encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f):
            key = f"thread_{row['id'].lower()}_title"
            where = f"{houses_path.name}: {row['id']}"
            sv = texts.get(key)
            if sv is None or not sv.strip():
                errors.append(f"{where}: no title (the key {key})")
                continue
            if "\\n" in sv or width(sv)[0] > LINE_MAX:
                errors.append(f"{where}: the title '{sv}' does not fit one line of {LINE_MAX} characters")
            folded = sv.lower()
            if folded in seen:
                errors.append(f"{where}: the title '{sv}' is also the address of {seen[folded]}")
            seen[folded] = row["id"]
    return errors


def main(argv):
    assemble = "--assemble" in argv
    options = dict(a[2:].split("=", 1) for a in argv if a.startswith("--") and "=" in a)
    files = [Path(a) for a in argv if not a.startswith("--")]
    if not files:
        files = sorted(SECTION_DIR.glob("*.csv"))
    if not files:
        print("no section files found")
        return 1
    seen, all_errors, assembled = {}, [], []
    for path in files:
        count, over, errors, body = check_file(path, seen)
        print(f"{path.name}: CHECK: {count}, rows over max_chars: {', '.join(over) if over else 'none'}")
        all_errors += errors + [f"{path.name}: over max_chars: {o}" for o in over]
        assembled += body
    # Addresses: only when the game has houses (data/houses.csv), or a folder is named (--houses=<csv>, --titles=<csv> adds the texts of a fixture).
    houses = Path(options["houses"]) if "houses" in options else ROOT / "data" / "houses.csv"
    if houses.exists():
        texts = {row[0]: row[1] for row in assembled if len(row) == 4}
        if "titles" in options:
            with Path(options["titles"]).open(encoding="utf-8", newline="") as f:
                texts.update({row["key"]: row["sv"] for row in csv.DictReader(f)})
        errors = check_addresses(houses, texts)
        print(f"{houses.name}: CHECK: addresses, {len(errors)} problems")
        all_errors += errors
    for e in all_errors:
        print("ERROR", e)
    if all_errors:
        return 1
    if assemble:
        with ASSEMBLED.open("w", encoding="utf-8", newline="") as f:
            w = csv.writer(f, lineterminator="\n")
            w.writerow(HEADER)
            w.writerows(assembled)
        print(f"wrote {ASSEMBLED.relative_to(ROOT)} with {len(assembled)} rows")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
