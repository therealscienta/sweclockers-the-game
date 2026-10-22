#!/usr/bin/env python3
"""Check the dev-log and token-ledger entries and assemble docs/LOG.md and docs/TOKENS.md.

Every session adds one small file per ledger instead of a row at the end of a shared file, so two PRs never
touch the same line (GitHub does not honour `merge=union`, so appending rows to one file always conflicted):

    docs/entries/log/<yyyy-mm-dd>-<hhmm>-<slug>.md      one row of the dev log
    docs/entries/tokens/<yyyy-mm-dd>-<hhmm>-<slug>.md   one row of the token ledger

`_header.md` in each folder holds the title, intro and column names of its table. The date in the file name is
the row's own date, `hhmm` is UTC (`date -u +%Y-%m-%d-%H%M`) and orders the day, and the slug is a short
lower-case name. docs/LOG.md and docs/TOKENS.md are generated and git-ignored, like locale/strings.csv.
The rules are in docs/entries/README.md.

Usage:
    python tools/assemble_logs.py                  check every entry
    python tools/assemble_logs.py --assemble       check, then write docs/LOG.md and docs/TOKENS.md
    python tools/assemble_logs.py --adopt FILE     first make entries from the rows of an old LOG.md or TOKENS.md
                                                   that have none yet (a branch that still appends to them)

Prints one line per ledger: "<ledger>: CHECK: <row count>". A row with the wrong number of columns is a note
(the table still renders); anything else wrong is an ERROR. Exits 1 on any error.
"""
import argparse
import hashlib
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ENTRIES = ROOT / "docs" / "entries"

# ledger -> (the assembled file, the columns of its table)
LEDGERS = {
    "log": (ROOT / "docs" / "LOG.md", 6),
    "tokens": (ROOT / "docs" / "TOKENS.md", 8),
}
NAME_RE = re.compile(r"^(\d{4}-\d{2}-\d{2})-(\d{2})(\d{2})-([a-z0-9]+(?:-[a-z0-9]+)*)\.md$")
NOT_ENTRIES = {"_header.md", "README.md"}
SLUG_MAX = 40


def cells(row):
    """The cells of a table row; a `\\|` stays inside its cell."""
    return [c.strip() for c in re.split(r"(?<!\\)\|", row)[1:-1]]


def read_entries(ledger):
    """The (file name, row) pairs of one ledger in file name order, the errors and the notes found."""
    entries, errors, notes, seen = [], [], [], {}
    folder = ENTRIES / ledger
    if not (folder / "_header.md").is_file():
        errors.append(f"docs/entries/{ledger}/_header.md is missing")
    for path in sorted(folder.glob("*")):
        if path.name in NOT_ENTRIES or path.is_dir():
            continue
        where = f"docs/entries/{ledger}/{path.name}"
        m = NAME_RE.match(path.name)
        if not m or int(m.group(2)) > 23 or int(m.group(3)) > 59:
            errors.append(f"{where}: the name must be <yyyy-mm-dd>-<hhmm>-<slug>.md (hhmm in UTC, slug a-z 0-9 and dashes)")
            continue
        rows = [line.rstrip() for line in path.read_text(encoding="utf-8").split("\n") if line.strip()]
        if len(rows) != 1:
            errors.append(f"{where}: must hold exactly one table row, found {len(rows)} lines")
            continue
        row = rows[0]
        if not (row.startswith("| ") and row.endswith(" |")):
            errors.append(f"{where}: the row must start with '| ' and end with ' |'")
            continue
        parts = cells(row)
        if parts[0] != m.group(1):
            errors.append(f"{where}: the row's date is {parts[0]!r} but the file name says {m.group(1)}")
            continue
        if row in seen:
            errors.append(f"{where}: the same row as {seen[row]}")
            continue
        seen[row] = path.name
        if len(parts) != LEDGERS[ledger][1]:
            notes.append(f"{where}: {len(parts)} columns, the table has {LEDGERS[ledger][1]}")
        entries.append((path.name, row))
    return entries, errors, notes


