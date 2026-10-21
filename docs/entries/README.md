# Dev log and token ledger entries

The dev log (`docs/LOG.md`) and the token ledger (`docs/TOKENS.md`) are **generated**. Their rows live here, one small file per row, so two PRs never edit the same line. (Every PR used to append a row to the end of the same two files, so any two open PRs conflicted. GitHub's merge button ignores `merge=union` in `.gitattributes`, tested on 21 Oct, so that could not be fixed with git settings.)

```
docs/entries/log/<yyyy-mm-dd>-<hhmm>-<slug>.md      one row of the dev log
docs/entries/tokens/<yyyy-mm-dd>-<hhmm>-<slug>.md   one row of the token ledger
docs/entries/log/_header.md                         the title, intro and column names of LOG.md
docs/entries/tokens/_header.md                      the same for TOKENS.md
```

## Add an entry

Each session adds one file to each ledger, in the PR that does the work. Never edit `docs/LOG.md` or `docs/TOKENS.md`: they are git-ignored, and a hand edit is lost the next time they are assembled.

1. Name the file `date -u +%Y-%m-%d-%H%M` followed by `-` and a short slug of a-z, 0-9 and dashes (`2026-10-22-0914-v7-map-screen.md`). The date is the row's own date, the time is UTC and puts the day's rows in order, and two files never need the same name because the slugs differ.
2. The file holds **one line**, the table row, starting with `| ` and ending with ` |`, as the columns in `_header.md` say (6 for the log, 8 for the ledger). Its first cell is the same date as the file name. A `|` inside a cell is written `\|`.
3. Run `python3 tools/assemble_logs.py` to check every entry, and add `--assemble` to write `docs/LOG.md` and `docs/TOKENS.md` for reading. `tools/check_all.sh` runs the check.

A row that is wrong for the whole table (a `Date` that does not match the name, two lines in a file, the same row twice) is an ERROR; a row with the wrong number of columns is only a note, because the table still renders.

## A branch that still appends to `docs/LOG.md` or `docs/TOKENS.md` (once)

A branch from before this change has rows of its own in the old files. Merging `main` then reports `docs/LOG.md` (or `TOKENS.md`) as *deleted by them, modified by us*. Turn your rows into entries and drop the old files:

```
git merge origin/main                         # stops on the delete/modify conflict
git show HEAD:docs/LOG.md > "$TMPDIR/log.md"        # your side; any scratch folder will do
git show HEAD:docs/TOKENS.md > "$TMPDIR/tokens.md"
python3 tools/assemble_logs.py --adopt "$TMPDIR/log.md" --adopt "$TMPDIR/tokens.md"
git rm docs/LOG.md docs/TOKENS.md
git add docs/entries && git commit --no-edit
```

`--adopt` makes a file for each row that has none yet and skips the rows `main` already holds as entries, so only your own rows are new. Leave out the line for a file you never changed.

## The submitted build

The contest reads the two files themselves. For 1.0.0, run `python3 tools/assemble_logs.py --assemble` and add the result with `git add -f docs/LOG.md docs/TOKENS.md` in the release commit (they are ignored, so a plain `git add` skips them).
