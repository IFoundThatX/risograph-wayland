#!/usr/bin/env python3
"""Every gap in the shell comes from the one scale in Theme.qml.

    python3 verify/spacing.py          the check
    python3 verify/spacing.py list     every gap, with its file and line

A gap is a spacing, a margin, a padding, an inset, an offset or a place. It is
written with the scale's names (hair, tight, near, apart, gutter, pad, edge) or
a frame's or a shadow's, or it follows from other sizes, as what stands in the
middle does. A number typed in is a fault, but for the few drawings on the list
below. So is a radius for one corner only: without 3D, Qt cuts that corner out
of the window (see ui/Head.qml). And so is a size, a place or a condition that
asks another part whether it is shown: Qt says no while what holds it is hidden,
and the box was gone from the bar for that. Ask what it goes by. Standard library
only."""
import os, re, sys

SHELL = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "shell")
SCALE = {"hair": 2, "tight": 4, "near": 8, "apart": 12, "gutter": 16, "pad": 20, "edge": 16}
FRAME = {"border", "borderLarge", "elevSmall", "elevMedium", "elevLarge", "column", "barHeight"}
GAP = re.compile(r"(?<![\w.])((?:\w+\.)*(?:spacing|(?!letter)\w+Spacing|\w*[mM]argins?|\w*[pP]adding|pad[XY]?|\w*Pad|gap|\w*Gap|inset|\w*Inset|\w*Offset|x|y))\s*:\s*([^;{}\n]*)")
CORNER = re.compile(r"\b(?:top|bottom)(?:Left|Right)Radius\b")
ASKED = re.compile(r"\b\w+\.visible\b(?!\s*:)")
SWAYS = ("services/Sway.qml", "n.visible")      # what sway says of a window
# What has numbers of its own: a drawing, or something on its way in.
OWN = [
    ("desk/Desk.qml", "anchors.verticalCenterOffset", "10", "the card comes up from there"),
    ("desk/CaseCard.qml", "y", "Math.round(tty.width / 2 * Math.sin(Theme.tilt * Math.PI / 180))", "the clock, by how far the case file's turn brings its side down"),
    ("notices/NoticeCard.qml", "y", "10", "a notice comes up from there"),
    ("panels/LooksPanel.qml", "x", "14", "the tiny desktop: its bar"),
    ("panels/LooksPanel.qml", "y", "4", "the tiny desktop: its bar"),
    ("panels/LooksPanel.qml", "x", "26", "the tiny desktop: its bar"),
    ("panels/LooksPanel.qml", "y", "6", "the tiny desktop: its bar, a window's dots"),
    ("panels/LooksPanel.qml", "x", "parent.width - width - 14", "the tiny desktop: its bar"),
    ("panels/LooksPanel.qml", "x", "6", "the tiny desktop: a window's dots"),
    ("ui/Brand.qml", "gap", "plate ? Theme.gutter : Math.round(size * 0.5)", "a name set by its size"),
    ("ui/Dashes.qml", "x", "Math.round(index * (root.width - width) / (root.count - 1))", "the dashes, over their width"),
    ("ui/Dots.qml", "spacing", "Math.round(size * 0.6)", "a window's dots, by their size"),
    ("ui/Kbd.qml", "anchors.verticalCenterOffset", 'cap.modelData === "" ? 1 - this.cap / 2 : 0', "the dots of a run, up to the middle"),
    ("ui/Plate.qml", "padX", "Theme.border + Math.round(fitted * 0.34)", "a name set by its size"),
    ("ui/Plate.qml", "padY", "Theme.border + Math.round(fitted * 0.3)", "a name set by its size: a tail has room in it"),
]
faults = []


def fail(where, what):
    faults.append(what)
    print("FAIL  %s: %s" % (where, what))


def code(text):
    """The text without its comments, and with nothing in its strings."""
    text = re.sub(r"/\*.*?\*/", lambda m: "\n" * m[0].count("\n"), text, flags=re.S)
    return re.sub(r'"(?:\\.|[^"\\\n])*"|//[^\n]*', lambda m: '""' if m[0][0] == '"' else "", text)


def typed(value):
    """Why this is no gap of the scale's, or nothing."""
    for name in re.findall(r"\bTheme\.(\w+)", value):
        if name not in SCALE and name not in FRAME and name != "span":
            return "Theme.%s is no gap" % name
    if re.search(r"\bTheme\.(?!span)\w+\s*[*/]|[*/]\s*Theme\.(?!span)", value):
        return "a part or so many of one is none of the scale"
    for m in re.finditer(r"(?<![\w.])\d+(?:\.\d+)?", value):
        # Half of what is left over puts a thing in the middle.
        if float(m[0]) != 0 and not (m[0] == "2" and re.search(r"[\w)] / $", value[:m.start()])):
            return "%s is typed in" % m[0]
    return ""


def main():
    count, files, used = 0, 0, set()
    with open(os.path.join(SHELL, "services", "Theme.qml"), encoding="utf-8") as f:
        theme = code(f.read())
    for name, want in SCALE.items():
        m = re.search(r"readonly property int %s: (\d+)" % name, theme)
        if not m or int(m[1]) != want:
            fail("services/Theme.qml", "%s is %s, not %d" % (name, m[1] if m else "gone", want))
    for top, dirs, names in os.walk(SHELL):
        dirs.sort()
        for name in sorted(names):
            path = os.path.relpath(os.path.join(top, name), SHELL)
            if not name.endswith(".qml") or path == "services/Theme.qml":
                continue
            files += 1
            with open(os.path.join(top, name), encoding="utf-8") as f:
                lines = code(f.read()).split("\n")
            for at, line in enumerate(lines, 1):
                if CORNER.search(line):
                    fail("%s:%d" % (path, at), "a radius for one corner: without 3D it is a hole in the window")
                for m in ASKED.finditer(line):
                    if (path, m[0]) != SWAYS:
                        fail("%s:%d" % (path, at), "%s is no while what holds it is hidden: ask what it goes by" % m[0])
                for m in GAP.finditer(line):
                    key, value = m[1], m[2].strip()
                    count += 1
                    if sys.argv[1:] == ["list"]:
                        print("%s:%d  %s: %s" % (path, at, key, value))
                    own = [i for i, o in enumerate(OWN) if o[:3] == (path, key, value)]
                    if own:
                        used.update(own)
                        continue
                    why = typed(value)
                    if why:
                        fail("%s:%d" % (path, at), "%s: %s, %s" % (key, value, why))
    for i, o in enumerate(OWN):
        if i not in used:
            fail(o[0], "no %s: %s there any more: take it off the list in spacing.py" % (o[1], o[2]))
    print("%s  %d gaps in %d files, %d drawings with their own" % ("FAIL" if faults else "ok  ", count, files, len(OWN)))
    return 1 if faults else 0


if __name__ == "__main__":
    sys.exit(main())
