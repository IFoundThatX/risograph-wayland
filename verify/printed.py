#!/usr/bin/env python3
"""What riso, flags, extractPorts and the installer print: one left edge, one
column for the names and one for what they mean.

    python3 verify/printed.py sheets   the sheets, in terminals of every width
                                       from 48 to 200 columns and in a pipe
    python3 verify/printed.py readme   the README lists what riso help does
    python3 verify/printed.py htb      the screen of riso htb, at every size
    python3 verify/printed.py tmux     the foot of a full tmux
    python3 verify/printed.py prompt   the prompt, in bash and in zsh
    python3 verify/printed.py titles   the window's title, in both
    python3 verify/printed.py          all six

A sheet opens and ends with one empty line. Its stamp's letters, the names, the
commands and the sentences begin in column 3; a value in column 11 and what a
command does in column 36 of the same line, or under it where the terminal has no
room for both.
No line is wider than the terminal, but for a value that must stay whole.

The prompt is one line that leaves four columns to type in, also in the half
that the next window leaves of a terminal wider than high, and in the place that
a window in fullscreen or in tabs goes back to. It shows as much as that allows:
the box and the whole way, else the folder's own name (nothing in the box's own
folder), else the box alone, else its $.

A window's title is no longer than sway's title bar has room for, or than 64
letters, and no shorter than it must be: a command loses its end, a folder the
first ones on its way, for a "…". A folder's title stays whole in that half, too:
the box and the way, else the box alone in the box's own folder. Where the half has
no room for it, all of the bar counts.
The terminal's text begins under the first dot of that bar.

It runs the commands in a home made for them, with stand-ins for the desktop's
programs. RISO_SH names the shell that runs them (dash on Debian and Parrot);
sh is the default. Standard library only."""
import collections, fcntl, functools, importlib.machinery, importlib.util, json, os, pty, pwd, random, re, shutil, socket, struct, subprocess, sys, tempfile, termios, time, types
from concurrent.futures import ThreadPoolExecutor
from multiprocessing import Pool

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SH = os.environ.get("RISO_SH", "sh")
WIDTHS = [*range(48, 101), 120, 132, 200]
faults = []


def fail(what, line=None):
    faults.append(what if line is None else "%s\n      |%s" % (what, line))


# ------------------------------------------------------------------ sheets
# Where the lines of a sheet may begin and where their second part does, with
# room for two columns and without. A part is what two spaces set apart.
USE = {"wide": ({3, 36}, {36}), "narrow": ({3, 5}, set())}
ROWS = {"wide": ({3, 11}, {11}), "narrow": ({3, 11}, {11})}
SETTINGS = {"over": 20, "wide": ({3, 45}, {20}), "narrow": ({3, 20}, {20})}
DOCTOR = {"over": 19, "wide": ({3, 5, 19}, {19}), "narrow": ({3, 5, 19}, {19})}
BOTH = {"wide": ({3, 11, 36}, {11, 36}), "narrow": ({3, 5, 11}, {11})}
LIST = {"wide": ({3}, set()), "narrow": ({3}, set())}
SHEETS = [
    ("riso help", USE), ("riso help target", USE), ("riso htb --help", USE), ("flags --help", USE), ("installer --help", USE),
    ("extractPorts --help", BOTH), ("extractPorts one", ROWS), ("extractPorts many", ROWS), ("extractPorts two", ROWS),
    ("riso target", ROWS), ("flags", ROWS), ("riso settings", SETTINGS), ("riso doctor", DOCTOR), ("riso doctor (ill)", DOCTOR),
    ("riso wall list", LIST),
]


def write(path, text, mode=0o644):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    os.chmod(path, mode)


def home(top):
    """A home with Risograph in it, a box on it, and stand-ins for what the
    desktop's programs answer: nothing outside it is touched."""
    share = top + "/.local/share/risograph"
    shutil.copytree(REPO + "/themes", share + "/themes")
    for name in ("riso", "extractPorts", "riso-htb"):
        os.makedirs(share + "/bin", exist_ok=True)
        shutil.copy(REPO + "/bin/" + name, share + "/bin/" + name)
    os.symlink("riso", share + "/bin/flags")
    for name in ("duel", "lake-suwa", "enso", "a-wallpaper-with-a-long-name"):
        write(share + "/wallpapers/%s.jpg" % name, "")
    write(top + "/.config/risograph/settings", "MOTION=off\nCASES=~/a/folder/for/the/boxes/that/is/long\n", 0o600)
    write(top + "/.local/state/risograph/target", "IP=dead:beef:1234:5678:9abc:def0:1234:5678\nNAME=The-Longest-Box-Name-That-Fits32\nPLATFORM=pg\nLEVEL=insane\nSTARTED=1000\nOWN_USER=2000\n")
    box = top + "/a/folder/for/the/boxes/that/is/long/the-longest-box-name-that-fits32"
    write(box + "/user.txt", "0f3b1c9e5d7a4b2c8e6f0a1b2c3d4e5f\n")
    write(box + "/loot/root.txt", "9a8b7c6d5e4f30211223344556677889\n")
    ports = [53, 80, 88, 135, 139, 389, 445, 464, 593, 636, 3268, 3269, 5985, 9389, 47001, 49664, 49665]
    line = "Host: %s ()\tPorts: %s\n"
    write(box + "/one", line % ("10.10.11.42", "22/open/tcp//ssh///, 80/open/tcp//http///"))
    write(box + "/many", line % ("10.10.11.42", ", ".join("%d/open/tcp//x///" % n for n in ports)))
    write(box + "/two", line % ("10.10.11.42", "22/open/tcp//x///, 161/open|filtered/udp//x///") + line % ("dead:beef::250:56ff:feb9:1", "80/open/tcp//x///"))
    # The installer's own lines, as far as its help: it is never run.
    with open(REPO + "/install.sh", encoding="utf-8") as f:
        source = f.read()
    own = source[source.index("\nCOLS=0\n"):source.index("\nVERSION=")]
    write(share + "/bin/installer", "set -eu\nVERSION=4.0\n%s\nusage\n" % own)
    for name, says in (("sway", ""), ("foot", "foot version: 1.21.0 +pgo"), ("grim", ""), ("slurp", ""), ("wl-copy", ""), ("jq", ""), ("swaylock", ""),
                       ("qs", "Quickshell 0.3.0 (revision 0, distributed by: nobody)"), ("wf-recorder", ""), ("swaymsg", ""), ("systemctl", ""), ("tmux", "")):
        write(top + "/bin/" + name, "#!/bin/sh\necho '%s'\n" % says, 0o755)
    write(top + "/bin/fc-match", "#!/bin/sh\nprintf %s \"$3\"\n", 0o755)
    # A clock that stands: a minute that passes between two sheets is no fault.
    write(top + "/bin/date", "#!/bin/sh\ncase \"$*\" in +%%s) echo 1798300000 ;; *) exec %s \"$@\" ;; esac\n" % shutil.which("date"), 0o755)
    write(top + "/bin/ip", "#!/bin/sh\necho '3: tun0    inet 10.10.14.7/23 scope global tun0'\n", 0o755)
    return share, box


