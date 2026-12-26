#!/usr/bin/env python3
"""What `riso target` promises, tried in a temporary home.

    python3 verify/target.py words   only an address with its words changes the
                                     box; a mistyped word changes nothing
    python3 verify/target.py state   every state its commands can reach: each key
                                     is there once, a flag is never older than the
                                     clock's start, and each command does its part
                                     and no more
    python3 verify/target.py back    a box that is left, by a slip too, comes back
                                     with its clock and the times of its flags
    python3 verify/target.py hosts   the lines of /etc/hosts outside riso's block
                                     stay, with a mark missing too
    python3 verify/target.py         all four

RISO_SH names the shell that runs riso (dash on Debian and Parrot); sh is the
default. /etc/hosts itself is never touched: a copy of riso works on a file in
the temporary home. Standard library only."""
import ipaddress, itertools, os, random, re, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

RISO = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "bin", "riso")
SH = os.environ.get("RISO_SH", "sh")
KEYS = "IP NAME PLATFORM LEVEL STARTED OWN_USER OWN_ROOT CASE".split()
BEGIN, END = "# >>> risograph target >>>", "# <<< risograph target <<<"
faults = []


def check(ok, what, got=""):
    if not ok:
        faults.append(what)
        print("FAIL  %s%s" % (what, "\n      got: %r" % (got,) if got != "" else ""))
    return ok


class Home:
    """A home of its own. `date +%s` says what `now` says, sudo does what it is
    told and notes it, and no desktop hears of any of it."""

    def __init__(self):
        self.dir = tempfile.mkdtemp(prefix="riso-target.")
        self.target = self.dir + "/state/risograph/target"
        self.boxes = self.dir + "/state/risograph/boxes"
        self.hosts = self.dir + "/hosts"
        self.sudo = self.dir + "/sudo.log"
        os.makedirs(self.dir + "/bin")
        self.tool("date", 'case "$*" in +%%s) cat %s/now ;; *) exec %s "$@" ;; esac' % (self.dir, shutil.which("date")))
        self.tool("sudo", 'echo "$*" >> %s; [ ! -e %s/refuse ] || exit 1\nwhile [ "$1" = -p ]; do shift 2; done; exec "$@"' % (self.sudo, self.dir))
        for name in ("qs", "notify-send"):
            self.tool(name, "exit 1")
        self.now(1000000)

    def __enter__(self):
        return self

    def __exit__(self, *_):
        shutil.rmtree(self.dir)

    def tool(self, name, script):
        with open(self.dir + "/bin/" + name, "w") as f:
            f.write("#!/bin/sh\n" + script + "\n")
        os.chmod(self.dir + "/bin/" + name, 0o755)

    def now(self, t):
        with open(self.dir + "/now", "w") as f:
            f.write("%d\n" % t)

    def riso(self, *args, program=RISO):
        """Exit status, stdout and stderr."""
        env = {"HOME": self.dir, "PATH": self.dir + "/bin:" + os.environ["PATH"], "LANG": "C.UTF-8", "TERM": "xterm",
               "XDG_CONFIG_HOME": self.dir + "/config", "XDG_DATA_HOME": self.dir + "/data",
               "XDG_STATE_HOME": self.dir + "/state", "XDG_RUNTIME_DIR": self.dir + "/run", "TMPDIR": self.dir}
        p = subprocess.run([SH, program, *args], cwd=self.dir, env=env, stdin=subprocess.DEVNULL,
                           capture_output=True, text=True, errors="replace", timeout=20)
        return p.returncode, p.stdout, p.stderr

    def read(self, path=None):
        """The target file, or another: its text, or None when there is none."""
        try:
            with open(path or self.target) as f:
                return f.read()
        except FileNotFoundError:
            return None

    def write(self, text):
        os.makedirs(os.path.dirname(self.target), exist_ok=True)
        if text is None:
            if os.path.exists(self.target):
                os.remove(self.target)
        else:
            with open(self.target, "w") as f:
                f.write(text)

    def stamp(self):
        """The file as it is on disk: rewritten, even with the same text, is changed."""
        if not os.path.exists(self.target):
            return None
        st = os.stat(self.target)
        return st.st_ino, st.st_mtime_ns, self.read()


