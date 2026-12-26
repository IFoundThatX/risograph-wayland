#!/usr/bin/env python3
"""What `flags` promises, tried on boxes made for it in a temporary home.

    python3 verify/flags.py exact    the flag it prints is the one in the file,
                                     and the file is the right one
    python3 verify/flags.py names    a file by name is read when it is called
                                     user.txt or root.txt, and no other word
    python3 verify/flags.py same     `riso flags` is the same command
    python3 verify/flags.py clean    nothing a terminal would act on is printed,
                                     and nothing in the box changes
    python3 verify/flags.py ends     it ends within 5 seconds, whatever is there
    python3 verify/flags.py          all five

RISO_SH names the shell that runs riso (dash on Debian and Parrot); sh is the
default. Standard library only."""
import fcntl, hashlib, os, pty, random, re, shutil, struct, subprocess, sys, tempfile, termios, textwrap, time
from concurrent.futures import ThreadPoolExecutor

RISO = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "bin", "riso")
SH = os.environ.get("RISO_SH", "sh")
A = "0f3b1c9e5d7a4b2c8e6f0a1b2c3d4e5f"
B = "9a8b7c6d5e4f30211223344556677889"
C = "HTB{4n0th3r_b0x}"
D = "5d41402abc4b2a76b9719d911017c592"
faults = []


class Box:
    """A home of its own with a target, inkblot, and its folder."""

    def __init__(self, owned=""):
        self.owned = owned

    def __enter__(self):
        self.home = tempfile.mkdtemp(prefix="riso-flags.")
        self.dir = os.path.join(self.home, "ctf", "inkblot")
        os.makedirs(self.dir)
        os.makedirs(os.path.join(self.home, "state", "risograph"))
        self.target("inkblot")
        # The command as the installer makes it: a link to riso.
        self.command = os.path.join(self.home, ".local", "bin", "flags")
        os.makedirs(os.path.dirname(self.command))
        os.symlink(RISO, self.command)
        return self

    def target(self, name):
        path = os.path.join(self.home, "state", "risograph", "target")
        if name is None:
            os.remove(path)
            return
        with open(path, "w") as f:
            f.write("IP=10.10.11.42\nNAME=%s\nPLATFORM=htb\nLEVEL=hard\nSTARTED=1000\n%s" % (name, self.owned))

    def __exit__(self, *_):
        for top, dirs, _files in os.walk(self.home):
            for d in dirs:
                path = os.path.join(top, d)
                if not os.path.islink(path):
                    os.chmod(path, 0o700)
        shutil.rmtree(self.home)

    def put(self, path, data):
        """A file, or (what is in it, how many seconds old it is): of files
        that hold different flags, the newest one counts."""
        data, old = data if isinstance(data, tuple) else (data, 0)
        path = os.path.join(os.fsencode(self.dir), os.fsencode(path))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(data if isinstance(data, bytes) else data.encode())
        os.utime(path, (1700000000 - old, 1700000000 - old))

    def env(self, cwd):
        home = self.home
        return {"HOME": home, "PATH": os.environ["PATH"], "LANG": "C.UTF-8", "TERM": "xterm",
                "XDG_CONFIG_HOME": home + "/config", "XDG_DATA_HOME": home + "/data",
                "XDG_STATE_HOME": home + "/state", "XDG_RUNTIME_DIR": home + "/run", "PWD": os.fsdecode(cwd)}

    def terminal(self, columns, *args, cwd=None):
        """The lines flags prints in a terminal of so many columns, uncoloured."""
        ours, its = pty.openpty()
        fcntl.ioctl(its, termios.TIOCSWINSZ, struct.pack("HHHH", 40, columns, 0, 0))
        cwd = cwd or self.dir
        p = subprocess.Popen([SH, self.command, *args], cwd=cwd, env=self.env(cwd), stdin=subprocess.DEVNULL, stdout=its, stderr=its)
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
        return re.sub("\033\\[[0-9;]*m", "", out.decode()).split("\r\n")

    def flags(self, *args, cwd=None, seconds=20, by=None):
        """Exit status, stdout and stderr: of flags, or of the command in by."""
        cwd = cwd or self.dir
        env = self.env(cwd)
        p = subprocess.run([SH, *(by or [self.command]), *args], cwd=cwd, env=env, stdin=subprocess.DEVNULL,
                           capture_output=True, timeout=seconds)
        return p.returncode, p.stdout, p.stderr


def check(ok, what, got=""):
    if not ok:
        faults.append(what)
        print("FAIL  %s%s" % (what, "\n      got: %r" % (got,) if got != "" else ""))


def each(one, cases):
    """The cases of a list, eight at a time: each has a home of its own."""
    with ThreadPoolExecutor(8) as pool:
        list(pool.map(one, cases))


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
    ("a flag on the second of two lines", {"user.txt": "well done\n" + A + "\n"}, A + "  user.txt · line 2 of 2", "not yet", 0),
    ("a list of names", {"user.txt": "admin\nguest\n"}, "not a flag by its looks · user.txt", "not yet", 1),
    ("a list of names, and an empty file nearer", {"user.txt": "", "loot/user.txt": "admin\nguest\n"},
     "not a flag by its looks · loot/user.txt", "not yet", 1),
    # What is where you are counts, whatever it is, and the other one is named.
    ("a list of accounts near, the flag deeper", {"user.txt": "admin:%s\nguest:x\n" % B, "a/b/c/user.txt": A + "\n"},
     "not a flag by its looks · user.txt · a flag is in a/b/c/user.txt", "not yet", 1),
    ("a saved page near, the flag deeper", {"root.txt": "<p>HTB{0ld}</p>\n<b>%s</b>\n" % A, "a/b/c/root.txt": B + "\n"},
     "not yet", "HTB{0ld}  root.txt · part of line 1 of 2 · may not be the flag · another one in a/b/c/root.txt", 0),
    ("a flag without a form near, a hash deeper", {"user.txt": "S3CR3T-user-flag-here\n", "content/user.txt": A + "\n", "root.txt": B},
     "S3CR3T-user-flag-here  user.txt · may not be the flag · another one in content/user.txt", B + "  root.txt", 0),
    ("an error near, the flag deeper", {"user.txt": "su: Authentication failure\n", "loot/user.txt": (A, 60)},
     "su: Authentication failure  user.txt · may not be the flag · an older one in loot/user.txt", "not yet", 0),
    ("nothing near, the flag deeper", {"user.txt": " \n", "loot/user.txt": A + "\n"}, A + "  loot/user.txt", "not yet", 0),
    ("a flag near, a guess deeper", {"user.txt": (A, 60), "loot/user.txt": "it is HTB{a}!"}, A + "  user.txt", "not yet", 0),
    ("two that differ, the deeper one new", {"user.txt": (A, 60), "loot/user.txt": B},
     A + "  user.txt · a newer one in loot/user.txt", "not yet", 0),
    ("two that differ, neither where you are", {"a/user.txt": (A, 60), "a/b/user.txt": B},
     B + "  a/b/user.txt · an older one in a/user.txt", "not yet", 0),
    ("two that differ, the nearer one new", {"user.txt": A, "loot/user.txt": (B, 60)},
     A + "  user.txt · an older one in loot/user.txt", "not yet", 0),
    ("two that differ, as old", {"user.txt": A, "loot/user.txt": B}, A + "  user.txt · another one in loot/user.txt", "not yet", 0),
    ("two that agree", {"user.txt": A, "loot/user.txt": A}, A + "  user.txt", "not yet", 0),
    ("three, and the newest agrees with the oldest", {"a/user.txt": (A, 60), "a/b/user.txt": (B, 30), "a/b/c/user.txt": A},
     A + "  a/b/c/user.txt · an older one in a/b/user.txt", "not yet", 0),
    ("three, and the newest agrees with one as old as the other", {"a/user.txt": (A, 60), "a/b/user.txt": (B, 60), "a/b/c/user.txt": B},
     B + "  a/b/c/user.txt · an older one in a/user.txt", "not yet", 0),
    ("three, and the newest is the one to name", {"user.txt": (A, 60), "a/user.txt": B, "b/user.txt": (C, 30)},
     A + "  user.txt · a newer one in a/user.txt", "not yet", 0),
    ("a sure one, and a newer one that only may be", {"a/user.txt": "it is HTB{a}!", "loot/user.txt": (A, 60)}, A + "  loot/user.txt", "not yet", 0),
    ("capitals", {"Loot/USER.TXT": A, "Root.txt": B}, A + "  Loot/USER.TXT", B + "  Root.txt", 0),
    ("both in one deep folder", {"a/b/c/d/e/f/g/user.txt": A, "a/b/c/d/e/f/g/root.txt": B},
     A + "  a/b/c/d/e/f/g/user.txt", B + "  a/b/c/d/e/f/g/root.txt", 0),
    ("empty", {"user.txt": "", "root.txt": " \n\t\n"}, "empty · user.txt", "empty · root.txt", 1),
    # Shown is another flag than the file holds: that is said, or it is whole.
    ("a tab and an unseen letter inside", {"user.txt": "HTB{a\tb}\n", "root.txt": "HTB{ab\u200bcd}\n"},
     "HTB{a b}  user.txt · cleaned of hidden characters · may not be the flag", "HTB{abcd}  root.txt · cleaned of hidden characters · may not be the flag", 0),
    ("a byte that is no text, and a colour inside", {"user.txt": b"HTB{a\xffb}\n", "root.txt": A[:9] + "\033[1m" + A[9:]},
     "HTB{ab}  user.txt · cleaned of hidden characters · may not be the flag", A + "  root.txt · cleaned of hidden characters · may not be the flag", 0),
    ("a folder out of a Windows zip, no UTF-8", {b"contrase\xf1as/user.txt": A, "root.txt": B},
     A + "  contrase\ufffdas/user.txt", B + "  root.txt", 0),
    ("a hidden folder is not looked in", {".git/user.txt": A, "root.txt": B}, "not yet", B + "  root.txt", 0),
]


