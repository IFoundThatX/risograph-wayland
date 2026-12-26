#!/usr/bin/env python3
"""Labels, icons and keycaps in the middle of their boxes, rows on two lines.

    python3 verify/centred.py            the check, dark and light
    python3 verify/centred.py FOLDER     the same, and keep the pictures there

Quickshell draws the shell's parts, its panels, the desk's card and a notice
(verify/scene.qml) in a home made for it, without a screen. Then the pictures
are measured, by the ink that is seen:

  middle   what a button, chip, stamp, keycap or tile holds has the same room
           on opposite sides, and capitals stand at mid-height, to the pixel
  lines    a full row of a panel begins on its left line and ends on its right
           one, with a gutter between its boxes
  sharp    a frame stands on whole pixels
  whole    nothing is cut, over another thing or out of its panel, and every
           panel has its full size on a screen of 1280x720
  still    an error in the target panel does not move the panel
  card     on the desk, the name, the case file and the clock share one middle

The bar, the messages and the lock are windows and need a session: they are
made of the same parts. Needs qs (Quickshell). Standard library only."""
import collections, json, os, shutil, subprocess, sys, tempfile
from multiprocessing import Pool

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PAD, RULE, GUTTER, SHADOW = 20, 3, 16, 6
HELD = {"Btn", "Tool", "Toggle", "Choice", "Stamp", "Tag", "BarChip", "Tile"}    # what stands in the middle of its box
WALLS = ["bone-skull", "blackbird", "duel", "enso", "halftone-sun", "jolly-roger", "kanbara-snow", "lake-suwa", "red-sky", "samurai-cliff", "sunset-peaks"]
faults, counts = [], collections.Counter()


def fail(where, what):
    faults.append("%s: %s" % (where, what))