class Sheet:
    """A command's output: its lines, and which cells a stamp covers: those
    with a ground of their own."""

    def __init__(self, raw):
        self.raw, self.lines, self.stamps, on = raw, [], [], False
        for line in raw.replace("\r\n", "\n").split("\n"):
            text, cells = "", []
            for part in re.split("(\033\\[[0-9;]*m)", line):
                if part.startswith("\033["):
                    on = bool(re.search(r"[\[;](4[0-8]|7)(;|m)", part)) or (on and part not in ("\033[0m", "\033[m"))
                else:
                    cells += [on] * len(part)
                    text += part
            self.lines.append(text)
            self.stamps.append(cells)


def run(top, box, command, columns):
    """In a terminal of so many columns, or in a pipe when that is 0."""
    ill = command.endswith("(ill)")
    name, *args = command.replace(" (ill)", "").split()
    env = {"HOME": top, "PATH": "%s/bin:%s" % (top, os.environ["PATH"]), "LANG": "C.UTF-8", "TERM": "xterm",
           "XDG_CONFIG_HOME": top + "/.config", "XDG_DATA_HOME": top + "/.local/share", "XDG_STATE_HOME": top + "/.local/state", "XDG_RUNTIME_DIR": top + "/run"}
    if ill:     # no programs but sh's own, a setting that does not count, errors in the log
        env.update(PATH=top + "/few", XDG_CONFIG_HOME=top + "/ill", XDG_STATE_HOME=top + "/ill")
    argv = [SH if not ill else top + "/few/" + os.path.basename(SH), top + "/.local/share/risograph/bin/" + name, *args]
    if not columns:
        p = subprocess.run(argv, cwd=box, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=30)
        return Sheet(p.stdout.decode())
    ours, its = pty.openpty()
    fcntl.ioctl(its, termios.TIOCSWINSZ, struct.pack("HHHH", 40, columns, 0, 0))
    p = subprocess.Popen(argv, cwd=box, env=env, stdin=subprocess.DEVNULL, stdout=its, stderr=its)
    os.close(its)
    # Linux ends a pty's output with an error, and once in many thousands of
    # commands before their last words: read on when the command is over.
    out, over = b"", False
    while True:
        try:
            part = os.read(ours, 65536)
        except OSError:
            part = b""
        if not part and over:
            break
        if not part:
            p.wait()
            over = True
        out += part
    os.close(ours)
    return Sheet(out.decode())


def judge(command, columns, sheet, kind):
    where = "%s in %s" % (command, "%d columns" % columns if columns else "a pipe")
    lines, stamps = sheet.lines, sheet.stamps
    if lines[-1:] == [""]:      # what follows the last newline
        lines, stamps = lines[:-1], stamps[:-1]
    if len(lines) < 5 or lines[0] or lines[-1] or not lines[1] or not lines[-2]:
        return fail("%s: not one empty line before it and one after it" % where, "\n      |".join(lines[:3] + ["…"] + lines[-3:]))
    if any(not a and not b for a, b in zip(lines, lines[1:])):
        fail("%s: two empty lines together" % where)
    # The stamp: its letters over the names, and what it says a gap after it.
    if lines[1][:3] != "   " or lines[1][3:4] in ("", " "):
        fail("%s: the stamp's letters do not begin in column 3" % where, lines[1])
    if columns and (True not in stamps[1] or stamps[1].index(True) != 2):
        fail("%s: the stamp does not begin in column 2" % where, lines[1])
    if not columns and "\033" in sheet.raw:
        fail("%s: colours" % where)
    # What it says stands over the rows' values where the stamp leaves the
    # room, else two blanks behind it, or below it in a narrow terminal.
    name = re.match(r"   [A-Z]+(?: [A-Z]+)* ", lines[1] + " ")
    if name and lines[1][name.end():].strip():
        begins = len(lines[1]) - len(lines[1][name.end():].lstrip())
        length, over = len(lines[1]) - begins, kind.get("over", 11)
        due = name.end() + 2
        if over > name.end() and not (columns and over + length > columns):
            due = over
        if begins != due:
            fail("%s: what the stamp says begins in column %d, not %d" % (where, begins, due), lines[1])
    body = 3 if not lines[2] else 4
    if lines[body - 1]:
        fail("%s: no empty line under the stamp" % where, lines[body - 1])
    for before, text in zip(lines, lines[1:]):
        if re.match(r" *next( |$)", text) and before:
            fail("%s: no empty line before what comes next" % where, before + "\n      |" + text)
    first, second = kind["wide" if not columns or columns >= 72 else "narrow"]
    for text, stamped in list(zip(lines, stamps))[1:]:
        if text != text.rstrip() and stamped[-1:] != [True] and columns:
            fail("%s: blanks at the end of a line" % where, text + "|")
        if columns and len(text) > columns and text[:1] == " ":
            fail("%s: a line of %d columns" % (where, len(text)), text)
    for before, text, stamped in list(zip([""] + lines, lines, stamps))[body:]:
        if not text:
            continue
        begins = len(text) - len(text.lstrip())
        # What a command does begins on the command's own line.
        if begins == 36 and (before[34:36] != "  " or not before[36:].strip()):
            fail("%s: a command is too long for its column" % where, before + "\n      |" + text)
        # What must stay whole and has no room beside its name begins at the
        # margin when it needs all of the line.
        if begins == 0 and columns and len(text) > columns - 3:
            continue
        if begins not in first:
            fail("%s: a line begins in column %d" % (where, begins), text)
        gap = re.search(r"\S {2,}(?=\S)", text)
        # A name and its value, or a command and what it does. What follows a
        # value has no column of its own.
        if gap and begins == 3 and gap.end() not in second and True not in stamped[:gap.end() + 1]:
            fail("%s: a second part in column %d" % (where, gap.end()), text)