def slug(name):
    return re.sub("-+", "-", re.sub("[^a-z0-9]", "-", name.lower())).strip("-")


def text_of(state, home):
    """The file for a state, as riso writes it."""
    if state is None:
        return None
    case = home.dir + "/ctf/" + slug(state["NAME"]) if state["NAME"] else ""
    return "".join("%s=%s\n" % (k, case if k == "CASE" else state[k]) for k in KEYS)


# ------------------------------------------------------------------- words
BOX = {"IP": "10.10.11.42", "NAME": "inkblot", "PLATFORM": "htb", "LEVEL": "hard",
       "STARTED": "1000", "OWN_USER": "2200", "OWN_ROOT": "4000"}
# what a hand types when it means something else
SLIPS = """timr
tiemr reset
timer rest
timer 10
owned
own usr
owm user
own
host
clera
rest
inkblot
inkblot 10.10.11.42
htb
10.10.11
10.10.11.
10.10.11.999
10.10.11.4z
1.2.3.4.5
10..1.1
010.10.11.42
10.10.11.42/24
10.10.11.42:80
http://10.10.11.42
:::::
fe80:::1
dead::beef::1
1:2:3:4:5:6:7
-
--help-me
10.10.11.42 in/kblot
10.10.11.42 _
10.10.11.42 ..
10.10.11.42 inkblot htb impossible!
10.10.11.42 inkblot medum
10.10.11.42 inkblot hbt hard
10.10.11.42 esay inkblot
back inkblot
back
back 10.10.11.42
back ..
back a b
10.10.11.42 $(id)
10.10.11.42 ink*""".split("\n")


# A level or platform typed wrong, one slip away. On a box that has a name it
# is refused; on a new box it is a name like any other.
NEAR = "medum meduim mediumm nedium hrad harrd hadr esay eazy esy insnae insan htbb hbt tmh thn".split()


def is_host(word):
    """An address or a name with a dot, by Python's own reading of an address."""
    if "%" in word:
        return False
    try:
        ipaddress.ip_address(word)
        return True
    except ValueError:
        pass
    labels = word.split(".")
    return word == "localhost" or (
        len(word) <= 253 and len(labels) > 1 and labels[-1][:1].isalpha() and
        all(re.fullmatch("[A-Za-z0-9_]([A-Za-z0-9_-]*[A-Za-z0-9_])?", part) for part in labels))