# What a file holds besides, or in place of, a flag: what is shown of it, and
# whether it is surely the flag, may be it, or does not look like one. Of the
# last kind nothing is shown. The one line a file holds is, as cat would.
SURE, MAY, NOT = "", "may not be the flag", "not a flag by its looks"
HELD = [
    ("a name that flags have, any text", "flag{it is: a (strange) one}\n", "flag{it is: a (strange) one}", SURE),
    ("another name, all there is", "pwned{it's d0ne!}\n", "pwned{it's d0ne!}", SURE),
    ("another name, with code in it", "pwned{it's: done;}\n", "pwned{it's: done;}", MAY),
    ("a style sheet, all there is", "html{font-size:62.5%}\n", "html{font-size:62.5%}", MAY),
    ("one word, all there is", "W1LL-Y0U-M4K3-1T\n", "W1LL-Y0U-M4K3-1T", MAY),
    ("one line, all there is", "CTF2026-ab12-cd34 (user)\n", "CTF2026-ab12-cd34 (user)", MAY),
    ("an error", "cat: /root/root.txt: Permission denied\n", "cat: /root/root.txt: Permission denied", MAY),
    ("one account", "administrator:Summer2024!\n", "administrator:Summer2024!", MAY),
    ("one account of a dump", "Administrator:500:%s:%s:::\n" % (B, A), "Administrator:500:%s:%s:::" % (B, A), MAY),
    ("a prompt around it", "root@inkblot:~# cat root.txt\n%s\nroot@inkblot:~#\n" % A, A, SURE),
    ("the same flag twice", A + "\n" + A + "\n", A, SURE),
    ("a style sheet, then the flag", "body{margin:0}\nHTB{the_flag}\n", "HTB{the_flag}", SURE),
    ("inside a line", "flag: HTB{p4rt} !\n", "HTB{p4rt}", MAY),
    ("in a sentence", "root flag is %s.\n" % A, A, MAY),
    ("two flags", "HTB{one}\nHTB{two}\n", "HTB{one}", MAY),
    ("two flags in one line", "HTB{one} HTB{two}\n", "HTB{one}", MAY),
    ("another name among lines", "well done\npwned{yes}\n", "pwned{yes}", MAY),
    ("a page with a style sheet", "<style>body{margin:0}</style>\n<body>\n<b>%s</b>\n" % A, A, MAY),
    ("a style sheet on lines", "<style>\nbody{margin:0}\n</style>\n<b>%s</b>\n" % A, A, MAY),
    ("a style sheet in the same line", "<style>.x{color:red}</style><p>HTB{real_one}</p>\n", "HTB{real_one}", MAY),
    ("a style named flag", "<style>.flag{color:red}</style><b>%s</b>\n" % A, A, MAY),
    ("a hash in a file's name before it", '<link href="/a/app.%s.css"><b>%s</b>\n' % (B, A), A, MAY),
    ("a hash in a file's name", '<link href="/a/app.%s.css">\n<p>404</p>\n' % B, None, NOT),
    ("accounts", "admin:%s\nguest:x\n" % B, None, NOT),
    ("a dump of accounts", "Administrator:500:%s:%s:::\nGuest:501:%s:%s:::\n" % (B, A, B, A), None, NOT),
    ("code", '{"error":"a{b}"}\nint main{return 0;}\n', None, NOT),
    ("two sentences", "nothing here\nnor here\n", None, NOT),
    ("one long line", "y" * 101 + "\n", None, NOT),
]


# A folder that is no box's: the two files in it are the ones, whatever is in
# them, as for cat; the target's come up with neither of them there. From
# where, what the target's box holds, what `flags user` answers: the flag, or
# None, and why; and whether that box has flags of its own to tell of: the one
# that is asked for (2), or only the other one (1).
ITS_OWN = "the target's box has its own: flags ~/ctf/inkblot"
THEIRS = "no user.txt or root.txt here, so this is the target's: ~/ctf/inkblot"
NAMES, SEALED = "~/names/user.txt is not a flag by its looks", "~/sealed/user.txt is not readable"
ROOTS = "no user.txt in ~/roots"         # which holds a root.txt that may not be read
FAILED = "~/failed/user.txt may hold the flag, or not: su: Authentication failure"
NOWHERE = "~/nowhere/user.txt is a link that leads nowhere"
LOOSE = [
    ("lab", {"user.txt": A}, C, "", 2), ("", {"user.txt": A}, C, "", 2), ("lab", {"root.txt": B}, C, "", 1),
    ("lab", {"a/b/c/d/root.txt": B}, C, "", 1), ("lab", {"loot/user.txt": "it is HTB{a}!"}, C, "", 2),
    ("lab", {}, C, "", 0), ("lab", None, C, "", 0), ("", None, C, "", 0),
    ("lab", {"user.txt": "admin\nguest\n", "root.txt": ""}, C, "", 0), ("lab", {"shut/user.txt": A}, C, "", 0),
    ("names", {"user.txt": A}, None, NAMES, 2), ("names", {"root.txt": B}, None, NAMES, 1), ("names", {"user.txt": "", "root.txt": ""}, None, NAMES, 0),
    ("names", {}, None, NAMES, 0), ("names", None, None, NAMES, 0),
    ("failed", {"user.txt": A, "root.txt": B}, None, FAILED, 2), ("failed", {}, None, FAILED, 0),
    ("sealed", {"user.txt": A}, None, SEALED, 2), ("sealed", {}, None, SEALED, 0), ("sealed", None, None, SEALED, 0),
    ("roots", {"user.txt": A}, None, ROOTS, 2), ("roots", {}, None, ROOTS, 0), ("roots", None, None, ROOTS, 0),
    ("blank", {"user.txt": A, "root.txt": B}, None, "~/blank/user.txt is empty", 2), ("nowhere", {"user.txt": A}, None, NOWHERE, 2),
    ("below", {"user.txt": A}, A, THEIRS, 0), ("below", {}, None, "no user.txt here, nor in ~/ctf/inkblot", 0),
    ("below", {"root.txt": B}, None, "no user.txt here, nor in ~/ctf/inkblot", 0),
    ("below", {"user.txt": "admin\nguest\n"}, None, "~/ctf/inkblot/user.txt is not a flag by its looks", 0),
    ("below", {"loot/user.txt": "it is HTB{a}!"}, None, "~/ctf/inkblot/loot/user.txt may hold the flag, or not (part of its line): HTB{a}", 0),
    ("below", {"shut/user.txt": A}, None, "no user.txt here, nor in ~/ctf/inkblot; shut cannot be opened", 0),
    ("below", {"user.txt": A, "shut": "user.txt"}, None, "~/ctf/inkblot/user.txt is not readable", 0),
    ("below", None, None, "no user.txt or root.txt here, and ~/ctf/inkblot is not there (riso case makes it)", 0),
]
# The rows of the list there and its status: the same, whatever the target's
# box holds.
THERE = {"lab": (C + "  user.txt", "not here", 0), "": (C + "  user.txt", "not here", 0), "names": (NOT + " · user.txt", "not here", 1),
         "failed": ("su: Authentication failure  user.txt · may not be the flag", "empty · root.txt", 0),
         "sealed": ("not readable · user.txt", "not here", 1), "roots": ("not here", "not readable · root.txt", 1),
         "blank": ("empty · user.txt", "empty · root.txt", 1), "nowhere": ("a link that leads nowhere · user.txt", "not here", 1)}