def sheets():
    with tempfile.TemporaryDirectory(prefix="riso-printed.") as top:
        share, box = home(top)
        # An ill desktop: nothing but the shell's own tools.
        few = "awk basename cat cut date dirname env expr fold grep head id ls mkdir mktemp printf readlink rm sed sort stty tail tr uname wc".split() + [os.path.basename(SH)]
        os.mkdir(top + "/few")
        for tool in few:
            path = shutil.which(tool)
            if path:
                os.symlink(os.path.realpath(path) if tool != os.path.basename(SH) else path, top + "/few/" + tool)
        write(top + "/ill/risograph/settings", "FONT_SIZE=4000\nTHEME=a word that is none of its values\n", 0o600)
        write(top + "/ill/risograph/shell.log", "  ERROR: something the shell would say about a file of its own, and long enough to need more than a line\n")
        jobs = [(command, kind, columns) for command, kind in SHEETS for columns in [0, *WIDTHS]]
        with ThreadPoolExecutor(8) as pool:
            outs = list(pool.map(lambda j: run(top, box, j[0], j[2]), jobs))
        for (command, kind, columns), sheet in zip(jobs, outs):
            judge(command, columns, sheet, kind)
        # In a pipe it is the sheet of a wide terminal, without its colours and
        # the blanks they fill round a stamp.
        def words(sheet):
            return [line.split() for line in sheet.lines]
        wide = {command: words(sheet) for (command, _, columns), sheet in zip(jobs, outs) if columns == 200}
        for (command, _, columns), sheet in zip(jobs, outs):
            if columns == 0 and words(sheet) != wide[command]:
                other = next((a for a, b in zip(words(sheet), wide[command]) if a != b), "")
                fail("%s: a pipe gets another text than a wide terminal" % command, " ".join(other))
    return "%d sheets in %d widths and in a pipe" % (len(SHEETS), len(WIDTHS))


# ------------------------------------------------------------------ readme
def readme():
    with tempfile.TemporaryDirectory(prefix="riso-printed.") as top:
        _, box = home(top)
        own = [line[3:] for line in run(top, box, "riso help", 0).lines]
    with open(REPO + "/README.md", encoding="utf-8") as f:
        told = re.search(r"```text\n(BOX\n.*?)```", f.read(), re.S)
    told = told[1].split("\n")[:-1] if told else []
    own = own[own.index("BOX"):-2] if "BOX" in own else own
    if told != own:
        a, b = next(((a, b) for a, b in zip(told + [""], own + [""]) if a != b), ("", ""))
        fail("README.md: its commands are not riso help's", "%s\n      |%s" % (a, b))
    return "%d lines of commands" % len(told)


# --------------------------------------------------------------------- htb
class Screen:
    """As much of a curses screen as riso htb draws on."""

    def __init__(self, high, wide, error):
        self.high, self.wide, self.error = high, wide, error
        self.erase()

    def erase(self):
        self.cells = [[" "] * self.wide for _ in range(self.high)]

    def getmaxyx(self):
        return self.high, self.wide

    def addstr(self, y, x, text, _ink=0):
        for i, c in enumerate(text):
            if x + i >= self.wide:
                raise self.error()
            self.cells[y][x + i] = c

    def noutrefresh(self):
        pass

    def move(self, _y, _x):
        pass


def machine(n, name, system, level, upcoming=False, user=False, root=False):
    return dict(id=n, name=name, os=system, level=level, upcoming=upcoming, stars=None if upcoming else 4.6, points=40, free=True, user=user, root=root,
                release="2026-11-11T19:00:00.000Z", makers=["somebody"], user_owns=1234, root_owns=987, user_time="1H 2M", root_time="")