def words():
    with Home() as home:
        for before in (None, BOX):
            home.write(text_of(before, home))
            for slip in SLIPS:
                was = home.stamp()
                rc, out, err = home.riso("target", *slip.split())
                check(rc == 1 and not out and err.startswith("riso: ") and err.count("\n") == 1,
                      "a slip is refused in one line: " + slip, (rc, out, err))
                check(home.stamp() == was, "a slip changes nothing: " + slip, home.read())
                home.write(text_of(before, home))
        for word in NEAR:
            home.write(text_of(BOX, home))
            was = home.stamp()
            rc, out, err = home.riso("target", "10.10.11.42", word)
            check(rc == 1 and not out and home.stamp() == was and "clear first" in err, "a level typed wrong is no other box: " + word, (rc, out, err))
            home.write(None)
            rc, out, err = home.riso("target", "10.10.11.42", word)
            check(rc == 0 and "NAME=%s\n" % word in (home.read() or ""), "on a new box it is a name: " + word, (rc, out, err))
        for word in ("Hare", "hard-times", "cat", "overprint", "Heal"):       # its own name, and names not near
            box = dict(BOX, NAME=word)
            home.write(text_of(box, home))
            rc, out, err = home.riso("target", "10.10.11.42", word)
            check(rc == 0 and home.read() == text_of(box, home), "a box keeps a name near a level: " + word, (rc, out, err))
        # The words after the address, in any order and in any capitals.
        for order in itertools.permutations(("Inkblot", "HTB", "Hard")):
            home.write(None)
            rc, out, err = home.riso("target", "10.10.11.42", *order)
            want = dict(BOX, NAME="Inkblot", STARTED="1000000", OWN_USER="", OWN_ROOT="")
            check(rc == 0 and home.read() == text_of(want, home), "any order: " + " ".join(order), (rc, err, home.read()))

    # Addresses with one letter wrong, against Python's own reading of them.
    r = random.Random(5)
    seeds = ["10.10.11.42", "1.2.3.4", "255.255.255.255", "192.168.100.200", "dead:beef::1", "::1", "::",
             "fe80:0:0:0:1:2:3:4", "::ffff:10.0.0.1", "inkblot.htb", "a-b.c_d.vl", "localhost"]
    tried = set(seeds)
    while len(tried) < int(os.environ.get("WORDS", "500")):
        w = r.choice(seeds)
        for _ in range(r.randint(1, 2)):
            i = r.randrange(len(w) + 1)
            w = r.choice((w[:i] + r.choice("0123456789abfgz.:-_") + w[i:], w[:i] + w[i + 1:], w[:i] + r.choice("0259.:ag-") + w[i + 1:]))
        if w and w not in ("t", "g") and not w.startswith("-"):
            tried.add(w)

    def one(part):
        with Home() as home:
            for w in part:
                home.write(text_of(BOX, home))
                was = home.stamp()
                rc, out, err = home.riso("target", w)
                if is_host(w):
                    new = dict(BOX, IP=w) if w == BOX["IP"] else dict.fromkeys(KEYS, "", ) | {"IP": w, "STARTED": "1000000"}
                    check(rc == 0 and home.read() == text_of(new, home), "an address is taken: " + w, (rc, err, home.read()))
                else:
                    check(rc == 1 and home.stamp() == was, "not an address, nothing changes: " + w, (rc, home.read()))
    share = sorted(tried)
    with ThreadPoolExecutor(8) as pool:
        list(pool.map(one, [share[i::8] for i in range(8)]))
    print("      %d slips on 2 boxes, %d words against Python's own reading" % (len(SLIPS), len(tried)))


# ------------------------------------------------------------------- state
# Each command, tried in every state. Between two of them a minute passes, or
# the machine's clock is set back two hours.
COMMANDS = ["10.10.11.42", "10.10.11.42 inkblot htb hard", "10.10.11.42 Inkblot", "10.10.11.42 overprint thm",
            "10.10.11.7", "10.10.11.7 inkblot easy", "own user", "own root", "own undo", "timer reset", "clear"]
READS = ["", "timer", "env", "help"]


def after(state, command, now):
    """What the command makes of the state, and its exit status: the promise,
    written without looking at riso."""
    first, *rest = command.split()
    if first in ("own", "timer"):
        if state is None:
            return None, 1
        new = dict(state)
        if rest == ["undo"]:
            new.update(OWN_USER="", OWN_ROOT="")
        elif rest == ["reset"]:
            new.update(STARTED=str(now), OWN_USER="", OWN_ROOT="")
        else:
            fell = str(max(now, int(state["STARTED"])))
            for flag in ("OWN_USER",) if rest == ["user"] else ("OWN_USER", "OWN_ROOT"):
                if rest == ["root"] and state["OWN_ROOT"]:
                    break
                new[flag] = new[flag] or fell
        return new, 0
    if first == "clear":
        return None, 0
    said = {"NAME": "", "PLATFORM": "", "LEVEL": ""}
    for word in rest:
        said["PLATFORM" if word in ("htb", "thm") else "LEVEL" if word in ("easy", "hard") else "NAME"] = word
    if state is None:
        same = False
    elif said["NAME"] and state["NAME"]:
        same = slug(said["NAME"]) == slug(state["NAME"])
    else:                                   # named now, or not named again
        same = first == state["IP"]
    new = dict(state) if same else {"NAME": "", "PLATFORM": "", "LEVEL": "", "STARTED": str(now), "OWN_USER": "", "OWN_ROOT": ""}
    new["IP"] = first
    new.update({k: v for k, v in said.items() if v})
    return new, 0