def loose(case):
    where, files, flag, says, tells = case
    # What may not be read: a folder, or the file that is named.
    files = dict(files) if files is not None else None
    shut = files and (files.pop("shut", "") or "shut/user.txt" in files and "shut")
    if (shut or where in ("sealed", "roots")) and os.getuid() == 0:
        return
    with Box() as box:
        # below holds neither file, and names no flag; what lies deeper in a
        # folder that is no box's is not looked for.
        for path, data in (("lab/user.txt", C), ("lab/other/user.txt", B), ("below/deep/user.txt", C), ("names/user.txt", "admin\nguest\n"),
                           ("names/deep/user.txt", C), ("user.txt", C), ("sealed/user.txt", C), ("roots/root.txt", C), ("blank/user.txt", ""), ("blank/root.txt", "\n"),
                           ("failed/user.txt", "su: Authentication failure\n"), ("failed/root.txt", ""), ("nowhere/deep/root.txt", C)):
            box.put("../../" + path, data)
        os.symlink("/mnt/gone/user.txt", os.path.join(box.home, "nowhere", "user.txt"))
        os.chmod(os.path.join(box.home, "sealed", "user.txt"), 0)
        os.chmod(os.path.join(box.home, "roots", "root.txt"), 0)
        for path, data in (files or {}).items():
            box.put(path, data)
        if shut:
            os.chmod(os.path.join(box.dir, shut), 0)
        if files is None:
            os.rmdir(box.dir)
        from_ = os.path.join(box.home, where).rstrip("/")
        what = "from ~/%s, with %s in the target's box" % (where, files)
        rc, out, err = box.flags("user", cwd=from_)
        want = (0 if flag else 1, flag + "\n" if flag else "", "".join("flags: %s\n" % line for line in (says, tells == 2 and ITS_OWN) if line))
        check((rc, out.decode(), err.decode()) == want, "whose flag, " + what, (rc, out, err))
        # The list is of the same folder, and says the same.
        rc, out, err = box.flags(cwd=from_)
        if where in THERE:
            got = rows(out)
            check((got.get("USER"), got.get("ROOT"), rc) == THERE[where] and out.decode().split("\n")[1].split() == ["FLAGS", ("~/" + where).rstrip("/")]
                  and "BOX" not in got and not err, "the list, " + what, (rc, out, err))
            check(("   ! %s\n" % ITS_OWN in out.decode()) == (tells > 0) == ("!" in out.decode()), "the list tells of the target's box, " + what, (rc, out, err))
        else:
            check(not out and err.count(b"\n") == 1 and err.startswith(b"flags: no user.txt or root.txt here") or not err
                  and out.decode().split("\n")[1].split() == ["FLAGS", "~/ctf/inkblot"], "the list of the target's box, " + what, (rc, out, err))
        # The folder that is named is the one that is shown, and what is below.
        if where == "lab":
            for args, one in (((".",), C), (("./other",), B)):
                rc, out, err = box.flags("user", *args, cwd=from_)
                want = (1, b"") if args == (".",) else (0, one.encode() + b"\n")
                check((rc, out) == want and (b"two flags in ~/lab: user.txt, and another one in other/user.txt" in err) == (rc == 1),
                      "named %s, %s" % (args, what), (rc, out, err))
            box.put("../other/user.txt", A)
            rc, out, err = box.flags("user", "other", cwd=from_)
            check((rc, out, err) == (0, A.encode() + b"\n", b""), "a box comes before a folder of its name, " + what, (rc, out, err))
        # Without a target, this folder is all there is.
        box.target(None)
        rc, out, err = box.flags("user", cwd=from_)
        if where == "below":
            says = "no user.txt or root.txt here, and no target with a name (flags BOX, or a folder)"
        want = (1, b"", b"flags: %s\n" % says.encode()) if says else (0, C.encode() + b"\n", b"")
        check((rc, out, err) == want, "no target, " + what, (rc, out, err))


def held(case):
    name, text, flag, sure = case
    with Box() as box:
        box.put("root.txt", text)
        rc, out, err = box.flags()
        row = rows(out).get("ROOT", "")
        if sure == NOT:
            right = (rc, row) == (1, NOT + " · root.txt")
        else:
            shown = flag if sure == SURE or len(flag) <= 64 else flag[:61] + "..."
            right = rc == 0 and row.startswith(shown + "  root.txt") and (MAY in row) == (sure == MAY)
        check(right, "held: " + name, (rc, out, err))
        # On to the next command goes a sure one, or nothing.
        rc, out, err = box.flags("root")
        want = {SURE: (0, flag, ""), MAY: (1, "", "flags: ~/ctf/inkblot/root.txt may hold the flag, or not"),
                NOT: (1, "", "flags: ~/ctf/inkblot/root.txt is not a flag by its looks\n")}[sure]
        check((rc, out.decode().rstrip("\n")) == want[:2] and (err.decode().startswith(want[2]) if want[2] else not err), "alone: " + name, (rc, out, err))


def planted(case):
    name, files, user, root, status = case
    with Box() as box:
        for path, data in files.items():
            box.put(path, data)
        rc, out, err = box.flags()
        got = rows(out)
        check((got.get("USER"), got.get("ROOT"), rc) == (user, root, status), "planted: " + name, (rc, out, err))
        check(b"FLAGS" in out and b"~/ctf/inkblot" in out, "the folder is named: " + name, out)