def screens(wide):
    """Every state of the screen at one width: what is out of its column."""
    sys.dont_write_bytecode = True
    loader = importlib.machinery.SourceFileLoader("riso_htb", REPO + "/bin/riso-htb")
    htb = importlib.util.module_from_spec(importlib.util.spec_from_loader("riso_htb", loader))
    loader.exec_module(htb)
    htb.curses.doupdate, htb.curses.curs_set = lambda: None, lambda _n: None
    wrong, count = [], 0
    # Before there is a list: no token yet, or the lists on their way.
    for high, api, busy in ((h, a, b) for h in (12, 20, 40) for a, b in ((None, {}), (types.SimpleNamespace(user=None), {"whoami": "signing in"}))):
        htb.vpn_up = lambda: True
        o, screen = htb.Ui.__new__(htb.Ui), Screen(high, wide, htb.curses.error)
        o.__dict__.update(scr=screen, c={}, flip=False, api=api, token="", tab=0, filter="", busy=busy, tick=0, modal=None, later=None, status=("", "info", 0), run=None, starting=None,
                          sel=dict(active=0), top=dict(active=0), lists=dict(active=None, retired=None, upcoming=None), profiles={}, want_profile=(None, 0), profile_wait={}, source="")
        if not api:
            o.boot()
        o.draw()
        rows, count = ["".join(r) for r in screen.cells], count + 1

        def no(what, y=4):
            wrong.append("riso htb, %dx%d, %s: %s\n      |%s" % (wide, high, "no token" if not api else "loading", what, rows[y]))
        if any("│" in r for r in rows):
            no("a line between two panes that are not there")
        for y in range(4, high - 2):
            text = rows[y].rstrip()
            if text and (text[0] != " " or text[1] == " " or len(text) > min(wide - 1, 73)):
                no("a sentence out of its column or too long", y)
        if not rows[4].strip():
            no("nothing on the first row")
        if not api and (not rows[high - 1].startswith(" App Token: ") or sum(r.count("App Tokens") for r in rows) != 1):
            no("the prompt, or where to make a token, is not said once", high - 1)
    asks = {"kind": "confirm", "prompt": "Start Misregister?", "lead": "The VPN looks down (no tun0/wg0).", "then": None}
    for vpn, high, tab, running, modal in ((v, h, t, r, m) for v in (True, False) for h in (12, 20, 40) for t in range(3) for r in (False, True) for m in (None, {"kind": "help"}, asks)):
        htb.vpn_up = lambda: vpn
        o, screen = htb.Ui.__new__(htb.Ui), Screen(high, wide, htb.curses.error)
        o.__dict__.update(scr=screen, c={}, flip=False, api=types.SimpleNamespace(user=dict(name="IFoundThatX", plan="vip")), sel=dict(active=0, retired=0, upcoming=0),
                          top=dict(active=0, retired=0, upcoming=0), tab=tab, filter="", busy={}, tick=0, modal=modal, status=("", "info", 0), profiles={}, starting=None,
                          want_profile=(None, 0), profile_wait={}, run=dict(id=2, name="Overprint", ip="10.129.7.7", expires=None, arena=False) if running else None,
                          lists=dict(active=[machine(1, "Misregister", "Linux", "insane", user=True), machine(2, "Overprint", "Windows", "medium", user=True, root=True), machine(3, "Ink", "Linux", "easy")],
                                     retired=[], upcoming=[machine(9, "Tomorrow", "Linux", "medium", upcoming=True)]))
        o.draw()
        rows, count = ["".join(r) for r in screen.cells], count + 1

        def no(what, y):
            wrong.append("riso htb, %dx%d, tab %d: %s\n      |%s" % (wide, high, tab + 1, what, rows[y]))
        if modal and modal["kind"] == "help":
            y = next(i for i, r in enumerate(rows) if " KEYS " in r)
            x, last = rows[y].index(" KEYS "), next(i for i, r in enumerate(rows) if "q  esc" in r)
            if rows[last].index("q  esc") != x + 1:
                no("the keys are not under their title", last)
            if any("…" in rows[i][x:x + min(wide - 2, 54) - 2] for i in range(y, last + 1)):
                no("a line of the sheet is cut", y)
            above, below = y - 1 - 3, high - 2 - (last + 2)
            if high >= 20 and above - below not in (0, 1):
                no("%d rows over the sheet of the keys and %d under it" % (above, below), y)
            for i in range(4, high - 3):
                beside = rows[i] if i < y or i > last else rows[i][:x - 2] + rows[i][x - 2 + min(wide - 2, 54):]
                if beside.strip():
                    no("something shows beside the keys", i)
            continue
        # The foot, one line or a reason and its question: a rule over it, and an empty row over that.
        foot = high - (2 if modal else 1)
        if rows[foot - 1] != "─" * wide or rows[foot - 2].strip():
            no("the foot has no rule over it, or no empty row over that", foot - 1)
        for y in range(foot, high):
            if rows[y][0] != " " or rows[y][1] == " ":
                no("a line of the foot does not begin in the second column", y)
        if modal and not (rows[foot].startswith(" ! The VPN") and rows[high - 1].rstrip().endswith("(y/n)")):
            no("the question or its reason is not there", foot)
        if not rows[0].startswith(" HACK THE BOX "):
            no("the header does not begin at the left", 0)
        if rows[0][wide - 1] != " " or ((running or not vpn) and rows[0][wide - 2] == " "):
            no("the header does not end a cell before the edge", 0)
        if rows[2][0] != " " or rows[2][1] == " ":
            no("the tabs do not begin in the second column", 2)
        split = rows[4].find("│")
        right = split - 1 if split >= 0 else wide
        for y in range(4, foot - 2):
            row = rows[y][:right].rstrip()
            if not row or "machines here" in row:
                continue
            if row[0] not in " ▌" or row[1] == " ":
                no("a name does not begin in the second column", y)
            if len(row) != right - 1:
                no("the list ends %d cells before its edge, not 1" % (right - len(row)), y)
    return wrong, count


def htb():
    with Pool(8) as pool:
        done = pool.map(screens, range(56, 200), chunksize=6)
    for wrong, _ in done:
        faults.extend(wrong)
    return "%d screens of riso htb" % sum(n for _, n in done)


