"""Builds a clean "Course / Level / Session.pdf" tasks folder for Task Sender
from the messy "Discovery Content 2025" content tree.

Only send-ready PDFs (parent summaries, homework/tasks, session summaries)
are copied; the original folder is never modified.

Usage:
    python tool/build_tasks_folder.py <pdf_list.txt> <out_script.sh> <map.csv>
        [--src "/sdcard/Discovery Content 2025"] [--dst "/sdcard/Discovery Tasks"]
        [--only "Programming Content/"]   (default; pass --only "" for all)

<pdf_list.txt> is the output of `find . -type f -iname "*.pdf"` run inside
the source folder. The generated shell script does the copying (run it on
the phone with `adb shell sh`); map.csv lists source → destination.

To change where a file goes, edit RULES below. Each rule is
(regex on the source path, course, level, session-name template); regex
groups are available in level/session as {1}, {2}, ...
"""

import argparse
import csv
import re
import sys

N = r"(\d+)"

# Order matters: the first matching rule wins. A rule with course None
# explicitly skips the file.
RULES = [
    # ---- Skipped on purpose -------------------------------------------
    (r"For Parents OLD/", None, None, None),             # outdated copies
    (r"_task_ans\.pdf$", None, None, None),              # answer keys
    (r"CSS Basic  \(LEVEL 2\)/S5/Task/", None, None, None),  # misplaced HTML file

    # ---- Robotics -----------------------------------------------------
    (rf"^\./robot/Level {N}/[Pp]arents/Robotics Course Level \d+ ?_Session {N}\.pdf$",
     "Robot", "L{1}", "Session {2}"),
    (rf"^\./robot/Level 4/parents/ROBOT_LEVEL4 \({N}\)\.pdf$",
     "Robot", "L4", "Session {1}"),
    (rf"^\./robot/LEVEL 8/level 8/parent/[Ss]ession {N}\.pdf$",
     "Robot", "L8", "Session {1}"),

    # ---- LEGO / Spike / WeDo kits (parent summaries) ------------------
    (rf"^\./Kits Content/LEGO \(Level 3\)/Level {N} For Parents/Session {N}\.pdf$",
     "Lego", "L{1}", "Session {2}"),
    (rf"^\./Kits Content/Spike Essential \(Level 2\)/Level {N} For Parents/Session {N}\.pdf$",
     "ESS - Spike Essential", "L{1}", "Session {2}"),
    (rf"^\./Kits Content/Spike Prime \(Level 4\)/Spike Prime Basic Content/Level {N} For Parents/Session {N}\.pdf$",
     "Spike Prime", "Basic L{1}", "Session {2}"),
    (rf"^\./Kits Content/Spike Prime \(Level 4\)/Spike Prime ADVContent/Level {N} For Parents/LEVEL ?\d+ [Ss]ession {N} ?\.pdf$",
     "Spike Prime", "Advanced L{1}", "Session {2}"),
    (rf"^\./Kits Content/Wedo \(Level 1\)/Wedo Basic/Level {N} For Parents/Session {N}\.pdf$",
     "Wedo", "Basic L{1}", "Session {2}"),
    (rf"^\./Kits Content/Wedo \(Level 1\)/Wedo Advance/Level {N} For Parents/(?i:level) \d+ Session {N}\.pdf$",
     "Wedo", "Advanced L{1}", "Session {2}"),

    # ---- Programming: task sheets --------------------------------------
    (rf"^\./Programming Content/Python \(LEVEL4\)/Python Basic \(LEVEL 1\)/LEVEL 1 TASKS/Python L1 Task {N}\.pdf$",
     "Python", "L1 - Basic", "Task {1}"),
    (rf"^\./Programming Content/Python \(LEVEL4\)/Python Problem Solving \(LEVEL 2\)/LEVEL 2 TASKS/Python L2 Task {N}\.pdf$",
     "Python", "L2 - Problem Solving", "Task {1}"),
    (rf"^\./Programming Content/Python \(LEVEL4\)/Python Advanced OOP \(LEVEL 3\)/LEVEL 3 TASKS/Python L3 Task {N}\.pdf$",
     "Python", "L3 - Advanced OOP", "Task {1}"),
    (rf"^\./Programming Content/C\+\+ \(LEVEL 5\)/LEVEL {N}/LEVEL \d+ TASKS/C\+\+ L\d+ Task {N}\.pdf$",
     "C++", "L{1}", "Task {2}"),
    (rf"^\./Programming Content/Mobile App \(LEVEL 2\)/App Inventor Basic \(LEVEL 1\)/Mobile app Tasks \(Level 1\)/Mobile App Task {N}\.pdf$",
     "Mobile App", "L1 - App Inventor Basic", "Task {1}"),
    (rf"^\./Programming Content/Mobile App \(LEVEL 2\)/App Inventor Advanced \(LEVEL 2\)/Mobile app Tasks \(Level 2\)/Mobile App Task {N}\.pdf$",
     "Mobile App", "L2 - App Inventor Advanced", "Task {1}"),
    (rf"^\./Programming Content/Web \(LEVEL 3\)/Java Script Project Junior \(LEVEL 7\)/Java Script Project Junior Tasks/JS Project JR Task {N}\.pdf$",
     "Web", "L7 - JS Project Junior", "Task {1}"),

    # ---- Scratch ---------------------------------------------------------
    (rf"^\./Programming Content/Scratch \(LEVEL 1\)/Scratch \(L1 & L2\)/Scratch Basic \(LEVEL 1\)/Scratch Basic Tasks/[Tt]ask {N}/Task \d+\.pdf$",
     "Scratch", "L1 - Basic", "Task {1}"),
    (rf"^\./Programming Content/Scratch \(LEVEL 1\)/Scratch \(L1 & L2\)/Scratch Advanced \(LEVEL 2\)/Scratch Advanced Tasks/Task {N} Adv/Task \d+ Adv\.pdf$",
     "Scratch", "L2 - Advanced", "Task {1}"),
    (r"^\./Programming Content/Scratch \(LEVEL 1\)/Scratch \(L1 & L2\)/Scratch Basic \(LEVEL 1\)/Summary/(.+?) ?-? ?Summary\.pdf$",
     "Scratch", "L1 - Basic", "Summary {1}"),
    (r"^\./Programming Content/Scratch \(LEVEL 1\)/Scratch \(L1 & L2\)/Scratch Advanced \(LEVEL 2\)/Summary/(.+?) ?-? ?Summary\.pdf$",
     "Scratch", "L2 - Advanced", "Summary {1}"),
    (r"^\./Programming Content/Scratch \(LEVEL 1\)/Scratch AI \(L3 & L4\)/Scratch Ai Basic \(Level 3\)/Summary/Summary session (.+)\.pdf$",
     "Scratch", "L3 - AI Basic", "Summary Session {1}"),
    (r"^\./Programming Content/Scratch \(LEVEL 1\)/Scratch AI \(L3 & L4\)/Scratch Ai Advanced \(Level 4\)/Summary/Summary session (.+)\.pdf$",
     "Scratch", "L4 - AI Advanced", "Summary Session {1}"),

    # ---- Web: per-session summary + homework ----------------------------
    (rf"^\./Programming Content/Web \(LEVEL 3\)/(HTML|CSS Basic|CSS Advanced|CSS Project|Java Script Basic|Java Script Advanced) +\(LEVEL {N}\)/S{N}/Summary/[^/]+\.pdf$",
     "Web", "L{2} - {1}", "Session {3} - Summary"),
    (rf"^\./Programming Content/Web \(LEVEL 3\)/(HTML|CSS Basic|CSS Advanced|Java Script Basic|Java Script Advanced) +\(LEVEL {N}\)/S{N}/Tasks/[^/]+\.pdf$",
     "Web", "L{2} - {1}", "Session {3} - Homework"),
]

