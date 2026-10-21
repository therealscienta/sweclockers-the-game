#!/usr/bin/env python3
"""A look at the forum help posts of Grafikkort (G2) and Kylning och överklockning (K2) in the real engine, in Firefox: the question in
its boxes, the list of three answers with the card of each (the card is the thread's subject, the question and the answer), a wrong
answer and the asker's reply, the second list of two, the right answer and the reply and payout. PR #131 gave both posts new
answers and nobody had seen them in the engine. Not part of tools/check_all.sh (tools/firefox_lib.py says what it needs).

It takes a screenshot of the canvas for every box and card into $OUT (default build/help-firefox), where a person looks at them, and
checks what a script can: the flow reaches each post, the lists hold 3 and then 2 answers, the answer the data calls right (data/help.csv)
is the one that pays, and what it pays is the table of docs/GDD-tech.md section 13 (HELP_LIKES_BASE and HELP_POINTS_BASE times the area
multiplier, times 0.5 for the second try, times 1.2 when the answer's tone is the asker's). Whether the text fits its frame and reads well
is for the person looking at the screenshots (tools/check_strings.py holds the lengths).
Prints one line per check and HELP FIREFOX SMOKE PASS (exit 0) or FAIL (exit 1).
Run, after GODOT=/path/to/godot tools/build.sh web:
    FIREFOX=/path/to/firefox GECKODRIVER=/path/to/geckodriver python3 tools/smoke_help_firefox.py
"""
import csv
import os
import time
from pathlib import Path

from firefox_lib import A, DOWN, ROOT, TOOLS, UP, count_log, expect, finish, hook, js, press, shot, start, start_game, wait_log

OUT = Path(os.environ.get("OUT", ROOT.parent / "help-firefox"))
DATA = TOOLS.parent / "data"
CONSTANTS = {row["name"]: float(row["value"]) for row in csv.DictReader((DATA / "constants.csv").open(encoding="utf-8")) if row["value"].replace(".", "", 1).isdigit()}
HELP = {row["id"]: row for row in csv.DictReader((DATA / "help.csv").open(encoding="utf-8"))}
OBJECTS = {row[4]: row for row in csv.reader((DATA / "objects.csv").open(encoding="utf-8"))}  # room, col, row, kind, id, label
TONES = ["saklig", "syrlig", "snall"]  # the order of the list (Community.TONES)
AREA_MULT = {"S": "AREA_MULT_STARTSIDAN", "D": "AREA_MULT_STATIONARA", "G": "AREA_MULT_GRAFIKKORT", "K": "AREA_MULT_KYLNING", "O": "AREA_MULT_OVRIGA"}


def paid(post, tone, second_try):
    """What GDD-tech section 13 says an answer is worth (Community._round rounds half up)."""
    mult = CONSTANTS[AREA_MULT[OBJECTS[post][0][0]]] * (CONSTANTS["HELP_SECOND_TRY_MULT"] if second_try else 1.0)
    if tone == HELP[post]["asker_tone"]:
        mult *= CONSTANTS["HELP_TONE_MATCH_MULT"]
    return int(CONSTANTS["HELP_LIKES_BASE"] * mult + 0.500001), int(CONSTANTS["HELP_POINTS_BASE"] * mult + 0.500001)


def read(driver, stop, label, limit=14):
    """Reads the boxes: a screenshot once the text has typed out, then A, until the game has printed `stop`. Returns the screenshots' names."""
    names = []
    for i in range(limit):
        if count_log(driver, stop) >= 1:
            return names
        time.sleep(2.4)  # the typing: 72 characters at the dialogue's speed
        name = f"{label}-{i + 1}.png"
        shot(driver, OUT / name)
        names.append(name)
        press(driver, A, 0.5)
    return names


def help_post(driver, post):
    row = OBJECTS[post]
    room, col, line = row[0], int(row[1]), int(row[2])
    right_tone = HELP[post]["correct_tone"]
    wrong_tone = HELP[post]["asker_tone"]  # the answer in the asker's own tone is the tempting wrong one: no tone bonus for the right one
    assert wrong_tone != right_tone, f"{post}: data/help.csv has the asker's tone right"
    print(f"     {post}: asker {wrong_tone}, right answer {right_tone}")

    hook(driver, "teleport", room, col, line - 1, 0, 1)  # on the tile above the post, facing it
    time.sleep(1.0)
    press(driver, A, 0.3)
    expect(wait_log(driver, f"[S2] interact {post} help", 5), f"{room}: A at the help post reaches it")
    read(driver, f"[S8] answers {post} 3", f"{post}-question")
    expect(count_log(driver, f"[S8] question {post}") == 1 and count_log(driver, f"[S8] answers {post} 3") == 1, f"{post}: the question was read and the list offers three answers")
    time.sleep(0.8)
    shot(driver, OUT / f"{post}-list-1.png")
    for i in (2, 3):
        press(driver, DOWN, 0.5)
        shot(driver, OUT / f"{post}-list-{i}.png")  # the card of the second and the third answer
    for _ in range(2 - TONES.index(wrong_tone)):  # the cursor is on the third answer: back up to the wrong one and post it
        press(driver, UP, 0.3)
    press(driver, A, 0.3)
    expect(wait_log(driver, f"[S8] help {post} {wrong_tone} wrong likes 0 points 0", 8), f"{post}: the {wrong_tone} answer is wrong and pays nothing")
    read(driver, f"[S8] answers {post} 2", f"{post}-wrong")
    expect(count_log(driver, f"[S8] answers {post} 2") == 1, f"{post}: after the asker's reply the second list holds the two answers left")
    time.sleep(0.8)
    shot(driver, OUT / f"{post}-second-list.png")
    for _ in range([t for t in TONES if t != wrong_tone].index(right_tone)):
        press(driver, DOWN, 0.3)
    press(driver, A, 0.3)
    likes, points = paid(post, right_tone, True)
    expect(wait_log(driver, f"[S8] help {post} {right_tone} right likes {likes} points {points}", 8),
           f"{post}: the {right_tone} answer is right and pays {likes} Likes and {points} Points (the table, second try)")
    read(driver, f"[S8] closed {post}", f"{post}-right")
    expect(count_log(driver, f"[S8] closed {post}") == 1, f"{post}: the replies and the payout were read and the thread closed")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    driver, server, url = start()
    try:
        expect(start_game(driver, url), f"Firefox {driver.capabilities.get('browserVersion')}: a new game starts")
        time.sleep(1.5)
        for post in ("help_g2", "help_k2"):
            help_post(driver, post)
            time.sleep(1.0)
        errors = js(driver, "return window.__errors")
        expect(not errors, f"no page errors ({errors[:3]})")
        print(f"     screenshots are in {OUT}")
    finally:
        driver.quit()
        server.shutdown()
    finish("HELP FIREFOX SMOKE")


if __name__ == "__main__":
    main()