# -------------------------------------------------------------------- tmux
def tmux():
    """The last line of a full pane, an empty one, the tabs. A tmux of its own
    is the terminal, so its whole screen can be read."""
    if not shutil.which("tmux"):
        return fail("tmux is not installed") or ""
    seen = 0
    with tempfile.TemporaryDirectory(prefix="riso-tmux.") as top:
        env = {"PATH": os.environ["PATH"], "HOME": top, "TMUX_TMPDIR": top, "TERM": "xterm-256color",
               "LANG": "C.UTF-8", "SHELL": "/bin/sh"}
        ours = REPO + "/config/tmux.conf"
        write(top + "/outer.conf", "set -g status off\nset -g default-size 80x24\n")
        write(top + "/pane", "#!/bin/sh\nseq 60\nprintf PROMPT\nexec sleep 60\n", 0o755)
        write(top + "/once.conf", "source-file %s\n" % ours)
        write(top + "/again.conf", "source-file %s\n" % ours * 3)
        write(top + "/own.conf", "set -g status 3\nset -g status-format[2] mine\nset -g status-left-length 5\nsource-file %s\n" % ours)

        def ask(server, *words):
            return subprocess.run(["tmux", "-L", server, *words], env=env, capture_output=True, text=True, timeout=10).stdout

        def foot(name, last, what):
            """Waits for the screen to be as it should, two seconds at most."""
            for _ in range(40):
                lines = ask(name + "-out", "capture-pane", "-p").split("\n")[:24]
                if len(lines) == 24 and lines[21] == "PROMPT" and not lines[22].strip() and re.match(last, lines[23]):
                    return 1
                time.sleep(0.05)
            fail("tmux, %s: its foot is not the prompt, an empty line and %s" % (name, what), "\n      |".join(lines[-4:]))
            return 0

        for name in ("once", "again", "own"):
            try:
                ask(name + "-out", "-f", top + "/outer.conf", "new-session", "-d",
                    "tmux -L %s -f %s/%s.conf new-session -s box %s/pane" % (name, top, name, top))
                seen += foot(name, r" box    1 \S+ ", "the tabs")
                client = ask(name, "list-clients", "-F", "#{client_name}").strip()
                ask(name, "display-message", "-c", client, "-d", "5000", "said")
                seen += foot(name, r"said( |$)", "the message")
            finally:
                ask(name, "kill-server")
                ask(name + "-out", "kill-server")
    return "the foot of tmux %d times" % seen


# ------------------------------------------------------------------ prompt and titles
# How wide foot draws a letter, in pixels, by its size in points.
CELLS = {8: 6, 9: 7, 10: 8, 11: 9, 12: 10, 13: 10, 14: 11, 16: 13, 20: 16, 24: 19, 32: 26}
# The lines and columns foot opens with, after 80 by 24 and before its window has a place.
OPENS = {8: (31, 111), 9: (28, 95), 10: (26, 83), 11: (23, 74), 12: (21, 66), 13: (19, 66), 14: (18, 60), 16: (16, 51), 20: (13, 41), 24: (11, 35), 32: (8, 25)}
NAMES = ("", "inkblot", "The-Longest-Box-Name-That-Fits32")
SCAN = ": nmap -p- --open -sS --min-rate 5000 -vvv -n -Pn 10.10.11.42 -oG allPorts, extractPorts allPorts, nmap -sCV -p22,80,445 -oN nmap/targeted 10.10.11.42 --script=vuln, and what else is typed on one line in a long scan"
DEEP = "loot/smb/Users/Administrator/AppData/Roaming/Microsoft/Windows/PowerShell/PSReadLine/and/then/some/more/folders/that/go/on/and/on/to/the/very/last/one/of/them/all"
SHELLS = [s for s in ("bash", "zsh") if shutil.which(s)]


def number(name, line):
    """The number a line of a file of ours has."""
    with open(os.path.join(REPO, name), encoding="utf-8") as f:
        found = re.search("^%s$" % line, f.read(), re.M)
    return found[1] if found else fail("%s: it has no line %s" % (name, line)) or "0"


@functools.lru_cache
def window():
    """The pixels a window has beside a terminal's text, and the gap between two."""
    frame, pad = int(number("templates/sway-theme.conf", r"default_border \S+ (\d+)")), int(number("templates/foot.ini", r"pad=(\d+)x\d+"))
    return 2 * (frame + pad), int(number("sway/base.conf", r"gaps inner (\d+)"))


def left(columns, lines, points):
    """The columns that count: a window wider than high is halved by the next one, which stands beside it. A line of JetBrains Mono
    is 2.2 letters high; frame, title bar and margins take 60 px of a window's height."""
    beside, gap = window()
    wide = columns * CELLS[points] + beside
    return columns if wide <= lines * CELLS[points] * 11 // 5 + 60 else ((wide - gap) // 2 - beside) // CELLS[points]


def environment(top, **more):
    return dict({"HOME": top + "/home", "PATH": "/usr/bin:/bin", "LANG": "C.UTF-8", "TERM": "xterm", "ZDOTDIR": top, "USER": "htb",
                 "XDG_STATE_HOME": top + "/state", "XDG_RUNTIME_DIR": top, "XDG_CONFIG_HOME": top + "/config"}, **more)


def fitted(box, way, own, status, columns, host=""):
    """What a prompt should be: the first of these that leaves four columns, or the last one."""
    stamp, name, rest = box and " %s  " % box, way.rpartition("/")[2] or way, (status and "✗%s " % status) + "$ "
    ways = [way + " ", *([] if own else [name + " "]), ""]
    for text in [stamp + w + rest for w in ways] + [w + rest for w in ways]:
        if len(host + text) + 4 <= columns:
            return host + text
    return host + rest


def typed(shell, top, size, keys, **more):
    """What a shell writes to a terminal of this size (lines, columns) for these keys."""
    ours, its = pty.openpty()
    fcntl.ioctl(ours, termios.TIOCSWINSZ, struct.pack("HHHH", *size, 0, 0))
    p = subprocess.Popen([shell, *(["--rcfile", top + "/rc"] if shell == "bash" else []), "-i"], env=environment(top, **more), stdin=its, stdout=its, stderr=its,
                         preexec_fn=lambda: (os.setsid(), fcntl.ioctl(0, termios.TIOCSCTTY, 0)))
    os.close(its)
    os.write(ours, keys.encode())
    out = b""
    while True:
        try:
            out += os.read(ours, 65536)
        except OSError:
            break
    os.close(ours)
    p.wait(timeout=20)
    return out.decode(errors="replace")


# A prompt that is asked for: the terminal, the box (its number and its name), the folder (from home, as the title shows it, as the prompt does,
# and whether it is the box's own), the status before it, the login over SSH, and what sway says of the window.
Ask = collections.namedtuple("Ask", "points columns lines box name where here way own status ssh desk")


