#!/usr/bin/env python3
"""What `riso flags` promises, tried on boxes made for it in a temporary home.

    python3 verify/flags.py exact    the flag it prints is the one in the file
    python3 verify/flags.py clean    nothing a terminal would act on is printed,
                                     and nothing in the box changes
    python3 verify/flags.py ends     it ends within 5 seconds, whatever is there
    python3 verify/flags.py          all three

RISO_SH names the shell that runs riso (dash on Debian and Parrot); sh is the
default. Standard library only."""
import hashlib, os, random, re, shutil, subprocess, sys, tempfile, time

RISO = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "bin", "riso")
SH = os.environ.get("RISO_SH", "sh")
A = "0f3b1c9e5d7a4b2c8e6f0a1b2c3d4e5f"
B = "9a8b7c6d5e4f30211223344556677889"
faults = []


class Box:
    """A home of its own with a target, inkblot, and its folder."""

    def __enter__(self):
        self.home = tempfile.mkdtemp(prefix="riso-flags.")
        self.dir = os.path.join(self.home, "ctf", "inkblot")
        os.makedirs(self.dir)
        os.makedirs(os.path.join(self.home, "state", "risograph"))
        with open(os.path.join(self.home, "state", "risograph", "target"), "w") as f:
            f.write("IP=10.10.11.42\nNAME=inkblot\nPLATFORM=htb\nLEVEL=hard\nSTARTED=1000\n")
        return self

    def __exit__(self, *_):
        for top, dirs, _files in os.walk(self.home):
            for d in dirs:
                path = os.path.join(top, d)
                if not os.path.islink(path):
                    os.chmod(path, 0o700)
        shutil.rmtree(self.home)

    def put(self, path, data):
        path = os.path.join(os.fsencode(self.dir), os.fsencode(path))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(data if isinstance(data, bytes) else data.encode())

    def riso(self, *args, cwd=None, seconds=20):
        """Exit status, stdout and stderr."""
        home = self.home
        env = {"HOME": home, "PATH": os.environ["PATH"], "LANG": "C.UTF-8", "TERM": "xterm",
               "XDG_CONFIG_HOME": home + "/config", "XDG_DATA_HOME": home + "/data",
               "XDG_STATE_HOME": home + "/state", "XDG_RUNTIME_DIR": home + "/run"}
        cwd = cwd or self.dir
        env["PWD"] = os.fsdecode(cwd)
        p = subprocess.run([SH, RISO, *args], cwd=cwd, env=env, stdin=subprocess.DEVNULL,
                           capture_output=True, timeout=seconds)
        return p.returncode, p.stdout, p.stderr


def check(ok, what, got=""):
    if not ok:
        faults.append(what)
        print("FAIL  %s%s" % (what, "\n      got: %r" % (got,) if got != "" else ""))


def rows(out):
    """The table's rows by label: the text after it."""
    return dict(re.findall(r"^   (BOX|USER|ROOT|next) +(.*)$", out.decode("utf-8", "replace"), re.M))


# ------------------------------------------------------------------- exact
# name, files, the row of USER, the row of ROOT, exit status
PLANTED = [
    ("plain: the line and no note", {"user.txt": A + "\n", "content/root.txt": B + "\n"},
     A + "  user.txt", B + "  content/root.txt", 0),
    ("one of them", {"content/user.txt": A + "\n"}, A + "  content/user.txt", "not yet", 0),
    ("no newline, CRLF, byte order mark", {"user.txt": A, "root.txt": "\ufeff" + B + "\r\n"},
     A + "  user.txt", B + "  root.txt", 0),
    ("UTF-16 from PowerShell", {"user.txt": (A + "\r\n").encode("utf-16")}, A + "  user.txt", "not yet", 0),
    ("colours and a title", {"user.txt": "\033]0;x\a\033[31m" + A + "\033[0m\n"}, A + "  user.txt", "not yet", 0),
    ("a flag among other lines", {"user.txt": "well done\n\n" + A + "\nbye\n"},
     A + "  user.txt · line 3 of 4", "not yet", 0),
    ("a flag inside a line", {"user.txt": "flag: HTB{p4rt} !\n"}, "HTB{p4rt}  user.txt · part of its line", "not yet", 0),
    ("two flags in one file", {"root.txt": "HTB{one}\nHTB{two}\n"}, "not yet", "HTB{one}  root.txt · line 1 of 2", 0),
    ("a list of names", {"user.txt": "admin\nguest\n"},
     "admin  user.txt · line 1 of 2 · does not look like a flag", "not yet", 0),
    ("a list near, the flag deeper", {"user.txt": "admin\nguest\n", "loot/user.txt": A + "\n"},
     A + "  loot/user.txt", "not yet", 0),
    ("two that differ", {"user.txt": A, "loot/user.txt": B}, A + "  user.txt · another one in loot/user.txt", "not yet", 0),
    ("two that agree", {"user.txt": A, "loot/user.txt": A}, A + "  user.txt", "not yet", 0),
    ("capitals", {"Loot/USER.TXT": A, "Root.txt": B}, A + "  Loot/USER.TXT", B + "  Root.txt", 0),
    ("both in one deep folder", {"a/b/c/d/e/f/g/user.txt": A, "a/b/c/d/e/f/g/root.txt": B},
     A + "  a/b/c/d/e/f/g/user.txt", B + "  a/b/c/d/e/f/g/root.txt", 0),
    ("empty", {"user.txt": "", "root.txt": " \n\t\n"}, "empty  user.txt", "empty  root.txt", 1),
    ("a hidden folder is not looked in", {".git/user.txt": A, "root.txt": B}, "not yet", B + "  root.txt", 0),
]