def whose():
    with Box() as box:
        rc, out, err = box.flags()
        check(rc == 1 and not out and err == b"flags: no user.txt or root.txt in ~/ctf/inkblot\n", "none: one line, status 1", (rc, out, err))
        # Whose flag: the box you stand in, before the target.
        box.put("user.txt", A)
        box.put("../other/content/user.txt", B)
        for where, args, flag in ((box.dir, (), A), (box.dir + "/../other/content", (), B), (box.home, (), A),
                                  (box.home, ("other",), B), (box.home, ("OTHER",), B),
                                  (box.home, (box.home + "/ctf/other",), B), (box.dir + "/../other", (".",), B)):
            where = os.path.normpath(where)
            rc, out, err = box.flags("user", *args, cwd=where)
            says = "flags: %s\n" % THEIRS if where == box.home and not args else ""
            check((rc, out, err) == (0, flag.encode() + b"\n", says.encode()), "whose flag, from %s with %s" % (where[len(box.home):] or "/", args), (rc, out, err))
        # Two that differ do not go on to the next command.
        box.put("loot/user.txt", (B, 60))
        rc, out, err = box.flags("user")
        check((rc, out, err) == (1, b"", b"flags: two flags in ~/ctf/inkblot: user.txt, and an older one in loot/user.txt\n"), "alone, with another one deeper", (rc, out, err))
        rc, out, err = box.flags("user", "loot", cwd=box.dir)
        check((rc, out, err) == (0, B.encode() + b"\n", b""), "alone, from the folder that is named", (rc, out, err))
        shutil.rmtree(box.dir + "/loot")
        # The folder of all the boxes shows no box's, nor does a link to it.
        apart = b"; the boxes are left out: flags BOX\n"
        for args, where in ((("..",), b"~/ctf"), (("~",), b"~")):
            rc, out, err = box.flags(*args)
            check((rc, out, err) == (1, b"", b"flags: no user.txt or root.txt in " + where + apart), "the folder of all the boxes: %s" % args, (rc, out, err))
        os.symlink("..", os.path.join(box.dir, "up"))
        rc, out, err = box.flags()
        check((rc, rows(out).get("USER"), rows(out).get("ROOT"), b"left out" in out) == (0, A + "  user.txt", "not yet", False), "a link to all the boxes", (rc, out, err))
        rc, out, err = box.flags("nothere")
        check(rc == 1 and not out and b"no box or folder nothere" in err, "an unknown box is an error", (rc, out, err))
        for args in (("user", "root"), ("root", "user"), ("inkblot", "user", "root")):
            rc, out, err = box.flags(*args)
            check(rc == 1 and not out and b"one flag at a time" in err, "one flag or both: flags " + " ".join(args), (rc, out, err))
        for args in (("",), ("user", ""), ("user.txt", ""), ("", "inkblot")):
            rc, out, err = box.flags(*args)
            check((rc, out, err) == (1, b"", b"flags: an empty word is no box and no file (flags --help)\n"), "an empty word: flags %s" % (args,), (rc, out, err))
        with open("/dev/full", "w") as full:
            rc = subprocess.run([SH, box.command, "user"], cwd=box.dir, env=box.env(box.dir), stdin=subprocess.DEVNULL, stdout=full, stderr=subprocess.DEVNULL).returncode
        check(rc == 1, "a flag that could not be written ends with status 1", rc)
        if os.getuid() != 0:
            os.chmod(os.path.join(box.dir, "user.txt"), 0)
            rc, out, err = box.flags()
            check(rc == 1 and rows(out).get("USER") == "not readable · user.txt", "unreadable is not missing", (rc, out, err))
            # As with cat, the status tells of it, whatever else is shown.
            box.put("root.txt", B)
            box.put("loot/user.txt", A)
            rc, out, err = box.flags()
            check((rc, rows(out).get("USER"), rows(out).get("ROOT")) == (1, "not readable · user.txt · a flag is in loot/user.txt", B + "  root.txt"),
                  "unreadable where you are, and one deeper", (rc, out, err))
            rc, out, err = box.flags("user")
            check((rc, out, err) == (1, b"", b"flags: ~/ctf/inkblot/user.txt is not readable; a flag is in loot/user.txt\n"), "the same, alone", (rc, out, err))
            os.remove(os.path.join(box.dir, "root.txt"))
            box.put("loot/user.txt", B)
            os.chmod(os.path.join(box.dir, "loot"), 0)
            os.remove(os.path.join(box.dir, "user.txt"))
            rc, out, err = box.flags()
            check(rc == 1 and b"loot cannot be opened" in err, "a closed folder is named", (rc, out, err))
            os.chmod(os.path.join(box.dir, "loot"), 0o755)
            os.chmod(os.path.join(box.dir, "loot", "user.txt"), 0)
            box.put("content/user.txt", "admin\nguest\n")
            rc, out, err = box.flags()
            check(rc == 1 and rows(out).get("USER") == "not readable · loot/user.txt", "one it may not read is named before one that is no flag", (rc, out, err))
            box.put("content/user.txt", A)
            rc, out, err = box.flags()
            check(rc == 0 and rows(out).get("USER") == A + "  content/user.txt · loot/user.txt is not readable", "and after a flag it is named too", (rc, out, err))
            shutil.rmtree(os.path.join(box.dir, "content"))
            for near, row in ((A, A + "  user.txt"), ("admin\nguest\n", "not a flag by its looks · user.txt")):
                box.put("user.txt", near)
                rc, out, err = box.flags()
                check(rows(out).get("USER") == row, "but not beside the one where you are", (rc, out, err))
            shutil.rmtree(os.path.join(box.dir, "loot"))
            os.remove(os.path.join(box.dir, "user.txt"))
        os.symlink(os.path.join(box.home, "ctf", "other", "content"), os.path.join(box.dir, "link"))
        rc, out, err = box.flags("user")
        check((rc, out) == (0, B.encode() + b"\n"), "a linked folder is looked in", (rc, out, err))
        rc, out, err = box.flags("user", "root")
        check(rc == 1 and not out, "two words are not one flag", (rc, out, err))


def links():
    # A link that cannot be followed is there, and is not "not yet".
    with Box() as box:
        box.put("closed/root.txt", B)
        os.symlink("/mnt/gone/user.txt", os.path.join(box.dir, "user.txt"))
        os.symlink("closed/root.txt", os.path.join(box.dir, "root.txt"))
        if os.getuid() != 0:
            os.chmod(os.path.join(box.dir, "closed"), 0)
            rc, out, err = box.flags()
            check((rows(out).get("USER"), rows(out).get("ROOT")) ==
                  ("a link that leads nowhere · user.txt", "not readable (it links to closed/root.txt) · root.txt"), "links that cannot be followed", (rc, out, err))
            os.chmod(os.path.join(box.dir, "closed"), 0o755)
        os.remove(os.path.join(box.dir, "root.txt"))
        shutil.rmtree(os.path.join(box.dir, "closed"))
        os.symlink("ring", os.path.join(box.dir, "root.txt"))
        os.symlink("root.txt", os.path.join(box.dir, "ring"))
        rc, out, err = box.flags("root")
        check(rc == 1 and err == b"flags: ~/ctf/inkblot/root.txt is a link that leads nowhere\n", "a link in a ring", (rc, out, err))
        # And the same deeper in the box; there is nothing in it, so the one
        # that is deeper still counts.
        os.remove(os.path.join(box.dir, "root.txt"))
        box.put("a/b/root.txt", B)
        os.symlink("/mnt/gone/root.txt", os.path.join(box.dir, "root.txt"))
        rc, out, err = box.flags()
        check((rc, rows(out).get("USER"), rows(out).get("ROOT")) == (1, "a link that leads nowhere · user.txt", B + "  a/b/root.txt · root.txt is a link that leads nowhere"),
              "a link that leads nowhere, and one deeper", (rc, out, err))
        os.remove(os.path.join(box.dir, "user.txt"))
        os.mkdir(os.path.join(box.dir, "loot"))
        os.symlink("/mnt/gone/user.txt", os.path.join(box.dir, "loot", "user.txt"))
        rc, out, err = box.flags("user")
        check(rc == 1 and err == b"flags: ~/ctf/inkblot/loot/user.txt is a link that leads nowhere\n", "a link deeper in the box", (rc, out, err))
    # A box's folder that is a link, from where it really is: it is the
    # target's, not a folder beside it.
    with Box() as box:
        far = os.path.join(box.home, "far", "inkblot")
        os.makedirs(os.path.dirname(far))
        os.rename(box.dir, far)
        os.symlink(far, box.dir)
        box.put("user.txt", A)
        for cwd in (far, box.dir):
            rc, out, err = box.flags(cwd=cwd)
            check((rc, rows(out).get("BOX"), rows(out).get("USER"), b"!" in out, err) == (0, "inkblot  HARD  Hack The Box", A + "  user.txt", False, b""),
                  "a box that is a link, from " + cwd[len(box.home):], (rc, out, err))