def shape(state, now):
    """States that differ only in how long ago things were count as one: riso
    compares times, and copies them."""
    if state is None:
        return None
    start = int(state["STARTED"])
    return tuple(state[k] for k in ("IP", "NAME", "PLATFORM", "LEVEL")) + (now < start,) + tuple(
        "" if not state[k] else (int(state[k]) > start) for k in ("OWN_USER", "OWN_ROOT"))


def state():
    todo, seen, steps = [(None, 1000000)], {None}, 0

    def one(job):
        (old, now), command = job
        with Home() as home:
            home.write(text_of(old, home))
            home.now(now)
            was = home.stamp()
            rc, out, err = home.riso("target", *command.split())
            got, what = home.read(), "%r at %d, riso target %s" % (old, now, command)
            if command in READS:
                check(home.stamp() == was, "reading changes nothing: " + what, got)
                if command == "env" and old:
                    want = "export RHOST=%s\n" % old["IP"]
                    if old["NAME"]:
                        want += "export TARGET=%s\nexport CASE='%s'\n" % (old["NAME"], home.dir + "/ctf/" + slug(old["NAME"]))
                    check(out.startswith(want), "it reads back as saved: " + what, out)
                new = old
            else:
                new, status = after(old, command, now)
                check(rc == status and got == text_of(new, home), "does its part and no more: " + what, (rc, err, got))
                if new is None:
                    check(got is None, "no target, no file: " + what, got)
            if got:
                kept = [line.split("=", 1) for line in got.splitlines()]
                held = dict(kept)
                check([k for k, *_ in kept] == KEYS, "each key once: " + what, got)
                check(held["STARTED"].isdigit(), "the clock runs: " + what, got)
                for flag in ("OWN_USER", "OWN_ROOT"):
                    check(not held.get(flag) or int(held[flag]) >= int(held["STARTED"]), "no flag before the start: " + what, got)
                check(not held["OWN_ROOT"] or held["OWN_USER"], "root has user too: " + what, got)
            check(not re.search(r"-\d+(m|h)\b", out), "no time below zero is shown: " + what, out)
            return new, now

    with ThreadPoolExecutor(8) as pool:
        while todo:
            jobs = [(s, c) for s in todo for c in COMMANDS + READS]
            steps += len(jobs)
            found, todo = list(pool.map(one, jobs)), []
            for new, now in found:
                for then in (now + 60, now - 7200):
                    if shape(new, then) not in seen:
                        seen.add(shape(new, then))
                        todo.append((new, then))
            if len(faults) > 20:
                break
    print("      %d states, %d commands run in them%s" % (len(seen), steps, "" if not todo else ", stopped early"))


# -------------------------------------------------------------------- back
def known(state):
    return slug(state["NAME"]) or state["IP"]


def there(box, now):
    return not box["UNTIL"] or now < box["UNTIL"]


def same(old, new):
    """The box goes on: by its name, or named only now."""
    return known(old) == known(new) or (not old["NAME"] and old["IP"] == new["IP"])


def leave(boxes, old, new, now):
    """The boxes to go back to, once `new` takes the place of `old`, and
    whether the way back to it is told."""
    if old is None or (new and same(old, new) and all(old[k] in ("", new[k]) for k in ("STARTED", "OWN_USER", "OWN_ROOT"))):
        return boxes, False
    mine = dict(old, LEFT=now, UNTIL=0)
    if 0 <= now - int(old["STARTED"]) < 300 and not old["OWN_USER"] + old["OWN_ROOT"]:
        if new and same(old, new):
            return boxes, False                             # only its clock was reset, at once
        # A slip: for five minutes, and never in the place of a longer clock.
        mine = next((b for b in boxes if known(b) == known(old) and not b["UNTIL"]), dict(mine, UNTIL=now + 300))
    return ([b for b in boxes if known(b) != known(old) and there(b, now)] + [mine])[-9:], True


def listed(boxes):
    """The file of the boxes left: the panel and the launcher read it too."""
    return "".join("%d|%s|%s\n" % (b["LEFT"], "|".join(b[k] for k in KEYS if k != "CASE"), b["UNTIL"] or "") for b in boxes)