def desks():
    """What sway says of a window with the focus, by where it stands; and whether it goes back to a smaller place from there."""
    ids = iter(range(1, 999))
    node = lambda kind, layout, inside=(), full=0, floating=(): {
        "id": next(ids), "type": kind, "layout": layout, "fullscreen_mode": full, "nodes": list(inside), "floating_nodes": list(floating),
        "focus": [n["id"] for n in (*inside, *floating)][::-1]}
    win, split = lambda full=0, kind="con": node(kind, "none", full=full), lambda *inside, **more: node("con", "splitv", inside, **more)
    tabs, stack = lambda *inside: node("con", "tabbed", inside), lambda *inside: node("con", "stacked", inside)
    # Before the workspace with the focus comes one with tabs and with a window that fills it, and in each workspace a group of tabs without the focus.
    def desk(*inside, layout="splith", floating=()):
        others = node("workspace", "tabbed", [tabs(win(), win()), win(full=1)], full=1)
        here = node("workspace", layout, [tabs(win(), win()), *inside], full=1, floating=floating)
        return node("root", "splith", [node("output", "output", [others]), node("output", "output", [others, here], full=1)])
    return {"tile": (desk(win(), split(win(), win())), False), "float": (desk(win(), floating=[win(kind="floating_con")]), False),
            "full": (desk(win(), split(win(), win(full=1))), True), "global": (desk(win(), win(full=2)), True), "group": (desk(win(), split(win(), win(), full=1)), True),
            "tabs": (desk(tabs(win(), win())), True), "stack": (desk(win(), stack(win(), win())), True), "deep": (desk(tabs(win(), split(win(), win()))), True),
            "desk": (desk(win(), layout="tabbed"), True), "over": (desk(win(), floating=[win(kind="floating_con", full=1)]), True)}


def prompts(shell, top, asked, **more):
    """What the shell prints for them, one after the other: the title, the columns that count and the prompt."""
    write(top + "/config/foot/foot.ini", "[main]\nfont=JetBrains Mono:size=%d\npad=16x12\n" % asked[0].points)
    write(top + "/table", "".join("%d|%d|%d|%s|%s|%s|%s\n" % (a.columns, a.lines, a.box, a.where, a.status or 0, a.ssh and "/dev/pts/9", a.desk) for a in asked))
    hook = '_riso_st=$st; _riso_prompt; echo "$_riso_w ${PS1@P}"' if shell == "bash" else '(exit $st); _riso_precmd; print -r -- "$_riso_w ${(%%)PROMPT}"'
    write(top + "/all", """alias jq='jq -C' swaymsg='swaymsg -r'
. '%s/prompt/prompt.sh'
all() {
    while IFS='|' read -r c l n where st SSH_TTY DESK; do
        COLUMNS=$c LINES=$l _riso_target='%s'/state$n/risograph/target; cd '%s/home/'$where; export DESK; %s
    done < '%s/table'
}
_riso_was=; echo BEGIN; all; echo END
exit
""" % (REPO, top, top, hook, top))
    with open(top + "/all") as asks:
        p = subprocess.run([shell, "--norc" if shell == "bash" else "-f", "-i"], stdin=asks, env=environment(top, **more), stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=120)
    return re.findall("\033\\]2;(.*?)\007(.*)\n", p.stdout.decode().partition("BEGIN\n")[2].partition("END\n")[0])