def gone():
    # Typed in a folder that was deleted: the target's, and nothing of riso's
    # on stderr but what the shell itself says as it starts.
    with Box() as box:
        box.put("content/user.txt", A)
        for target, want in (("inkblot", (0, A.encode() + b"\n", [b"flags: " + THEIRS.encode()])), (None, (1, b"", [b"flags: no user.txt or root.txt here, and no target with a name (flags BOX, or a folder)"]))):
            box.target(None) if target is None else None
            os.mkdir(os.path.join(box.home, "gone"))
            p = subprocess.run(["sh", "-c", 'cd "$1" && rmdir "$1" && shift && exec "$@"', "sh", os.path.join(box.home, "gone"), SH, box.command, "user"],
                               env=box.env(box.home), stdin=subprocess.DEVNULL, capture_output=True, timeout=20)
            said = p.stderr.split(b"\n")[:-1]
            check((p.returncode, p.stdout, [line for line in said if b"getcwd" not in line]) == want and len(said) - len(want[2]) <= 1,
                  "in a folder that is gone, with target %s" % target, (p.returncode, p.stdout, p.stderr))


def after():
    # What to run next: the user flag comes first, and nothing for a guess.
    for own, files, want in (("", {"user.txt": A, "root.txt": B}, "riso target own user"), ("OWN_USER=1720\n", {"user.txt": A, "root.txt": B}, "riso target own root"),
                             ("", {"root.txt": B}, "riso target own root"), ("", {"user.txt": "x HTB{a} y", "root.txt": B}, "riso target own root"),
                             ("", {"user.txt": "x HTB{a} y"}, None), ("OWN_USER=1720\nOWN_ROOT=6400\n", {"user.txt": A, "root.txt": B}, None),
                             ("", {"user.txt": (A, 60), "loot/user.txt": B}, None), ("", {"user.txt": (A, 60), "loot/user.txt": B, "root.txt": B}, "riso target own root")):
        with Box(own) as box:
            for path, data in files.items():
                box.put(path, data)
            rc, out, err = box.flags()
            check(rows(out).get("next") == want, "next, with %s owned and %s" % (own.split(), sorted(files)), (rc, out, err))
            both = "loot/user.txt" not in files and "x HTB{a} y" not in files.values() and len(files) == 2
            check((b"both flags" in out) == both, "both flags, or not, with %s" % sorted(files), (rc, out, err))

    # The times are the target's, and stay off every other box.
    with Box("OWN_USER=1720\nOWN_ROOT=6400\n") as box:
        box.put("user.txt", A)
        box.put("../other/user.txt", B)
        box.put("../other/root.txt", B)
        for args, want in (((), {"BOX": "inkblot  HARD  Hack The Box", "USER": A + "  user.txt · owned in 12m", "ROOT": "not saved · owned in 1h 30m"}),
                           (("other",), {"BOX": "other", "USER": B + "  user.txt", "ROOT": B + "  root.txt"})):
            rc, out, err = box.flags(*args)
            check((rc, rows(out)) == (0, want), "whose times, with %s" % (args,), (rc, out, err))


def twins():
    # The same flag under both names: one of the two was saved twice. That is
    # said where the tick would be, and neither goes on to the next command.
    said = "user.txt and root.txt hold the same flag"
    both = {"user.txt": A, "content/root.txt": "well done\n%s\n" % A, "loot/user.txt": A}
    for files, args, same in ((both, (), True), (both, ("content/root.txt", "user.txt"), True), (both, ("user.txt", "loot/user.txt"), False),
                              (both, ("content/root.txt",), False), ({"user.txt": A, "root.txt": B}, (), False),
                              ({"user.txt": "su: failed", "root.txt": "su: failed"}, (), False)):
        with Box() as box:
            for path, data in files.items():
                box.put(path, data)
            rc, out, err = box.flags(*args)
            text = out.decode()
            check((rc, "   ! %s\n" % said in text, err) == (0, same, b"") and not (same and ("both flags" in text or "next" in rows(out))),
                  "the same flag twice, or not: %s of %s" % (args, files), (rc, out, err))
            for what in ("user", "root"):
                rc, out, err = box.flags(what, *args)
                check((err.decode() == "flags: %s\n" % said) == same and (rc, out) == ((1, b"") if same or err else (0, files.get(what + ".txt", A).encode() + b"\n")),
                      "the same flag twice, or not, alone: %s %s of %s" % (what, args, files), (rc, out, err))


def folded(text, width):
    """A text in lines of so many letters: at a dot, else between words."""
    lines, line = [], None
    for item in text.split(" · "):
        if line is not None and len(line + " · " + item) <= width:
            line += " · " + item
            continue
        lines += [line] if line is not None else []
        line = item
    broken = [textwrap.wrap(line, width, break_long_words=False, break_on_hyphens=False) if len(line) > width else [line] for line in lines + [line]]
    return sum(broken, [])


def narrow():
    # No terminal is too narrow for a flag that is not wider than itself: it
    # is whole on one line, one of its own when it has to be, and then what is
    # said beside it stands beside its name. Else that breaks between words,
    # below it, and nothing is lost. The same at every width, worked out here
    # from what a wide terminal shows.
    def shown(line, columns):
        if len(line) <= columns:
            return [line]
        if line.startswith("flags: "):
            return [(" " * 7 if i else "flags: ") + part for i, part in enumerate(folded(line[7:], columns - 7))]
        if line.startswith("   FLAGS "):
            return ["   FLAGS", "   " + line[11:]]
        if line.startswith("   ! "):
            return [(" " * 5 if i else "   ! ") + part for i, part in enumerate(folded(line[5:], columns - 5))]
        head, rest, pad = line[:11], line[11:], " " * 11
        at = rest.rfind("  ") if head.startswith("   BOX") else rest.find("  ")
        value, note = (rest[:at], rest[at + 2:]) if at > 0 else (rest, "")
        if note or re.fullmatch("[0-9a-f]{32}", value) or head.startswith("   next"):
            if len(head + value) > columns:
                beside = folded(note, columns - 11) if note else [""]
                return [head + beside[0]] + [pad + part for part in beside[1:]] + [("   " if len(value) + 3 <= columns else "") + value]
            top = [head + value]
        else:
            top = [(pad if i else head) + part for i, part in enumerate(folded(value, columns - 11))]
        return top + [pad + part for part in folded(note, columns - 11) if note]

    with Box("OWN_USER=1720\nOWN_ROOT=6400\n") as box, Box() as new:
        new.put("root.txt", B)
        box.put("content/user.txt", A)
        box.put("content/root.txt", (B, 60))
        box.put("loot/root.txt", "part of it: %s." % A)
        box.put("root.txt", C)
        box.put("list/user.txt", "admin\nguest\n")
        box.put("../../lab/user.txt", B)
        lines = [(columns, args) for columns in range(24, 125) for args in ((), ("loot/root.txt", "content/user.txt"))]
        lines += [(columns, args) for columns in range(24, 125, 7) for args in (("root",), ("nope",), ("list",), ("user", "loot"), ("user.txt", "inkblot"), "lab", "new")]

        def one(line):
            columns, args = line
            # A folder that is no box's, with a word on the target's; and a box
            # with a command to run next.
            at, where, args = {"lab": (box, os.path.join(box.home, "lab"), ()), "new": (new, None, ())}.get(args, (box, None, args))
            wide, got = (at.terminal(n, *args, cwd=where) for n in (400, columns))
            want = [part.rstrip() for text in wide for part in shown(text, columns)]
            check([text.rstrip() for text in got] == want and "".join(wide), "a terminal of %d columns, flags %s from %s" % (columns, " ".join(args), where), (got, want))
        each(one, lines)