def back():
    """Random walks over a few boxes, with minutes, hours or a clock set back
    between two commands. The model knows what each `back` must return."""
    names = ["", "inkblot", "Inkblot", "overprint", "Hare", "mr-robot"]
    hosts = ["10.10.11.42", "10.10.11.7", "box.htb"]
    many = ["box%d" % i for i in range(13)]

    def one(seed):
        r = random.Random(seed)
        with Home() as home:
            old, boxes, now, log = None, [], 1000000, []
            # Every fifth walk goes through more boxes than are kept.
            plan = ["10.10.11.%d %s" % (i + 1, n) for i, n in enumerate(many)] + ["back " + n for n in many] if seed % 5 == 0 else []
            for step in range(len(plan) or 30):
                now += r.choice((4000,) if plan else (0, 0, 5, 5, 100, 299, 300, 4000, 90000, -7200))
                home.now(now)
                command = plan[step] if plan else r.choice((
                    "%s %s %s" % (r.choice(hosts), r.choice(names), r.choice(("", "htb", "hard"))), "own user", "own root", "own undo", "timer reset", "clear",
                    "back", "back", "back", "back " + r.choice(names[1:]), "back " + r.choice(hosts), "back nothere"))
                command = " ".join(command.split())
                log.append("%d: riso target %s" % (now, command))
                first, *rest = command.split()
                again = False
                if first == "back":
                    found = [b for b in boxes if (rest[0] == b["IP"] or slug(rest[0]) == slug(b["NAME"]) if rest else there(b, now))]
                    if not found:
                        new, status, kept = old, 1, False
                    else:
                        new, status = {k: found[-1][k] for k in KEYS if k != "CASE"}, 0
                        away = max(0, now - found[-1]["LEFT"]) if old is None or known(old) != known(new) else 0
                        for k in ("STARTED", "OWN_USER", "OWN_ROOT"):
                            new[k] = str(int(new[k]) + away) if new[k] else ""
                        boxes, kept = leave(boxes, old, new, now)
                        boxes = [b for b in boxes if b is not found[-1]]
                else:
                    new, status = after(old, command, now)
                    # Hare is one slip from hard: no other box at this address.
                    if old and old["NAME"] and slug(old["NAME"]) != "hare" and command.startswith(old["IP"] + " Hare"):
                        new, status = old, 1
                    before = []
                    if status == 0 and first not in ("own", "timer", "clear") and (old is None or not same(old, new)):
                        before = [b for b in boxes if known(b) == known(new) or (not new["NAME"] and b["IP"] == new["IP"])][-1:]
                    # It was on before: its long clock is offered, a slip's goes.
                    again = bool(before) and not before[0]["UNTIL"]
                    if status == 0:
                        boxes, kept = leave(boxes, old, new, now)
                    else:
                        kept = False
                    if before and not again and known(before[0]) == known(new):
                        boxes = [b for b in boxes if b is not before[0]]
                was = home.stamp()
                rc, out, err = home.riso("target", *command.split())
                if not check(rc == status and home.read() == text_of(new, home), "walk %d, step %d: %s" % (seed, step, command), (log[-6:], rc, err, home.read(), text_of(new, home))):
                    return
                check(rc == 0 or home.stamp() == was, "walk %d, step %d: nothing changes" % (seed, step), log[-6:])
                check(("riso target back" in out) == (kept or again), "walk %d, step %d: the way back is told" % (seed, step), (log[-6:], kept, again, out))
                if not check((home.read(home.boxes) or "") == listed(boxes), "walk %d, step %d: the boxes left" % (seed, step), (log[-6:], home.read(home.boxes), listed(boxes))):
                    return
                old = new
    n, start = int(os.environ.get("WALKS", "50")), int(os.environ.get("FROM", "0"))
    with ThreadPoolExecutor(8) as pool:
        list(pool.map(one, range(start, start + n)))
    print("      %d walks of 30 commands or so" % n)