def prompt():
    count, plain = 0, lambda text: re.sub("\033\\[[0-9;]*m|[\1\2]", "", text)
    (before, letter, most), rng = bar(), random.Random(7)
    room = lambda columns, points: min(most, max(4, int(columns * CELLS[points] / letter + 0.001) - before))
    with tempfile.TemporaryDirectory(prefix="riso-prompt.") as top:
        places, host = [], "%s@%s " % (pwd.getpwuid(os.getuid()).pw_name, socket.gethostname().partition(".")[0])
        for n, name in enumerate(("", "lame", "editorial", NAMES[2])):
            case = "ctf/" + (name or "none")
            write(top + "/state%d/risograph/target" % n, name and "IP=10.10.11.42\nNAME=%s\nCASE=%s/home/%s\nLEVEL=medium\n" % (name, top, case))
            # bash's \w keeps three folders.
            places += [(n, name, where, here, way or here, where == case and bool(name)) for where, here, way in (
                ("", "~", ""), (case, "~/" + case, ""), (case + "/www", "~/%s/www" % case, ""), ("ctf", "~/ctf", ""), ("/../.." * 9, "/", ""),
                (case + "/www/static/css", "~/%s/www/static/css" % case, "~/.../www/static/css"))]
            os.makedirs(top + "/home/" + case + "/www/static/css")
        found = desks()
        for desk, (tree, _) in found.items():
            write(top + "/desk-" + desk, json.dumps(tree))
        write(top + "/bin/swaymsg", "#!/bin/sh\n[ \"$*\" = '-t get_tree' ] || exit 1\necho >> '%s/asks'\ncat '%s'/desk-$DESK\n" % (top, top), 0o755)
        everywhere = [Ask(12, columns, lines, *place, status, ssh, "") for columns in (*range(4, 72, 3), 75, 90, 105, 121, 150, 185, 249) for lines in (1, 5, 13, 30, 59)
                      for place in places for status, ssh in (("", ""), ("127", ""), ("", host))]
        walk = [Ask(12, *rng.choice(((10, 1), (10, 5), (18, 8), (26, 5), (26, 13), (42, 19), (58, 13), (58, 30), (121, 30), (124, 35))), *rng.choice(places), "", "", rng.choice(list(found)))
                for _ in range(500)]
        for shell in SHELLS:
            for asked, more in ((everywhere, {}), ([a._replace(points=20) for a in everywhere], {}), (walk, {"SWAYSOCK": "none"})):
                write(top + "/asks", "")
                got, was, asks = prompts(shell, top, asked, PATH=top + "/bin:/usr/bin:/bin", **more), 999, 0
                count += len(got)
                if len(got) != len(asked):
                    fail("%s: %d prompts, not %d" % (shell, len(got), len(asked)))
                for a, (title, text) in zip(asked, got):
                    counts = left(a.columns, a.lines, a.points)
                    larger = counts > was
                    asks += larger and bool(more)
                    was = counts = was if larger and more and found[a.desk][1] else counts
                    want = "%d %s" % (counts, fitted(a.name, a.way, a.own, a.status, counts, a.ssh))
                    called = shortened(a.name, a.here, room(a.columns, a.points), "own" if a.own else "folder", room(counts, a.points))
                    what = "%s at %d points, %d by %d, %s in %s%s" % (shell, a.points, a.columns, a.lines, a.name or "no box", a.here, a.desk and ", " + a.desk)
                    if plain(text) != want:
                        fail("%s: a prompt is not |%s" % (what, want), plain(text))
                    if title != called:
                        fail("%s: its title is not |%s" % (what, called), title)
                with open(top + "/asks") as f:
                    said = len(f.read())
                if said != asks:
                    fail("%s asks sway %d times in %d prompts, not the %d times its terminal has grown in sway" % (shell, said, len(asked), asks))
        write(top + "/config/foot/foot.ini", "[main]\nfont=JetBrains Mono:size=12\npad=16x12\n")
        # foot gives its terminal two sizes of its own before the desktop's. The first prompt is for the desktop's, however often the shell has
        # to ask for it, up to 16 times; in a terminal of any other size, as 66 columns of a 1440 screen, it asks once and waits for nothing.
        write(top + "/rc", ". '%s/prompt/prompt.sh'\ncd ~/ctf/editorial\n" % REPO)
        shutil.copy(top + "/rc", top + "/.zshrc")
        write(top + "/bin/stty", """#!/bin/sh
cd '%s'; echo >> asks; read -r rows columns < sizes; [ $(wc -l < sizes) = 1 ] || sed -i 1d sizes
%s rows $rows cols $columns; exec %s size
""" % (top, shutil.which("stty"), shutil.which("stty")), 0o755)
        first, asked = (24, 80), [(points, sizes) for points, opens in OPENS.items() for sizes in ([(24, 80), opens, (13, 26)], [opens] * 9 + [(31, 121)], [opens])]
        asked += [(12, sizes) for sizes in ([first] * 15 + [(13, 26)], [first] * 16 + [(13, 26)], [first, (31, 121)], [first], [(30, 58)], [(35, 66)], [(16, 66)], [(24, 81)], [(25, 80)], [(0, 0)])]
        for shell in SHELLS:
            for points, sizes in asked:
                write(top + "/config/foot/foot.ini", "[main]\nfont=JetBrains Mono:size=%d\npad=16x12\n" % points)
                write(top + "/sizes", "".join("%d %d\n" % size for size in sizes))
                write(top + "/asks", "")
                out, count = typed(shell, top, first if sizes[0][0] else sizes[0], "exit\n", SWAYSOCK="none", XDG_STATE_HOME=top + "/state2", PATH=top + "/bin:/usr/bin:/bin"), count + 1
                needed = min(15, next((n for n, size in enumerate(sizes) if size not in (first, OPENS[points])), 15))
                lines, columns = sizes[min(needed, len(sizes) - 1)]
                want = fitted("editorial", "~/ctf/editorial", True, "", left(columns or 80, lines or 24, points))
                got = plain(re.sub("\033(\\][^\7]*\7|\\[[?0-9;]*[A-Zhl]|=|>)", "", out)).replace("\r", "\n")
                what = "%s at %d points, sizes %s" % (shell, points, " ".join("%dx%d" % size[::-1] for size in sizes))
                if not re.search("^" + re.escape(want), got, re.M):
                    fail("%s: the first prompt is not |%s" % (what, want), got[-160:])
                with open(top + "/asks") as f:
                    asks = len(f.read())
                if asks != needed + 1:
                    fail("%s: the shell asks for its size %d times, not %d" % (what, asks, needed + 1))
    return "%d prompts" % count


def bar():
    """The letters sway's title bar has before a title, and the pixels each takes. Its first dot stands over the text."""
    frame, inset = int(number("sway/base.conf", r"titlebar_border_thickness (\d+)")), int(number("sway/base.conf", r"titlebar_padding (\d+) \d+"))
    pad, _ = number("templates/foot.ini", r"pad=(\d+)x\d+"), number("sway/base.conf", r"title_align (left)")
    if inset != frame + int(pad):
        fail("a title bar begins %d px in, and the terminal's text %d" % (inset, frame + int(pad)))
    before = re.sub("<[^>]*>", "", number("sway/base.conf", r'for_window \[all\] title_format "(.*)%title"'))
    letter, gap = int(number("templates/sway-theme.conf", r"font pango:JetBrains Mono Bold (\d+)")) * 4 / 3 * 0.6, int(number("sway/base.conf", r"gaps inner (\d+)"))
    return len(before), letter, int(((1280 - 3 * gap) / 2 - 2 * inset) / letter) - len(before)


def shortened(name, text, room, folder="", half=0):
    """What a title should be: all of it, or as much as there is room for; a folder's as much as half of its window has room for, too."""
    front = name and name + " · "
    if folder:
        ends = [text] + ["…" + text[n:] for n in range(1, len(text)) if text[n] == "/"]
        for space in (half, room):
            found = [front + end for end in ends if len(front + end) <= space and (end == text or space - len(front) > 8)]
            # Where the last folder's own name has no room, its end is shown.
            found += ["%s…%s" % (front, text[len(front) + 1 - space:])] if not found and space - len(front) > 8 else []
            found += [name] if name and len(name) <= space and folder == "own" and space == half else []
            if found:
                return found[0]
        front, text = "", name or text
    return front + text if len(front + text) <= room else (front + text)[:room - 1] + "…"