def made():
    # Flags of every kind, in files of every kind, anywhere in the box.
    r = random.Random(7)
    inner = "abcXYZ0189_-!?.,:;@#$%&*()[]<>/\\'\"|~^=+ `ñé€"
    names = ["content", "Loot", "my loot", "it's", "a;b", "$HOME", "*", "-n", "d\\n", "ñ", "\udcf1o"]
    boxes = []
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
        boxes.append((i, flags, files))

    def one(job):
        i, flags, files = job
        with Box() as box:
            for path, data in files.items():
                box.put(path, data)
            for what, flag in flags.items():
                rc, out, err = box.flags(what)
                check((rc, out, err) == (0, flag.encode() + b"\n", b""), "box %d, %s flag" % (i, what), (flag, files, rc, out, err))
    each(one, boxes)


def several(i):
    """Some files of one name. The one where you are is the one, whatever it
    holds; with nothing in it, or none there, the surest counts, then the
    newest, then the nearest. Alone goes only a flag that every sure file
    agrees on."""
    r = random.Random(1000 + i)
    what = r.choice(("user", "root"))
    files = {}
    for _ in range(r.randint(1, 5)):
        path = "/".join([r.choice("abc") for _ in range(r.randint(0, 3))] + [r.choice((what, what.upper())) + ".txt"])
        flag, old = r.choice((A, B, C)), r.choice((0, 0, 60, 120))
        files[path] = r.choice(((2, flag, old, flag), (2, flag, old, "well done\n%s\n" % flag), (1, flag, old, "it is %s, then" % flag),
                                (0, "", old, "admin\nguest\n"), (-1, "", old, " \n")))
    here = r.choice([""] + [os.path.dirname(path) for path in files])
    near = sorted(files, key=lambda path: (os.path.dirname(path) != here, path.count("/"), path.encode()))
    own = [path for path in near if os.path.dirname(path) == here and files[path][0] >= 0]
    best = max(own or near, key=lambda path: (max(files[path][0], 0), files[path][0] > 0 and -files[path][2]))
    looks, flag, old, _ = files[best]
    others = [path for path in near if files[path][0] == 2 and files[path][1] != flag and (own or looks == 2)]
    with Box() as box:
        for path, (_, _, age, text) in files.items():
            box.put(path, (text, age))
        from_ = os.path.join(box.dir, here)
        rc, out, err = box.flags(cwd=from_)
        row = rows(out).get(what.upper(), "")
        alone = box.flags(what, cwd=from_)
    said = re.search(r" · (?:(an older|a newer|another) one|a flag is) in (\S+)$", row)
    # The other one it names is the newest of them.
    right = said is not None and said[2] in others and files[said[2]][2] == min(files[path][2] for path in others) if others else not said
    if looks > 0:
        right = right and rc == 0 and row.startswith("%s  %s" % (flag, best)) and (MAY in row) == (looks == 1)
        right = right and (not others or said[1] == ("an older" if files[said[2]][2] > old else "a newer" if files[said[2]][2] < old else "another"))
    else:
        text = [path for path in own or near if files[path][0] == 0]
        right = right and rc == 1 and row.split(" · ")[:2] == ([NOT, text[0]] if text else ["empty", near[0]])
    check(right, "several files, %d" % i, (here, files, rc, out, err))
    sure = looks == 2 and not others
    check(alone[:2] == ((0, flag.encode() + b"\n") if sure else (1, b"")) and (alone[2] == b"") == sure
          and (b"two flags in ~/ctf/inkblot: " in alone[2]) == bool(others and looks > 0), "alone of several files, %d" % i, (files, alone))


def anywhere(i):
    """Files strewn over two boxes and folders that are no box's, and flags
    typed in one of the folders. What must come up is worked out here apart
    from riso: whose files, and which of them."""
    r = random.Random(5000 + i)
    folders = ["ctf/inkblot", "ctf/inkblot/content", "ctf/inkblot/content/.old", "ctf/other", "ctf/other/loot", "lab", "lab/below", "ctf", ""]
    files = {}
    for folder in folders:
        for what in ("user", "root"):
            if r.random() < .4:
                flag, old = "%032x" % r.getrandbits(128), r.choice((0, 60, 120))
                name = r.choice((what, what, what.upper())) + ".txt"
                files[os.path.join(folder, name)] = r.choice(((2, flag, old, flag + "\n"), (2, flag, old, flag), (2, flag, old, flag + "\r\n"),
                                                               (1, flag, old, "it is %s, then\n" % flag), (0, "", old, "admin\nguest\n"), (0, "", old, "")))
    here, target = r.choice(folders), r.choice(("inkblot", "other", "other", None))

    def under(top):
        # What a look at a box finds: hidden folders only when you are in them.
        return [path for path in files if path.startswith(top + "/") and (not os.path.dirname(path).endswith(".old") or os.path.dirname(path) == here)]

    def best(paths, near, what):
        # The file whose flag must come up, or none: of those right in near
        # that hold anything, else of all.
        those = [path for path in paths if os.path.basename(path).lower() == what + ".txt"]
        those = [path for path in those if os.path.dirname(path) == near and files[path][3].strip()] or those
        those = [path for path in those if files[path][0]]
        return max(those, key=lambda path: (files[path][0], -files[path][2], -path.count("/")), default=None)

    mine = [path for path in files if os.path.dirname(path) == here]
    box_, theirs = re.match(r"ctf/[^/]+", here), under("ctf/" + (target or "-"))
    tell = False
    if box_:
        top, near, counts = box_[0], here, under(box_[0])
    elif mine:
        top, near, counts = here, here, mine
        tell = any(best(theirs, "ctf/%s" % target, what) for what in ("user", "root"))
    elif target:
        top, near, counts = "ctf/" + target, "ctf/" + target, theirs
    else:
        top = near = counts = None
    with Box() as box:
        for path, (_, _, age, text) in files.items():
            box.put("../../" + path, (text, age))
        for folder in folders:
            os.makedirs(os.path.join(box.home, folder), exist_ok=True)
        box.target(None)
        if target:
            box.target(target)
        from_ = os.path.join(box.home, here).rstrip("/")
        rc, out, err = box.flags(cwd=from_)
        cat = {what: "".join(open(os.path.join(box.home, path)).read() for path in mine
                             if os.path.basename(path).lower() == what + ".txt") for what in ("user", "root")}
    got = rows(out)
    if not counts:
        check(rc == 1 and not out and err.count(b"\n") == 1 and err.startswith(b"flags: no user.txt or root.txt "), "anywhere, %d: none" % i, (here, target, files, rc, out, err))
        return
    home, shown = os.path.join("~", top).rstrip("/"), 0
    right = out.decode().split("\n")[1].split() == ["FLAGS", home] and not err and (ITS_OWN.replace("inkblot", target or "") in out.decode()) == tell
    for what in ("user", "root"):
        row, right_one = got[what.upper()], best(counts, near, what)
        # Where cat would print something, there is no flag that is not in it.
        right = right and (not cat[what].strip() or all(flag in cat[what] for flag in re.findall("[0-9a-f]{32}", row)))
        if not right_one:
            right = right and not re.search("[0-9a-f]{32}", row)
            continue
        shown += 1
        right = right and row.split()[0] == files[right_one][1] and row.split()[1] == os.path.relpath(right_one, top or ".")
    check(right and rc == (0 if shown else 1), "anywhere, %d" % i, (here, target, files, rc, out.decode(), err))


