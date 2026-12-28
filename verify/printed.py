#!/usr/bin/env python3
"""What riso, flags, extractPorts and the installer print: one left edge, one
column for the names and one for what they mean.

    python3 verify/printed.py sheets   the sheets, in terminals of every width
                                       from 48 to 200 columns and in a pipe
    python3 verify/printed.py readme   the README lists what riso help does
    python3 verify/printed.py htb      the screen of riso htb, at every size
    python3 verify/printed.py tmux     the foot of a full tmux
    python3 verify/printed.py titles   the window's title, in bash and in zsh
    python3 verify/printed.py          all five

A sheet opens and ends with one empty line. Its stamp's letters, the names, the
commands and the sentences begin in column 3; a value in column 11 and what a
command does in column 36 of the same line, or under it where the terminal has no
room for both.
No line is wider than the terminal, but for a value that must stay whole.

A window's title is no longer than sway's title bar has room for, in it and in
half of a 1280 screen, and no shorter than it must be: a command loses its end,
and a folder the first ones on its way, for a "…".
The terminal's text begins under the first dot of that bar.

It runs the commands in a home made for them, with stand-ins for the desktop's
programs. RISO_SH names the shell that runs them (dash on Debian and Parrot);
sh is the default. Standard library only."""
import fcntl, importlib.machinery, importlib.util, os, pty, re, shutil, struct, subprocess, sys, tempfile, termios, time, types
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


# ------------------------------------------------------------------ titles
# How wide foot draws a letter, in pixels, by its size in points.
CELLS = {8: 6, 9: 7, 10: 8, 11: 9, 12: 10, 13: 10, 14: 11, 16: 13, 20: 16, 24: 19, 32: 26}
NAMES = ("", "inkblot", "The-Longest-Box-Name-That-Fits32")
SCAN = ": nmap -p- --open -sS --min-rate 5000 -vvv -n -Pn 10.10.11.42 -oG allPorts, extractPorts allPorts, nmap -sCV -p22,80,445 -oN nmap/targeted 10.10.11.42 --script=vuln, and what else is typed on one line in a long scan"
DEEP = "loot/smb/Users/Administrator/AppData/Roaming/Microsoft/Windows/PowerShell/PSReadLine/and/then/some/more/folders/that/go/on/and/on/to/the/very/last/one/of/them/all"


def bar():
    """The letters sway's title bar has before a title, the pixels each takes, and how many more it has room for on half of a
    1280 screen. Its first dot stands over the text."""
    def number(name, line):
        with open(os.path.join(REPO, name), encoding="utf-8") as f:
            found = re.search("^%s$" % line, f.read(), re.M)
        return found[1] if found else fail("%s: it has no line %s" % (name, line)) or "0"
    frame, inset = int(number("sway/base.conf", r"titlebar_border_thickness (\d+)")), int(number("sway/base.conf", r"titlebar_padding (\d+) \d+"))
    pad, _ = number("templates/foot.ini", r"pad=(\d+)x\d+"), number("sway/base.conf", r"title_align (left)")
    if inset != frame + int(pad):
        fail("a title bar begins %d px in, and the terminal's text %d" % (inset, frame + int(pad)))
    before = re.sub("<[^>]*>", "", number("sway/base.conf", r'for_window \[all\] title_format "(.*)%title"'))
    letter, gap = int(number("templates/sway-theme.conf", r"font pango:JetBrains Mono Bold (\d+)")) * 4 / 3 * 0.6, int(number("sway/base.conf", r"gaps inner (\d+)"))
    return len(before), letter, int(((1280 - 3 * gap) / 2 - 2 * inset) / letter) - len(before)


def shortened(name, text, room, folder):
    """What a title should be: all of it, or as much as there is room for."""
    name = name and name + " · "
    if len(name + text) <= room:
        return name + text
    if folder and room - len(name) > 8:
        end = text[len(name) + 1 - room:]
        return name + "…" + end[max(0, end.find("/")):]
    return (name + text)[:room - 1] + "…"