def assemble(ledger, entries):
    out, _ = LEDGERS[ledger]
    header = (ENTRIES / ledger / "_header.md").read_text(encoding="utf-8")
    text = header if header.endswith("\n") else header + "\n"
    text += "".join(row + "\n" for _, row in entries)
    with out.open("w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print(f"wrote {out.relative_to(ROOT)} with {len(entries)} rows")


def slugify(text):
    text = text.lower().translate(str.maketrans("åäöéü", "aaoeu"))
    slug = re.sub(r"[^a-z0-9]+", "-", text).strip("-")
    if len(slug) > SLUG_MAX:  # cut at a word
        slug = slug[:SLUG_MAX + 1].rsplit("-", 1)[0][:SLUG_MAX]
    return slug or "entry"


def introduced_at():
    """Every row line ever added to LOG.md or TOKENS.md, mapped to (UTC time of the oldest commit that added it,
    its place among the rows that commit added to that file, how many it added).

    All three come from the history, so the same row gets the same file name on main and on world-1.0."""
    legacy = [str(out.relative_to(ROOT)) for out, _ in LEDGERS.values()]
    refs = ["HEAD"]
    if subprocess.run(["git", "rev-parse", "-q", "--verify", "MERGE_HEAD"], cwd=ROOT, capture_output=True).returncode == 0:
        refs.append("MERGE_HEAD")  # in the middle of a merge the rows may come from the side that is merged in
    run = subprocess.run(["git", "log", "--reverse", "--no-merges", "--format=%x00%ct", "-p", "-U0"] + refs + ["--"] + legacy,
                         cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace", check=False)
    added, stamp, path, commit = {}, None, None, 0
    for line in run.stdout.split("\n"):
        if line.startswith("\x00"):
            stamp, commit = datetime.fromtimestamp(int(line[1:]), timezone.utc), commit + 1
        elif line.startswith("+++ "):
            path = line[4:]
        elif line.startswith("+| 20") and stamp:
            added.setdefault((commit, path), (stamp, []))[1].append(line[1:].rstrip())
    times = {}
    for stamp, rows in added.values():
        for i, row in enumerate(rows):
            times.setdefault(row, (stamp, i + 1, len(rows)))
    return times


def adopt(path):
    """Make an entry for each row of an old LOG.md or TOKENS.md that has none; returns the number made."""
    lines = path.read_text(encoding="utf-8").split("\n")
    sep = next((i for i, line in enumerate(lines) if line.startswith("|---")), None)
    ledger = next((k for k, (_, n) in LEDGERS.items() if sep and len(cells(lines[sep - 1])) == n), None)
    if ledger is None:
        print(f"ERROR {path}: not a dev log or token ledger (no table header with 6 or 8 columns)")
        return None
    folder = ENTRIES / ledger
    folder.mkdir(parents=True, exist_ok=True)
    header = folder / "_header.md"
    if not header.exists():
        note = f"<!-- Generated by tools/assemble_logs.py from docs/entries/{ledger}/*.md. Add an entry file there and do not edit this file. -->"
        with header.open("w", encoding="utf-8", newline="\n") as f:
            f.write(note + "\n" + "\n".join(lines[:sep + 1]) + "\n")
    have = {row for _, row in read_entries(ledger)[0]}
    names = {p.name for p in folder.glob("*")}
    times, made = introduced_at(), 0
    now = datetime.now(timezone.utc)
    for row in (line.rstrip() for line in lines[sep + 1:] if line.startswith("| 20")):
        if row in have:
            continue
        date = cells(row)[0]
        stamp, place, total = times.get(row) or (None, 1, 1)
        # Not in the history (not committed yet): now for today's rows, the end of the day for older ones.
        if stamp is None and date == now.strftime("%Y-%m-%d"):
            stamp = now
        # Rows that one commit added together keep their order through a number in front of the slug.
        number = f"{place:0{max(2, len(str(total)))}d}-" if total > 1 else ""
        name = f"{date}-{stamp.strftime('%H%M') if stamp else '2359'}-{number}{slugify(cells(row)[1])}.md"
        if name in names:
            name = name[:-3] + "-" + hashlib.sha1(row.encode("utf-8")).hexdigest()[:4] + ".md"
        names.add(name)
        with (folder / name).open("w", encoding="utf-8", newline="\n") as f:
            f.write(row + "\n")
        made += 1
    print(f"adopted {path.name}: {made} new {ledger} entries, {len(have)} rows already had one")
    return made


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--assemble", action="store_true", help="write docs/LOG.md and docs/TOKENS.md")
    parser.add_argument("--adopt", action="append", default=[], metavar="FILE", type=Path,
                        help="make entries from the rows of an old LOG.md or TOKENS.md that have none")
    args = parser.parse_args(argv)
    if any(adopt(path) is None for path in args.adopt):
        return 1
    problems, checked = [], {}
    for ledger in LEDGERS:
        entries, errors, notes = read_entries(ledger)
        print(f"{ledger}: CHECK: {len(entries)} rows")
        problems += errors
        for n in notes:
            print("note ", n)
        checked[ledger] = entries
    for e in problems:
        print("ERROR", e)
    if problems:
        return 1
    if args.assemble:
        for ledger, entries in checked.items():
            assemble(ledger, entries)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