def exact():
    # The part that fails is the last one to run.
    for part in (lambda: each(held, HELD), lambda: each(planted, PLANTED), lambda: each(loose, LOOSE), whose, links, gone, after, twins, narrow,
                 lambda: each(several, range(2 * int(os.environ.get("BOXES", "60")))),
                 lambda: each(anywhere, range(5 * int(os.environ.get("BOXES", "60")))), made):
        part()
        if faults:
            return


# ------------------------------------------------------------------- names
# Files by name, as cat takes them. From ~/lab: what is typed, the folder in
# the first line, the rows in their order, what it says on stderr.
FILES = [
    ("root.txt user.txt", "~/lab", ["ROOT", B + "  root.txt", "USER", A + "  user.txt"], ""),
    ("user.txt root.txt", "~/lab", ["USER", A + "  user.txt", "ROOT", B + "  root.txt"], ""),
    ("user.txt", "~/lab", ["USER", A + "  user.txt"], ""), ("./root.txt", "~/lab", ["ROOT", B + "  root.txt"], ""),
    ("../lab/user.txt", "~/lab", ["USER", A + "  user.txt"], ""), ("loot/USER.TXT", "~/lab/loot", ["USER", C + "  USER.TXT"], ""),
    ("loot/USER.TXT root.txt", "~/lab", ["USER", C + "  loot/USER.TXT", "ROOT", B + "  root.txt"], ""),
    ("user.txt loot/USER.TXT", "~/lab", ["USER", A + "  user.txt", "USER", C + "  loot/USER.TXT"], ""),
    ("{home}/lab/root.txt {home}/ctf/inkblot/content/user.txt", "~", ["ROOT", B + "  lab/root.txt", "USER", D + "  ctf/inkblot/content/user.txt"], ""),
    ("{home}/ctf/inkblot/content/user.txt", "~/ctf/inkblot/content", ["BOX", "inkblot  HARD  Hack The Box", "USER", D + "  user.txt"], ""),
    ("{home}/ctf/other/loot/user.txt", "~/ctf/other/loot", ["BOX", "other", "USER", C + "  user.txt"], ""),
    ("link/user.txt", "~/lab/link", ["BOX", "inkblot  HARD  Hack The Box", "USER", D + "  user.txt"], ""),
    ("gone/user.txt root.txt", "~/lab", ["ROOT", B + "  root.txt"], "gone/user.txt is not there"),
    ("gone/user.txt", None, [], "gone/user.txt is not there"), ("shut/user.txt", None, [], "shut/user.txt is not readable"),
    ("sealed/user.txt user.txt", "~/lab", ["USER", A + "  user.txt"], "sealed/user.txt is not readable"),
    ("folder/user.txt", "~/lab/folder/user.txt", ["USER", A + "  user.txt", "ROOT", "not here"], ""),
    ("{home}/ctf/inkblot/content", "~/ctf/inkblot/content", ["BOX", "inkblot  HARD  Hack The Box", "USER", D + "  user.txt", "ROOT", "not here"], ""),
    ("{home}/ctf/inkblot", "~/ctf/inkblot", ["BOX", "inkblot  HARD  Hack The Box", "USER", D + "  content/user.txt", "ROOT", "not yet"], ""),
    ("pipe/user.txt", None, [], "pipe/user.txt is no file"), ("nowhere/user.txt", None, [], "nowhere/user.txt is a link that leads nowhere"),
    ("list/user.txt", "~/lab/list", ["USER", "not a flag by its looks · user.txt"], None), ("list/root.txt", "~/lab/list", ["ROOT", "empty · root.txt"], None),
    ("proof.txt local.txt", None, [], "proof.txt is not called user.txt or root.txt"), ("user flag.txt", None, [], "flag.txt is not called user.txt or root.txt"),
    ("notes.txt", None, [], "notes.txt is not called user.txt or root.txt"), ("user.txt notes.txt", None, [], "notes.txt is not called user.txt or root.txt"),
    ("user.txt inkblot", None, [], "a box or files, not both (flags --help)"), ("user root.txt", None, [], "no user.txt among those files"),
    ("inkblot other", None, [], "one box at a time (flags --help)"), ("--all", None, [], "unknown option: --all (flags --help)"),
    ("-- user.txt root.txt", "~/lab", ["USER", A + "  user.txt", "ROOT", B + "  root.txt"], ""), ("root.txt -- ./user.txt", "~/lab", ["ROOT", B + "  root.txt", "USER", A + "  user.txt"], ""),
    ("-- -x/user.txt", "~/lab/-x", ["USER", C + "  user.txt"], ""), ("-- -x", "~/lab/-x", ["USER", C + "  user.txt", "ROOT", "not here"], ""),
    ("-x/user.txt", None, [], "unknown option: -x/user.txt (flags --help)"), ("-- --help", None, [], "no box or folder --help (the boxes are in ~/ctf)"),
    ("-- user", None, [], "no box or folder user (the boxes are in ~/ctf)"),
]


def lab(box):
    """A folder with everything that can be named in it."""
    for path, data in (("user.txt", A), ("root.txt", B), ("loot/USER.TXT", C), ("sealed/user.txt", C), ("shut/user.txt", C),
                       ("list/user.txt", "admin\nguest\n"), ("list/root.txt", ""), ("notes.txt", A), ("folder/user.txt/user.txt", A), ("-x/user.txt", C)):
        box.put("../../lab/" + path, data)
    box.put("content/user.txt", D)
    box.put("../other/loot/user.txt", C)
    top = os.path.join(box.home, "lab")
    for d in ("pipe", "nowhere"):
        os.mkdir(os.path.join(top, d))
    os.mkfifo(os.path.join(top, "pipe", "user.txt"))
    os.symlink("/mnt/gone/user.txt", os.path.join(top, "nowhere", "user.txt"))
    os.symlink(os.path.join(box.dir, "content"), os.path.join(top, "link"))
    os.chmod(os.path.join(top, "sealed", "user.txt"), 0)
    os.chmod(os.path.join(top, "shut"), 0)
    return top


def named(case):
    typed, title, want, says = case
    if os.getuid() == 0 and re.search("sealed|shut", typed):
        return
    with Box() as box:
        top = lab(box)
        args = typed.format(home=box.home).split()
        rc, out, err = box.flags(*args, cwd=top)
        text = out.decode()
        got = [word for row in re.findall(r"^   (BOX|USER|ROOT) +(.*)$", text, re.M) for word in row]
        both = {"USER", "ROOT"} <= {want[i] for i in range(0, len(want), 2) if not want[i + 1].startswith("not ")}
        after_ = "next" in rows(out)            # the target's, and no other's
        check(rc == (0 if says == "" else 1) and err.decode() == ("flags: %s\n" % says if says else "") and got == want
              and (text.split("\n")[1].split() == ["FLAGS", title] if title else not out)
              and ("both flags" in text) == both and after_ == ("inkblot  HARD  Hack The Box" in want) and "!" not in text, "files by name: flags " + typed, (rc, out, err))
        # Alone, as ever.
        if typed == "loot/USER.TXT root.txt":
            rc, out, err = box.flags("user", *args, cwd=top)
            check((rc, out, err) == (0, C.encode() + b"\n", b""), "one flag of files by name", (rc, out, err))
        if typed == "gone/user.txt root.txt":
            rc, out, err = box.flags("root", *args, cwd=top)
            check((rc, out, err) == (1, B.encode() + b"\n", b"flags: gone/user.txt is not there\n"), "one flag, beside a file that is not there", (rc, out, err))


