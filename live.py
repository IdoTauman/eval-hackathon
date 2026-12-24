#!/usr/bin/env python3
"""Live standings for fastchess. Usage: fastchess ... | ./live.py <total_games> <logfile>

Reads fastchess output from stdin, saves all of it to <logfile>, and redraws a
bar chart of the standings after every finished game.
"""
import math
import re
import shutil
import sys
from collections import deque

FINISHED = re.compile(r"Finished game (\d+) \((.+?) vs (.+?)\): (1-0|0-1|1/2-1/2|\*)(?: \{(.*)\})?")
BLOCKS = " ▏▎▍▌▋▊▉█"                       # 1/8-width steps for smooth bars
COLORS = ["\033[93m", "\033[97m", "\033[33m"]  # gold, silver, bronze; rest default
RESET, BOLD, DIM, RED = "\033[0m", "\033[1m", "\033[2m", "\033[91m"


class Engine:
    def __init__(self, name):
        self.name, self.w, self.d, self.l = name, 0, 0, 0

    @property
    def games(self):
        return self.w + self.d + self.l

    @property
    def points(self):
        return self.w + self.d / 2

    @property
    def score(self):
        return self.points / self.games if self.games else 0.5


def elo(score):
    """Elo difference vs the average opponent implied by a score (0..1)."""
    if score <= 0 or score >= 1:
        return None
    return -400 * math.log10(1 / score - 1)


def bar(fraction, width):
    """A horizontal bar `fraction` (0..1) of `width` characters, in 1/8 steps."""
    eighths = round(max(0.0, min(1.0, fraction)) * width * 8)
    full, part = divmod(eighths, 8)
    return "█" * full + (BLOCKS[part] if part else "") + " " * (width - full - (1 if part else 0))


def draw(engines, done, total, recent, problems, final=False):
    cols = shutil.get_terminal_size((100, 30)).columns
    name_w = max([8] + [len(e.name) for e in engines.values()])
    stats_w = 38
    bar_w = max(10, cols - name_w - stats_w - 8)
    ranked = sorted(engines.values(), key=lambda e: (-e.score, -e.games))
    top = max([e.score for e in ranked] + [0.01])  # longest bar = best score

    out = ["\033[H\033[J"]  # cursor home + clear screen
    title = "FINAL STANDINGS" if final else "LIVE STANDINGS"
    out.append(f"{BOLD}♛  {title}{RESET}\n\n")
    for i, e in enumerate(ranked):
        color = COLORS[i] if i < len(COLORS) else ""
        diff = elo(e.score)
        elo_s = f"{diff:+5.0f}" if diff is not None else "  ---"
        out.append(f" {i + 1:>2}. {color}{BOLD}{e.name:<{name_w}}{RESET} "
                   f"{color}{bar(e.score / top, bar_w)}{RESET} "
                   f"{e.points:6.1f}/{e.games:<4} {100 * e.score:5.1f}%  "
                   f"Elo {elo_s}  {DIM}+{e.w} ={e.d} -{e.l}{RESET}\n")

    frac = done / total if total else 0
    prog_w = max(10, cols - 30)
    out.append(f"\n Games {bar(frac, prog_w)} {done}/{total}\n")
    if recent:
        out.append(f"\n {DIM}Latest:{RESET}\n")
        for line in recent:
            out.append(f"   {line}\n")
    if problems:
        out.append(f"\n {RED}{BOLD}Problems ({len(problems)}):{RESET}\n")
        for line in list(problems)[-3:]:
            out.append(f"   {RED}{line}{RESET}\n")
    sys.stdout.write("".join(out))
    sys.stdout.flush()


def main():
    total = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    log = open(sys.argv[2] if len(sys.argv) > 2 else "tournament.log", "w")
    engines, recent, problems = {}, deque(maxlen=5), []
    done, tail, in_table = 0, [], False

    for raw in sys.stdin:
        log.write(raw)
        log.flush()
        line = raw.rstrip("\n")
        m = FINISHED.search(line)
        if m:
            _, white, black, result, reason = m.groups()
            reason = reason or ""
            for n in (white, black):
                engines.setdefault(n, Engine(n))
            w, b = engines[white], engines[black]
            if result == "1-0":
                w.w += 1; b.l += 1
            elif result == "0-1":
                b.w += 1; w.l += 1
            elif result == "1/2-1/2":
                w.d += 1; b.d += 1
            done += 1
            recent.appendleft(f"{white} vs {black}: {result}  {DIM}{reason}{RESET}")
            if result == "*" or re.search(r"time|illegal|disconnect|crash|stall", reason, re.I):
                problems.append(f"game {m.group(1)}: {white} vs {black}: {reason or result}")
            draw(engines, done, total, recent, problems)
        # Keep fastchess's last rating table to show under the final chart.
        if line.startswith("Rank "):
            tail, in_table = [line], True
        elif in_table:
            tail.append(line)
            if line.startswith("-----") and len(tail) > 2:
                in_table = False

    draw(engines, done, total, recent, problems, final=True)
    if tail:
        print("\n" + "\n".join(tail))
    print(f"\n{DIM}Full output: {log.name}{RESET}")


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