def exact():
    for name, files, user, root, status in PLANTED:
        with Box() as box:
            for path, data in files.items():
                box.put(path, data)
            rc, out, err = box.riso("flags")
            got = rows(out)
            check((got.get("USER"), got.get("ROOT"), rc) == (user, root, status), "planted: " + name, (rc, out.decode(), err))
            check(b"FLAGS" in out and b"~/ctf/inkblot" in out, "the folder is named: " + name, out)

    with Box() as box:
        rc, out, err = box.riso("flags")
        check(rc == 1 and not out and err == b"riso: no user.txt or root.txt in ~/ctf/inkblot\n", "none: one line, status 1", (rc, out, err))
        # Whose flag: the box you stand in, before the target.
        box.put("user.txt", A)
        box.put("../other/content/user.txt", B)
        for where, args, flag in ((box.dir, (), A), (box.dir + "/../other/content", (), B), (box.home, (), A),
                                  (box.home, ("other",), B), (box.home, ("OTHER",), B),
                                  (box.home, (box.home + "/ctf/other",), B), (box.dir + "/../other", (".",), B)):
            where = os.path.normpath(where)
            rc, out, err = box.riso("flags", "user", *args, cwd=where)
            check((rc, out, err) == (0, flag.encode() + b"\n", b""), "whose flag, from %s with %s" % (where[len(box.home):] or "/", args), (rc, out, err))
        rc, out, err = box.riso("flags", "nothere")
        check(rc == 1 and not out and b"no box or folder nothere" in err, "an unknown box is an error", (rc, out, err))
        if os.getuid() != 0:
            os.chmod(os.path.join(box.dir, "user.txt"), 0)
            rc, out, err = box.riso("flags")
            check(rc == 1 and rows(out).get("USER") == "not readable  user.txt", "unreadable is not missing", (rc, out, err))
            box.put("loot/user.txt", B)
            os.chmod(os.path.join(box.dir, "loot"), 0)
            os.remove(os.path.join(box.dir, "user.txt"))
            rc, out, err = box.riso("flags")
            check(rc == 1 and b"loot cannot be opened" in err, "a closed folder is named", (rc, out, err))
        os.symlink(os.path.join(box.home, "ctf", "other", "content"), os.path.join(box.dir, "link"))
        rc, out, err = box.riso("flags", "user")
        check((rc, out) == (0, B.encode() + b"\n"), "a linked folder is looked in", (rc, out, err))

    # Flags of every kind, in files of every kind, anywhere in the box.
    r = random.Random(7)
    inner = "abcXYZ0189_-!?.,:;@#$%&*()[]<>/\\'\"|~^=+ `ñé€"
    names = ["content", "Loot", "my loot", "it's", "a;b", "$HOME", "*", "-n", "d\\n", "ñ"]
    for i in range(int(os.environ.get("BOXES", "60"))):
        flags, files = {}, {}
        for what in ("user", "root"):
            kind = r.randrange(5)
            if kind < 3:
                flag = "".join(r.choice("0123456789abcdef") for _ in range((32, 40, 64)[kind]))
                flag = flag.upper() if r.random() < .2 else flag
            else:
                body = "".join(r.choice(inner) for _ in range(r.randint(1, 60))).strip() or "x"
                flag = r.choice(("HTB", "THM", "flag", "picoCTF")) + "{" + body + "}"
            before = r.choice(("", "", "\n", "Congratulations!\n", "root@box:~# cat it\n\n", "\ufeff", "  \t"))
            after = r.choice(("", "\n", "\r\n", "\r\n\r\n", "\nthe end\n", " \t\n"))
            text = before + r.choice(("%s", "%s", "\033[1;32m%s\033[0m", "\u200b%s")) % flag + after
            data = text.encode(r.choice(("utf-8", "utf-8", "utf-8", "utf-16"))) if flag.isascii() else text.encode()
            path = "/".join([r.choice(names) for _ in range(r.randint(0, 6))] + [r.choice((what, what.upper(), what.title())) + r.choice((".txt", ".TXT"))])
            flags[what] = flag
            files[path] = data
        with Box() as box:
            for path, data in files.items():
                box.put(path, data)
            for what, flag in flags.items():
                rc, out, err = box.riso("flags", what)
                check((rc, out, err) == (0, flag.encode() + b"\n", b""), "box %d, %s flag" % (i, what), (flag, files, rc, out, err))