def titles():
    before, letter, half = bar()
    # A window may be halved while its command runs.
    room = lambda columns, points: min(half, max(8, int(columns * CELLS[points] / letter + 0.001) - before))
    shells, count = [s for s in ("bash", "zsh") if shutil.which(s)], 0
    with tempfile.TemporaryDirectory(prefix="riso-titles.") as top:
        deep, asked = os.path.join(top, "home", DEEP), [(c, n, *t) for c in (*range(4, 200, 3), 58, 124) for n in NAMES for t in ((SCAN, ""), ("~/" + DEEP, "folder"), ("id", ""))]
        os.makedirs(deep)
        write(top + "/state/risograph/target", "IP=10.10.11.42\nNAME=inkblot\n")
        write(top + "/rc", ". '%s/prompt/prompt.sh'\ncd '%s'\n" % (REPO, deep))
        shutil.copy(top + "/rc", top + "/.zshrc")
        write(top + "/all", ". '%s/prompt/prompt.sh'\nall() {\n%s\n}\nprintf BEGIN; all; printf END\nexit\n" % (
            REPO, "\n".join("COLUMNS=%d _riso_name=%s; _riso_title '%s' %s" % ask for ask in asked)))
        env = {"HOME": top + "/home", "PATH": "/usr/bin:/bin", "LANG": "C.UTF-8", "TERM": "xterm", "ZDOTDIR": top,
               "XDG_STATE_HOME": top + "/state", "XDG_RUNTIME_DIR": top, "XDG_CONFIG_HOME": top + "/config"}
        for shell in shells:
            for points in CELLS:
                write(top + "/config/foot/foot.ini", "[main]\nterm=x\nfont=JetBrains Mono:size=%d\npad=16x12\n" % points)
                with open(top + "/all") as asks:
                    p = subprocess.run([shell, "--norc" if shell == "bash" else "-f", "-i"], stdin=asks, env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=60)
                got = re.findall("\033]2;(.*?)\007", p.stdout.decode().partition("BEGIN")[2].partition("END")[0])
                count += len(got)
                if len(got) != len(asked):
                    fail("%s at %d points: %d titles, not %d" % (shell, points, len(got), len(asked)))
                for (columns, name, text, folder), title in zip(asked, got):
                    want = shortened(name, text, room(columns, points), folder)
                    if title != want:
                        fail("%s at %d points, %d columns: a title is not %s" % (shell, points, columns, want), title)
            # A font line of someone's own: the first size in it counts, or a letter is taken for 10 px. Nothing is said of it.
            for font, wide in (("JetBrains Mono:size=16:weight=bold,Noto Color Emoji:size=9", 13), ("A:size=,B:size=9", 10), ("A:pixelsize=22", 10)):
                write(top + "/config/foot/foot.ini", "font=%s\n" % font)
                p = subprocess.run([shell, "--norc" if shell == "bash" else "-f", "-i"], input=(". '%s/prompt/prompt.sh'; echo \"cell=$_riso_cell\"\nexit\n" % REPO).encode(),
                                   env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
                out, count = p.stdout.decode(errors="replace"), count + 1
                if "cell=%d\n" % wide not in out or re.search("error|bad math|expected", out):
                    fail("%s: font=%s is not read as letters of %d px" % (shell, font, wide), out)
            write(top + "/config/foot/foot.ini", "font=JetBrains Mono:size=32\n")
            # The size is 32 now: a command that is typed, and the folder it is typed in.
            for columns in (24, 47, 90):
                ours, its = pty.openpty()
                fcntl.ioctl(its, termios.TIOCSWINSZ, struct.pack("HHHH", 40, columns, 0, 0))
                p = subprocess.Popen([shell, *(["--rcfile", top + "/rc"] if shell == "bash" else []), "-i"], env=env, stdin=its, stdout=its, stderr=its, start_new_session=True)
                os.close(its)
                os.write(ours, (SCAN + "\nexit\n").encode())
                out = b""
                while True:
                    try:
                        out += os.read(ours, 65536)
                    except OSError:
                        break
                os.close(ours)
                p.wait(timeout=20)
                got = re.findall("\033]2;(.*?)\007", out.decode(errors="replace"))
                for text, folder in ((SCAN, ""), ("~/" + DEEP, "folder")):
                    count += 1
                    want = shortened("inkblot", text, room(columns, 32), folder)
                    if want not in got:
                        fail("%s, %d columns, typed: no title is %s" % (shell, columns, want), " | ".join(got))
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
    return "%d titles in %s" % (count, " and ".join(shells))


def main():
    parts = {"sheets": sheets, "readme": readme, "htb": htb, "tmux": tmux, "titles": titles}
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