# ------------------------------------------------------------------- hosts
def outside(lines):
    """The lines that are not riso's: all but its marks, and what stands
    between a first mark and the last mark after it."""
    keep, held, opened = [], [], False
    for line in lines:
        if line == BEGIN:
            keep, held, opened = keep + held, [], True
        elif line == END:
            held, opened = [], False
        elif opened:
            held.append(line)
        else:
            keep.append(line)
    return keep + held


def hosts():
    r = random.Random(9)
    theirs = ["127.0.0.1\tlocalhost", "::1 localhost ip6-localhost", "192.168.1.5\tnas", "192.168.1.5\tnas", "", "# a note", "  10.1.1.1  indented",
              "10.0.0.1 tab\tand space ", "10.0.0.2 ends-in-cr\r", "\\n \\t %s %d", "&", "# >>> risograph target", "#<<< risograph target <<<", "ñandú 10.0.0.3"]

    def one(seed):
        r = random.Random(seed)
        lines = [r.choice(theirs) for _ in range(r.randint(0, 9))]
        for _ in range(r.randint(0, 2)):                # whole blocks, and marks on their own
            i = r.randint(0, len(lines))
            lines[i:i] = r.choice(([BEGIN, "10.10.10.1\told.htb", END], [BEGIN, "10.10.10.1\told.htb"], ["10.10.10.1\told.htb", END], [END, BEGIN], [BEGIN, END]))
        body = "\n".join(lines) + r.choice(("\n", "\n", ""))
        with Home() as home:
            home.write(text_of(BOX, home))
            with open(RISO) as f:
                program = f.read().replace("/etc/hosts", home.hosts)
            with open(home.dir + "/riso", "w") as f:
                f.write(program)

            def put(text):
                with open(home.hosts, "w", newline="") as f:
                    f.write(text)

            def get():
                with open(home.hosts, newline="") as f:
                    return f.read()

            def run(*args):
                if os.path.exists(home.sudo):
                    os.remove(home.sudo)
                return home.riso("target", "hosts", *args, program=home.dir + "/riso") + (os.path.exists(home.sudo),)

            put(body)
            mine = outside(body.split("\n") if body else [])
            mine = mine[:-1] if mine and mine[-1] == "" and body.endswith("\n") else mine
            names = r.choice(((), ("inkblot.htb", "www.inkblot.htb")))
            block = [BEGIN, "10.10.11.42\t" + " ".join(names or ("inkblot.htb",)), END]
            rc, out, err, asked = run(*names)
            now = get().split("\n")[:-1]
            check(rc == 0 and outside(now) == mine, "add, %d: the other lines stay" % seed, (body, get(), err))
            check([now[i:i + 3] for i, line in enumerate(now) if line == BEGIN] == [block] and now.count(END) == 1, "add, %d: one block" % seed, (body, get()))
            if asked:
                with open(home.sudo) as f:
                    check(f.read().startswith("-p    sudo    password: "), "the prompt names nobody, %d" % seed)
            done = get()
            rc, out, err, asked = run(*names)
            check(rc == 0 and not asked and get() == done, "add twice, %d: nothing to do" % seed, (body, done, get(), asked))
            open(home.dir + "/refuse", "w").close()
            rc, out, err, asked = run("other.htb")
            check(rc == 1 and asked and get() == done, "no password, %d: the file is as it was" % seed, (rc, get()))
            os.remove(home.dir + "/refuse")
            rc, out, err, asked = run("remove")
            now = get().split("\n")[:-1]
            check(rc == 0 and now == mine, "remove, %d: only the block goes" % seed, (done, get(), err))
            left = [n for n in os.listdir(home.dir) if n.startswith("tmp.")]
            check(not left, "no file is left behind, %d" % seed, left)
    n = int(os.environ.get("FILES", "120"))
    with ThreadPoolExecutor(8) as pool:
        list(pool.map(one, range(n)))
    print("      %d made-up hosts files" % n)


if __name__ == "__main__":
    parts = {"words": words, "state": state, "back": back, "hosts": hosts}
    chosen = [a for a in sys.argv[1:] if a in parts] or list(parts)
    for part in chosen:
        before = len(faults)
        parts[part]()
        print("%s  %s" % ("ok  " if len(faults) == before else "FAIL", part))
    sys.exit(1 if faults else 0)