COMPILED = [(re.compile(p), c, l, s) for p, c, l, s in RULES]


def tidy(text: str) -> str:
    """Normalises session labels: "S4,5,6" → "S4-6", "2&3" → "2-3"."""
    text = re.sub(r"\s*[,&]\s*S?", "-", text)
    text = re.sub(r"(\d+)(?:-\d+)*-(\d+)", r"\1-\2", text)
    text = text.replace("Java Script", "JavaScript")
    return re.sub(r"\s+", " ", text).strip()


def classify(path: str):
    for regex, course, level, session in COMPILED:
        m = regex.search(path)
        if not m:
            continue
        if course is None:
            return None
        groups = {str(i): g for i, g in enumerate(m.groups(), start=1)}
        fmt = lambda t: tidy(re.sub(r"\{(\d+)\}", lambda x: groups[x.group(1)], t))
        return course, fmt(level), fmt(session) + ".pdf"
    return None


def sh_quote(s: str) -> str:
    return "'" + s.replace("'", "'\\''") + "'"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("pdf_list")
    ap.add_argument("out_script")
    ap.add_argument("map_csv")
    ap.add_argument("--src", default="/sdcard/Discovery Content 2025")
    ap.add_argument("--dst", default="/sdcard/Discovery Tasks")
    ap.add_argument(
        "--only",
        default="Programming Content/",
        help="only take PDFs whose path starts with this (\"\" = everything)",
    )
    args = ap.parse_args()

    with open(args.pdf_list, encoding="utf-8") as f:
        paths = sorted(
            line.strip()
            for line in f
            if line.strip() and line.strip()[2:].startswith(args.only)
        )

    mapped, seen = [], {}
    for path in paths:
        target = classify(path)
        if target is None:
            continue
        rel = "/".join(target)
        if rel in seen:
            print(f"DUPLICATE target {rel}:\n  {seen[rel]}\n  {path}", file=sys.stderr)
            return 1
        seen[rel] = path
        mapped.append((path, rel))

    with open(args.out_script, "w", encoding="utf-8", newline="\n") as out:
        out.write("set -e\n")
        out.write(f"rm -rf {sh_quote(args.dst)}\n")
        for src, rel in mapped:
            dst = f"{args.dst}/{rel}"
            out.write(f"mkdir -p {sh_quote(dst.rsplit('/', 1)[0])}\n")
            out.write(f"cp {sh_quote(args.src + '/' + src[2:])} {sh_quote(dst)}\n")
        out.write(f"cp /data/local/tmp/MAP.csv {sh_quote(args.dst + '/MAP.csv')}\n")
        out.write(f"echo copied {len(mapped)} files\n")

    with open(args.map_csv, "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(["new_path", "original_path"])
        for src, rel in mapped:
            w.writerow([rel, src[2:]])

    print(f"{len(mapped)} of {len(paths)} PDFs mapped")
    return 0


if __name__ == "__main__":
    sys.exit(main())