# ------------------------------------------------------------------- clean
UNSEEN = re.compile("[\x00-\x09\x0b-\x1f\x7f-\x9f\u200b-\u200f\u2028-\u202e\u2060-\u206f\ufeff\ufffd]")


def snapshot(top):
    seen = {}
    for folder, dirs, files in os.walk(os.fsencode(top)):
        for name in dirs + files:
            path = os.path.join(folder, name)
            st = os.lstat(path)
            body = b""
            if name in files:
                with open(path, "rb") as f:
                    body = f.read()
            seen[path] = (st.st_mode, st.st_size, st.st_mtime_ns, hashlib.sha256(body).hexdigest())
    return seen


def clean():
    r = random.Random(11)
    parts = [b"\033[31m", b"\033[2J", b"\033]0;title\007", b"\033]8;;http://x\033\\", b"\033[", b"\033", b"\302\233", b"\302\2332J", b"\r",
             b"\b", b"\007", b"\t", b"\0", b"\177", b"\342\200\256", b"\342\200\213", b"\342\201\246", b"\357\273\277", b"\377", b"\303",
             b"\n", b" ", b"a", b"HTB{", b"}", b"0f3b", "ñ€".encode(), b"\302\205", b"\x1b(0", b"\x1bP1$r", b"\x9b31m"]
    for i in range(int(os.environ.get("BOXES", "60"))):
        with Box() as box:
            for what in ("user", "root"):
                folder = b"".join(r.choice(parts) for _ in range(r.randint(0, 5))).replace(b"\0", b"").replace(b"/", b"").replace(b"\n", b"")
                folder = b"" if folder.startswith(b".") else folder
                data = b"".join(r.choice(parts) for _ in range(r.randint(0, 40)))
                box.put(os.path.join(folder, what.encode() + b".txt"), data)
            before = snapshot(box.home)
            for args in ((), ("user",), ("root",)):
                rc, out, err = box.riso("flags", *args)
                text = (out + err).decode("utf-8", "replace")
                bad = UNSEEN.findall(text)
                check(not bad, "box %d %s: control characters printed" % (i, args), (bad, text))
                check(rc in (0, 1), "box %d %s: exit status" % (i, args), rc)
            check(snapshot(box.home) == before, "box %d: something in the box changed" % i)


# -------------------------------------------------------------------- ends
def ends():
    big = 250000
    slow = {
        "one word of 3 MB": b"y" * 3000000, "a word and an open brace": b"y" * 200000 + b"{" + b"z" * 50000,
        "braces": b"{" * big, "HTB{ over and over": b"HTB{" * (big // 4), "closing braces": b"a}" * (big // 2),
        "spaces inside": b"a" + b" " * big + b"b", "escapes": b"\033" * big, "a sequence without end": b"\033[" + b"0" * big,
        "a title without end": b"\033]" + b"0" * big, "a long list": b"root\n" * 100000,
        "noise": random.Random(3).randbytes(3000000),
    }
    with Box() as box:
        def timed(name, status=None):
            t = time.monotonic()
            try:
                rc, out, err = box.riso("flags", seconds=5)
            except subprocess.TimeoutExpired:
                check(False, "did not end within 5 seconds: " + name)
                return
            took = time.monotonic() - t
            check(status is None or rc == status, "exit status with " + name, (rc, out, err))
            if "-v" in sys.argv:
                print("%6.2f s  %s" % (took, name))
        for name, data in slow.items():
            box.put("user.txt", data)
            timed(name)
        os.remove(os.path.join(box.dir, "user.txt"))
        os.mkfifo(os.path.join(box.dir, "user.txt"))
        box.put("root.txt", B)
        timed("a pipe called user.txt", 0)
        os.symlink(".", os.path.join(box.dir, "me"))
        os.symlink("..", os.path.join(box.dir, "up"))
        timed("folders linked in a ring", 0)
        for d in range(200):
            os.makedirs(os.path.join(box.dir, "repo", "d%d" % d))
            for f in range(100):
                open(os.path.join(box.dir, "repo", "d%d" % d, "f%d" % f), "w").close()
        timed("20000 files", 0)
        # find that never ends, as over a dead network mount
        bin_ = os.path.join(box.home, "bin")
        os.mkdir(bin_)
        with open(os.path.join(bin_, "find"), "w") as f:
            f.write('#!/bin/sh\ncase "$*" in *"-maxdepth 2 "*) exec %s "$@" ;; esac\nexec sleep 30\n' % shutil.which("find"))
        os.chmod(os.path.join(bin_, "find"), 0o755)
        path, os.environ["PATH"] = os.environ["PATH"], bin_ + ":" + os.environ["PATH"]
        timed("a folder that cannot be read to its end", 0)
        os.environ["PATH"] = path


if __name__ == "__main__":
    parts = {"exact": exact, "clean": clean, "ends": ends}
    chosen = [a for a in sys.argv[1:] if a in parts] or list(parts)
    for part in chosen:
        before = len(faults)
        parts[part]()
        print("%s  %s" % ("ok  " if len(faults) == before else "FAIL", part))
    sys.exit(1 if faults else 0)