def titles():
    before, letter, half = bar()
    room = lambda columns, points: min(half, max(4, int(columns * CELLS[points] / letter + 0.001) - before))
    rooms = lambda columns, lines, points: (room(columns, points), room(left(columns, lines, points), points))
    count = 0
    with tempfile.TemporaryDirectory(prefix="riso-titles.") as top:
        deep = os.path.join(top, "home", DEEP)
        asked = [(c, h, n, *t) for c in (*range(4, 200, 3), 58, 124) for h in (5, 13, 31, 60) for n in NAMES for t in (
            (SCAN, ""), ("id", ""), ("~/" + DEEP, "folder"), ("~/ctf/inkblot/www", "folder"), ("~", "folder"), ("~/ctf/inkblot", "own"), ("~/" + DEEP, "own"))]
        os.makedirs(deep)
        write(top + "/state/risograph/target", "IP=10.10.11.42\nNAME=inkblot\n")
        write(top + "/rc", ". '%s/prompt/prompt.sh'\ncd '%s'\n" % (REPO, deep))
        shutil.copy(top + "/rc", top + "/.zshrc")
        write(top + "/table", "".join("%d|%d|%s|%s|%s\n" % ask for ask in asked))
        write(top + "/all", """. '%s/prompt/prompt.sh'
all() {
    while IFS='|' read -r c l name text folder; do
        COLUMNS=$c LINES=$l _riso_name=$name CASE=; [ "$folder" != own ] || CASE=$PWD
        _riso_room; _riso_title "$text" $folder
    done < '%s/table'
}
printf BEGIN; all; printf END
exit
""" % (REPO, top))
        for shell in SHELLS:
            for points in CELLS:
                write(top + "/config/foot/foot.ini", "[main]\nterm=x\nfont=JetBrains Mono:size=%d\npad=16x12\n" % points)
                with open(top + "/all") as asks:
                    p = subprocess.run([shell, "--norc" if shell == "bash" else "-f", "-i"], stdin=asks, env=environment(top), stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=60)
                got = re.findall("\033]2;(.*?)\007", p.stdout.decode().partition("BEGIN")[2].partition("END")[0])
                count += len(got)
                if len(got) != len(asked):
                    fail("%s at %d points: %d titles, not %d" % (shell, points, len(got), len(asked)))
                for (columns, lines, name, text, folder), title in zip(asked, got):
                    both = rooms(columns, lines, points)
                    want = shortened(name, text, both[0], folder, both[1])
                    if title != want:
                        fail("%s at %d points, %d by %d: a title is not %s" % (shell, points, columns, lines, want), title)
            # A font line of someone's own: the first size in it counts, or a letter is taken for 10 px. Nothing is said of it.
            for font, wide in (("JetBrains Mono:size=16:weight=bold,Noto Color Emoji:size=9", 13), ("A:size=,B:size=9", 10), ("A:pixelsize=22", 10)):
                write(top + "/config/foot/foot.ini", "font=%s\n" % font)
                p = subprocess.run([shell, "--norc" if shell == "bash" else "-f", "-i"], input=(". '%s/prompt/prompt.sh'; echo \"cell=$_riso_cell\"\nexit\n" % REPO).encode(),
                                   env=environment(top), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
                out, count = p.stdout.decode(errors="replace"), count + 1
                if "cell=%d\n" % wide not in out or re.search("error|bad math|expected", out):
                    fail("%s: font=%s is not read as letters of %d px" % (shell, font, wide), out)
            write(top + "/config/foot/foot.ini", "font=JetBrains Mono:size=32\n")
            # The size is 32 now: a command that is typed, and the folder it is typed in, in a high window and in a wide one.
            for lines, columns in ((40, 24), (40, 47), (40, 90), (9, 90)):
                got = re.findall("\033]2;(.*?)\007", typed(shell, top, (lines, columns), SCAN + "\nexit\n"))
                for text, folder in ((SCAN, ""), ("~/" + DEEP, "folder")):
                    count += 1
                    both = rooms(columns, lines, 32)
                    want = shortened("inkblot", text, both[0], folder, both[1])
                    if want not in got:
                        fail("%s, %d by %d, typed: no title is %s" % (shell, columns, lines, want), " | ".join(got))
        # The windows riso opens itself, for a command of the launcher's: no longer either.
        _, box = home(top + "/own")
        write(top + "/own/bin/foot", "#!/bin/sh\ncase $1 in --title=*) echo \"${1#--title=}\" > ~/its; mv ~/its ~/title ;; *) echo 'foot version: 1.21.0' ;; esac\n", 0o755)
        run(top + "/own", box, "riso term " + SCAN, 0)
        for _ in range(60):
            if os.path.exists(top + "/own/title"):
                break
            time.sleep(0.05)
        else:
            fail("riso term opened no window with a title")
            return "%d titles" % count
        with open(top + "/own/title", encoding="utf-8") as f:
            title, count = f.read().rstrip("\n"), count + 1
        if len(title) > half or not title.endswith("…") or not (NAMES[2] + " · " + SCAN).startswith(title[:-1]):
            fail("riso term: a title of %d letters" % len(title), title)
    return "%d titles in %s" % (count, " and ".join(SHELLS))


def main():
    parts = {"sheets": sheets, "readme": readme, "htb": htb, "tmux": tmux, "prompt": prompt, "titles": titles}
    wanted = sys.argv[1:] or list(parts)
    if any(w not in parts for w in wanted):
        sys.exit(__doc__)
    said = [parts[w]() for w in wanted]
    for line in faults[:30]:
        print("FAIL  " + line)
    if len(faults) > 30:
        print("      and %d more" % (len(faults) - 30))
    print("%s  %s" % ("FAIL" if faults else "ok  ", ", ".join(said)))
    return 1 if faults else 0


if __name__ == "__main__":
    sys.exit(main())