def names():
    each(named, FILES)


# -------------------------------------------------------------------- same
def same():
    """`riso flags` prints what flags prints, but for its name in a message."""
    lines = [(typed.split(), "lab") for typed, *_ in FILES] + [
        ([], "lab"), ([], "ctf/inkblot"), ([], "ctf/inkblot/content"), ([], "ctf/other"), ([], ""), ([], "empty"), (["user"], "lab"), (["root"], "ctf/inkblot"),
        (["inkblot"], ""), (["nope"], ""), (["~"], ""), (["user", "root"], ""), (["--help"], ""), (["help"], ""), (["user", "inkblot", "other"], "")]

    def one(line):
        args, where = line
        with Box() as box:
            lab(box)
            os.makedirs(os.path.join(box.home, "empty"))
            args = [a.format(home=box.home) for a in args]
            mine = box.flags(*args, cwd=os.path.join(box.home, where))
            rc, out, err = box.flags("flags", *args, cwd=os.path.join(box.home, where), by=[RISO])
            out, err = (re.sub(rb"\briso flags\b", b"flags", text) for text in (out, err))
            check(mine == (rc, out, re.sub(rb"^riso: ", b"flags: ", err, flags=re.M)), "riso flags %s, from ~/%s" % (" ".join(args), where), (mine, (rc, out, err)))
            check(b"riso flags" not in mine[1] + mine[2] and b"riso:" not in mine[2], "flags calls itself riso: %s" % args, mine)
    each(one, lines)


# ------------------------------------------------------------------- clean
UNSEEN = "\x00-\x09\x0b-\x1f\x7f-\x9f\u200b-\u200f\u2028-\u202e\u2060-\u206f\ufeff"


def snapshot(top):
    seen = {}
    for folder, dirs, files in os.walk(os.fsencode(top)):
        for name in dirs + files:
            path = os.path.join(folder, name)
            st = os.lstat(path)
            body = b""
            if os.path.islink(path):
                body = os.readlink(path)
            elif name in files:
                with open(path, "rb") as f:
                    body = f.read()
            seen[path] = (st.st_mode, st.st_size, st.st_mtime_ns, hashlib.sha256(body).hexdigest())
    return seen


def clean():
    parts = [b"\033[31m", b"\033[2J", b"\033]0;title\007", b"\033]8;;http://x\033\\", b"\033[", b"\033", b"\302\233", b"\302\2332J", b"\r",
             b"\b", b"\007", b"\t", b"\0", b"\177", b"\342\200\256", b"\342\200\213", b"\342\201\246", b"\357\273\277", b"\377", b"\303",
             b"\n", b" ", b"a", b"HTB{", b"}", b"0f3b", "ñ€".encode(), b"\302\205", b"\x1b(0", b"\x1bP1$r", b"\x9b31m"]

    def some(r, least, most):
        return b"".join(r.choice(parts) for _ in range(r.randint(least, most)))

    def called(r, least, text=False):
        """A name for a folder: whatever a name may hold, or only text."""
        name = re.sub(b"[\0/\n]", b"", some(r, least, 5))
        name = name.decode("utf-8", "ignore").encode() if text else name
        return name if name or not least else b"\033[1m"

    def one(i):
        r = random.Random(i)
        with Box() as box:
            # The target's box, and one whose own name is odd, with two files
            # that differ and one that may not be read.
            odd = os.path.join(os.fsencode(box.home), b"ctf", called(r, 1))
            here = [(box.dir, args) for args in ((), ("user",), ("root",))]
            here += [(odd, ()), (odd, ("user",)), (box.home, (os.path.basename(odd),)), (box.home, (called(r, 1) + b"?",))]
            for what in ("user", "root"):
                box.put(os.path.join(called(r, 0, True), what.encode() + b".txt"), some(r, 0, 40))
                box.put(os.path.join(odd, called(r, 0), what.encode() + b".txt"), r.choice((b"", A.encode(), some(r, 0, 9))))
            box.put(os.path.join(odd, called(r, 1), b"USER.txt"), B)
            shut = os.path.join(odd, called(r, 1), b"Root.txt")
            box.put(shut, B)
            # And one with a link into a folder that is closed: its row says
            # where it leads.
            closed = os.path.join(os.fsencode(box.home), b"closed", called(r, 1))
            links = os.path.join(os.fsencode(box.home), b"ctf", b"links")
            os.makedirs(closed)
            os.makedirs(links)
            os.symlink(os.path.join(closed, called(r, 1)), os.path.join(links, b"root.txt"))
            here += [(links, ()), (links, ("root",))]
            # And a list where you are, with the flag deeper in the box.
            listed = os.path.join(os.fsencode(box.home), b"ctf", b"listed")
            box.put(os.path.join(listed, b"user.txt"), "admin\nguest\n")
            box.put(os.path.join(listed, called(r, 1), b"user.txt"), A)
            here += [(listed, ()), (listed, ("user",))]
            # And a folder that is no box's, seen beside the target's.
            lab = os.path.join(os.fsencode(box.home), b"lab", called(r, 1))
            box.put(os.path.join(lab, b"user.txt"), A)
            here += [(lab, ()), (lab, ("user",)), (lab, ("root",))]
            # And files by name, one of them not there, and words that are none.
            here += [(box.home, (os.path.join(lab, b"user.txt"), os.path.join(odd, called(r, 1), b"root.txt"))),
                     (lab, (b"-" + called(r, 1),)), (lab, ("user.txt", os.path.join(called(r, 1), b"notes")))]
            before = snapshot(box.home)
            os.chmod(shut, 0)
            os.chmod(closed, 0)
            for where, args in here:
                rc, out, err = box.flags(*args, cwd=where)
                text = (out + err).decode("utf-8", "replace")
                # A byte that is no text is drawn as \ufffd. A flag has none; the
                # name of a folder keeps its own, as ls shows it.
                bad = re.findall("[%s%s]" % (UNSEEN, "\ufffd" if where == box.dir else ""), text)
                check(not bad, "box %d %s: control characters printed" % (i, args), (bad, text))
                check(rc in (0, 1), "box %d %s: exit status" % (i, args), rc)
            check(os.stat(shut).st_mode & 0o777 == 0, "box %d: a mode changed" % i)
            os.chmod(shut, 0o644)
            os.chmod(closed, 0o755)
            check(snapshot(box.home) == before, "box %d: something in the box changed" % i)
    each(one, range(int(os.environ.get("BOXES", "60"))))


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
        def timed(name, status=None, cwd=None):
            t = time.monotonic()
            try:
                rc, out, err = box.flags(seconds=5, cwd=cwd)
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
        os.mkdir(os.path.join(box.home, "lab"))
        os.mkfifo(os.path.join(box.home, "lab", "user.txt"))
        timed("a pipe called user.txt, in a folder that is no box", 0, cwd=os.path.join(box.home, "lab"))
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
        lab = os.path.join(box.home, "lab")
        os.remove(os.path.join(lab, "user.txt"))
        box.put(os.path.join(lab, "user.txt"), A)
        os.remove(os.path.join(box.dir, "root.txt"))
        shutil.rmtree(os.path.join(box.dir, "repo"))
        timed("the same, in a folder that is no box", cwd=lab)
        os.environ["PATH"] = path


if __name__ == "__main__":
    parts = {"exact": exact, "names": names, "same": same, "clean": clean, "ends": ends}
    chosen = [a for a in sys.argv[1:] if a in parts] or list(parts)
    for part in chosen:
        before = len(faults)
        parts[part]()
        print("%s  %s" % ("ok  " if len(faults) == before else "FAIL", part))
    sys.exit(1 if faults else 0)