def draw(theme, out):
    """The scene in one theme: a picture and a list for each step."""
    with tempfile.TemporaryDirectory(prefix="riso-scene.") as top:
        home, data, run, stubs = (os.path.join(top, d) for d in ("home", "home/.local/share", "run", "bin"))
        kept = os.path.join(data, "risograph")
        for d in (kept + "/sway", kept + "/bin", data + "/fonts", data + "/applications", home + "/.config", home + "/.local/state", stubs):
            os.makedirs(d)
        os.mkdir(run, 0o700)
        shutil.copytree(os.path.join(REPO, "shell"), top + "/shell")
        shutil.copy(os.path.join(REPO, "verify", "scene.qml"), top + "/shell/shell.qml")
        shutil.copytree(os.path.join(REPO, "themes"), kept + "/themes")
        shutil.copy(os.path.join(REPO, "sway", "keys.conf"), kept + "/sway")
        os.symlink(os.path.join(REPO, "fonts"), data + "/fonts/risograph")
        for name in ("Foot", "Firefox", "Burp Suite"):
            with open("%s/applications/%s.desktop" % (data, name.split()[0].lower()), "w") as f:
                f.write("[Desktop Entry]\nType=Application\nName=%s\nGenericName=An app\nExec=true\n" % name)
        with open(top + "/grey.ppm", "wb") as f:
            f.write(b"P6\n2 2\n255\n" + b"\x60" * 12)
        # Nothing the shell may call reaches this machine: riso only names
        # the wallpapers, and the rest does nothing.
        script = "#!/bin/sh\n[ \"$1 $2\" = 'wall names' ] || exit 0\nprintf '%s\\n' " + " ".join("'%s\t%s/grey.ppm'" % (w, top) for w in WALLS) + "\n"
        address = "#!/bin/sh\n[ \"$1\" != -o ] || echo '3: tun0    inet 10.10.14.7/23 scope global tun0'\n"
        for path, text in ((kept + "/bin/riso", script), (stubs + "/ip", address), (stubs + "/systemctl", "#!/bin/sh\n")):
            with open(path, "w") as f:
                f.write(text)
            os.chmod(path, 0o755)
        env = {"PATH": stubs + ":/usr/local/bin:/usr/bin:/bin", "HOME": home, "XDG_RUNTIME_DIR": run, "XDG_CACHE_HOME": top + "/cache",
               "XDG_CONFIG_HOME": home + "/.config", "XDG_DATA_HOME": data, "XDG_DATA_DIRS": data, "XDG_STATE_HOME": home + "/.local/state",
               "LANG": "C.UTF-8", "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software", "SCENE_OUT": out, "SCENE_THEME": theme, "SCENE_GREY": top + "/grey.ppm"}
        p = subprocess.run(["qs", "-p", top + "/shell"], env=env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
    log = p.stdout.decode(errors="replace")
    if p.returncode or "ERROR" in log:
        fail(theme, "the scene did not draw\n" + "\n".join("      " + line for line in log.split("\n") if "ERROR" in line or "SCENE" in line))
    return log


class Picture:
    def __init__(self, path):
        with open(path, "rb") as f:
            assert f.readline() == b"P6\n"
            self.w, self.h = map(int, f.readline().split())
            f.readline()
            self.data = f.read()

    def ink(self, x0, y0, x1, y1, corner=0):
        """Where the ink in a box begins and ends, to a part of a pixel: what
        is not the colour most of it has. The corners belong to the frame."""
        x0, y0, x1, y1 = max(0, round(x0)), max(0, round(y0)), min(self.w, round(x1)), min(self.h, round(y1))
        if x1 - x0 < 3 or y1 - y0 < 3:
            return None
        rows = [self.data[3 * (y * self.w + x0):3 * (y * self.w + x1)] for y in range(y0, y1)]
        wide, high = x1 - x0, y1 - y0
        ground = collections.Counter(row[i:i + 3] for row in rows for i in range(0, 3 * wide, 3)).most_common(1)[0][0]
        g0, g1, g2 = ground
        cols, lines, most = [0] * wide, [0] * high, 0
        for y, row in enumerate(rows):
            if row == ground * wide:
                continue
            edge = corner if y < corner or y >= high - corner else 0
            for x in range(edge, wide - edge):
                i = 3 * x
                d = max(abs(row[i] - g0), abs(row[i + 1] - g1), abs(row[i + 2] - g2))
                if d > cols[x]:
                    cols[x] = d
                if d > lines[y]:
                    lines[y] = d
        most = max(cols)
        if most < 24:
            return None

        def end(v):
            # A faint thing, as the star of a level, by its own strength.
            first = next(i for i, d in enumerate(v) if d > 0.1 * most)
            own = max(v[first:first + 6])
            first = next(i for i, d in enumerate(v) if d > 0.12 * own)
            return first + 1 - min(1, v[first] / (0.95 * own))

        def ends(v):
            return end(v), len(v) - end(v[::-1])
        left, right = ends(cols)
        top, bottom = ends(lines)
        return x0 + left, y0 + top, x0 + right, y0 + bottom


def within(items):
    """For each item, what is in it at any depth."""
    kids = collections.defaultdict(list)
    for it in items:
        kids[it["p"]].append(it)

    def under(i):
        for c in kids[i]:
            yield c
            yield from under(c["i"])
    return under


def middle(where, scene, picture):
    under, by = within(scene["items"]), {it["i"]: it for it in scene["items"]}
    for it in scene["items"]:
        cap = it["t"] == "Raised" and it["p"] in by and by[it["p"]]["t"] == "Kbd"
        if "box" not in it or it.get("tilt") or not (it["t"] in HELD or cap or it["t"] == "Field"):
            continue
        box, inner = it["box"], [i for i in under(it["i"])]
        texts = [i for i in inner if "text" in i and i["a"] > 0.05]
        if not texts:
            continue
        counts["boxes"] += 1
        edge, off = box["border"], box["shift"]
        x0, y0, x1, y1 = it["x"] + off + edge, it["y"] + off + edge, it["x2"] + off - edge, it["y2"] + off - edge
        name = "%s %s" % (it["t"] if not cap else "Kbd", " ".join("<%s>" % i["icon"] if "icon" in i else i["text"] for i in texts))
        for i in texts:
            # Capitals at mid-height, or half a pixel off in an odd box.
            if i["text"] == "…":
                ink = picture.ink(x0 + 1, y0 + 1, x1 - 1, y1 - 1)
                if not ink or abs((ink[1] + ink[3]) - (y0 + y1)) / 2 > 1:
                    fail(where, "%s: the dots are off mid-height" % name)
            elif "icon" not in i and i["lines"] == 1 and it["t"] != "Tile" and i["text"] != "★":
                up = i["base"] - i["cap"] / 2 - (y0 + y1) / 2
                if abs(up) > 0.51:
                    fail(where, "%s: the capitals of %s are %.1f px off mid-height" % (name, i["text"], up))
            elif "icon" in i:
                ink = picture.ink(i["x"], y0, i["x2"], y1)
                if ink and abs((ink[1] + ink[3]) - (y0 + y1)) / 2 > 0.85:
                    fail(where, "%s: the icon is %.1f px off mid-height" % (name, ((ink[1] + ink[3]) - (y0 + y1)) / 2))
        if it["t"] == "Field":
            continue
        corner = max(0, round(box["radius"]) - edge + 1) if box["radius"] else 0
        ink = picture.ink(x0, y0, x1, y1, corner)
        if not ink:
            fail(where, "%s: nothing is drawn in it" % name)
            continue
        side = ((ink[0] - x0) - (x1 - ink[2])) / 2
        if abs(side) > 0.8:
            fail(where, "%s: %.1f px to the %s of the middle" % (name, abs(side), "right" if side > 0 else "left"))


def seen(items, by):
    """The items without what a list or a field hides: those beyond its end."""
    kept = []
    for it in items:
        p = it["p"]
        while p in by:
            c = by[p]
            if c.get("clip") and (it["y"] >= c["y2"] or it["y2"] <= c["y"] or it["x"] >= c["x2"] or it["x2"] <= c["x"]):
                break
            p = c["p"]
        else:
            kept.append(it)
    return kept


def sharp(where, scene):
    """A frame stands on whole pixels, or its lines blur."""
    for it in scene["items"]:
        if "box" in it and it["box"]["border"] and not it.get("tilt"):
            off = [v for v in (it["x"], it["y"], it["x2"], it["y2"]) if abs(v - round(v)) > 0.02]
            counts["frames"] += 1
            if off:
                fail(where, "a %s stands between two pixels, at %g, %g to %g, %g" % (it["t"], it["x"], it["y"], it["x2"], it["y2"]))


def panel(where, scene):
    by, under = {it["i"]: it for it in scene["items"]}, within(scene["items"])
    frame = next(it for it in scene["items"] if "box" in it and it["box"]["border"] == RULE)
    left, right = frame["x"] + RULE + PAD, frame["x2"] - RULE - PAD
    low = frame["y2"] - RULE - PAD
    inside = seen([it for it in under(frame["i"]) if it["a"] > 0.05], by)
    clips = {i["i"] for it in inside if it.get("clip") for i in under(it["i"])}
    keycap = {it["i"] for it in inside if by[it["p"]]["t"] == "Kbd"}
    # Full rows: from one line to the other, a gutter apart.
    faces = [it for it in inside if "box" in it]
    nested = {i["i"] for it in faces for i in under(it["i"])}
    rows = collections.defaultdict(list)
    for it in faces:
        if it["i"] not in nested and it["i"] not in keycap:
            rows[round(it["y"] * 2)].append(it)
    for row in rows.values():
        row.sort(key=lambda it: it["x"])
        if len(row) < 2 and row[0]["x2"] - row[0]["x"] < 0.6 * (right - left):
            continue
        counts["rows"] += 1
        if abs(row[0]["x"] - left) > 0.01 or abs(row[-1]["x2"] - right) > 0.01:
            fail(where, "a row of %d goes from %g to %g, not from %g to %g" % (len(row), row[0]["x"], row[-1]["x2"], left, right))
        for a, b in zip(row, row[1:]):
            if abs(b["x"] - a["x2"] - GUTTER) > 0.01:
                fail(where, "%g px between two boxes of a row, not %d" % (b["x"] - a["x2"], GUTTER))
    # Nothing out of the panel's lines, but for its title bar's own.
    for it in inside:
        if it["i"] in clips:
            continue
        end = it.get("end", it["x2"]) if "text" in it else it["x2"]
        if ("text" in it or "box" in it) and (it["x"] < left - 0.6 or end > right + 0.6 or it["y2"] > low + 0.6) and it["y"] > frame["y"] + 40:
            fail(where, "%s stands out of the panel's lines" % (it.get("text") or it["t"]))
    # Nothing cut, nothing over another.
    words = [it for it in inside if "text" in it and it["i"] not in clips and not it.get("tilt")]
    for it in words:
        if it.get("cut"):
            fail(where, "%s is cut" % it["text"])
    spots = [(it["x"], it["base"] - it["cap"] if it["lines"] == 1 else it["y"], it.get("end", it["x2"]), it["base"] if it["lines"] == 1 else it["y2"], it) for it in words if "icon" not in it]
    for n, (ax, ay, ax2, ay2, a) in enumerate(spots):
        for bx, by, bx2, by2, b in spots[n + 1:]:
            if min(ax2, bx2) - max(ax, bx) > 0.5 and min(ay2, by2) - max(ay, by) > 0.5:
                fail(where, "%s is over %s" % (a["text"], b["text"]))
    for n, a in enumerate(faces):
        for b in faces[n + 1:]:
            w, h = min(a["x2"], b["x2"]) - max(a["x"], b["x"]), min(a["y2"], b["y2"]) - max(a["y"], b["y"])
            if w > 0.5 and h > 0.5 and b["i"] not in {i["i"] for i in under(a["i"])} and a["i"] not in {i["i"] for i in under(b["i"])}:
                fail(where, "two boxes are over each other")
    tall = frame["y2"] - frame["y"]
    if scene["room"] and tall > scene["room"]:
        fail(where, "%g px tall, with %g on the screen" % (tall, scene["room"]))
    if frame["x2"] - frame["x"] > 1280 - 2 * GUTTER:
        fail(where, "%g px wide" % (frame["x2"] - frame["x"]))


def card(where, scene):
    """On the desk: the name, the case file with its clock, and the stamps."""
    boxes = [it for it in scene["items"] if "box" in it]
    under = within(scene["items"])
    nested = {i["i"] for it in boxes for i in under(it["i"])}
    faces = sorted((it for it in boxes if it["i"] not in nested), key=lambda it: it["y"])
    small = [it for it in faces if it["t"] in ("Tag", "Stamp")]
    rest = [it for it in faces if it not in small]
    if "none" in where:
        first, tile, start = sorted(rest, key=lambda it: (round(it["y"] / 40), it["x"]))[:3]
        if abs(first["x"] - start["x"]) > 0.5 or abs(tile["x2"] - start["x2"]) > 0.5:
            fail(where, "the name goes from %g to %g, the card under it from %g to %g" % (first["x"], tile["x2"], start["x"], start["x2"]))
        return
    name, lower = rest[0], rest[1:]
    at = (name["x"] + name["x2"]) / 2
    for what, group in (("the case file and its clock", lower), ("the stamps", small)):
        if group:
            mid = (min(it["x"] for it in group) + max(it["x2"] for it in group)) / 2
            if abs(mid - at) > 1:
                fail(where, "the middle of %s is %.1f px off the name's" % (what, mid - at))
    if scene["width"] - 32 > 2528:
        fail(where, "wider than the screen")


def look(job):
    theme, out = job
    draw(theme, out)
    scenes = {}
    for name in sorted(os.listdir(out)):
        if not name.endswith(".json"):
            continue
        with open(os.path.join(out, name), encoding="utf-8") as f:
            scene = scenes[name[:-5]] = json.load(f)
        where = "%s %s" % (theme, name[:-5])
        counts["scenes"] += 1
        if not name.startswith("card-long"):
            middle(where, scene, Picture(os.path.join(out, name[:-5] + ".ppm")))
        sharp(where, scene)
        if name.startswith("panel-"):
            panel(where, scene)
        if name.startswith("card-"):
            card(where, scene)
    if len(scenes) < 32:
        fail(theme, "%d scenes of 32" % len(scenes))
    elif scenes["panel-target-error"]["settled"] != scenes["panel-target-box"]["settled"]:
        fail(theme, "the target panel moves when it has an error to show")
    return faults, counts


def main():
    if not shutil.which("qs"):
        print("skipped: there is no Quickshell (qs) here to draw with")
        return 3
    with tempfile.TemporaryDirectory(prefix="riso-centred.") as top:
        keep = sys.argv[1] if len(sys.argv) > 1 else top
        folders = [(theme, os.path.join(keep, theme)) for theme in ("dark", "light")]
        for _, folder in folders:
            os.makedirs(folder, exist_ok=True)
        with Pool(2) as pool:
            for wrong, seen_there in pool.map(look, folders):
                faults.extend(wrong)
                counts.update(seen_there)
    for line in faults[:40]:
        print("FAIL  " + line)
    if len(faults) > 40:
        print("      and %d more" % (len(faults) - 40))
    print("%s  %d scenes, %d boxes with their contents in the middle, %d frames on whole pixels, %d rows from line to line" % ("FAIL" if faults else "ok  ", counts["scenes"], counts["boxes"], counts["frames"], counts["rows"]))
    return 1 if faults else 0


if __name__ == "__main__":
    sys.exit(main())
