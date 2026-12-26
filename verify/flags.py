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
from concurrent.futures import ThreadPoolExecutor

RISO = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "bin", "riso")
SH = os.environ.get("RISO_SH", "sh")
A = "0f3b1c9e5d7a4b2c8e6f0a1b2c3d4e5f"
B = "9a8b7c6d5e4f30211223344556677889"
C = "HTB{4n0th3r_b0x}"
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
        with open(os.path.join(self.home, "state", "risograph", "target"), "w") as f:
            f.write("IP=10.10.11.42\nNAME=inkblot\nPLATFORM=htb\nLEVEL=hard\nSTARTED=1000\n" + self.owned)
        return self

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
    ("a list of names", {"user.txt": "admin\nguest\n"}, "not a flag by its looks  user.txt", "not yet", 1),
    ("a list of names, and an empty file nearer", {"user.txt": "", "loot/user.txt": "admin\nguest\n"},
     "not a flag by its looks  loot/user.txt", "not yet", 1),
    ("a list of accounts near, the flag deeper", {"user.txt": "admin:%s\nguest:x\n" % B, "a/b/c/user.txt": A + "\n"},
     A + "  a/b/c/user.txt", "not yet", 0),
    ("a saved page near, the flag deeper", {"root.txt": "<p>HTB{0ld}</p>\n<b>%s</b>\n" % A, "a/b/c/root.txt": B + "\n"},
     "not yet", B + "  a/b/c/root.txt", 0),
    ("a list near, the flag deeper", {"user.txt": "admin\nguest\n", "loot/user.txt": A + "\n"},
     A + "  loot/user.txt", "not yet", 0),
    ("two that differ, the deeper one new", {"user.txt": (A, 60), "loot/user.txt": B},
     B + "  loot/user.txt · an older one in user.txt", "not yet", 0),
    ("two that differ, the nearer one new", {"user.txt": A, "loot/user.txt": (B, 60)},
     A + "  user.txt · an older one in loot/user.txt", "not yet", 0),
    ("two that differ, as old", {"user.txt": A, "loot/user.txt": B}, A + "  user.txt · another one in loot/user.txt", "not yet", 0),
    ("two that agree", {"user.txt": A, "loot/user.txt": A}, A + "  user.txt", "not yet", 0),
    ("three, and the newest agrees with the oldest", {"user.txt": (A, 60), "a/user.txt": (B, 30), "a/b/user.txt": A},
     A + "  a/b/user.txt · an older one in a/user.txt", "not yet", 0),
    ("a sure one, and a newer one that only may be", {"user.txt": "it is HTB{a}!", "loot/user.txt": (A, 60)}, A + "  loot/user.txt", "not yet", 0),
    ("capitals", {"Loot/USER.TXT": A, "Root.txt": B}, A + "  Loot/USER.TXT", B + "  Root.txt", 0),
    ("both in one deep folder", {"a/b/c/d/e/f/g/user.txt": A, "a/b/c/d/e/f/g/root.txt": B},
     A + "  a/b/c/d/e/f/g/user.txt", B + "  a/b/c/d/e/f/g/root.txt", 0),
    ("empty", {"user.txt": "", "root.txt": " \n\t\n"}, "empty  user.txt", "empty  root.txt", 1),
    ("a folder out of a Windows zip, no UTF-8", {b"contrase\xf1as/user.txt": A, "root.txt": B},
     A + "  contrase\ufffdas/user.txt", B + "  root.txt", 0),
    ("a hidden folder is not looked in", {".git/user.txt": A, "root.txt": B}, "not yet", B + "  root.txt", 0),
]


# What a file holds besides, or in place of, a flag: what is shown of it, and
# whether it is surely the flag, may be it, or does not look like one. Of the
# last kind nothing is shown.
SURE, MAY, NOT = "", "may not be the flag", "not a flag by its looks"
HELD = [
    ("a name that flags have, any text", "flag{it is: a (strange) one}\n", "flag{it is: a (strange) one}", SURE),
    ("another name, all there is", "pwned{it's d0ne!}\n", "pwned{it's d0ne!}", SURE),
    ("another name, with code in it", "pwned{it's: done;}\n", "pwned{it's: done;}", MAY),
    ("a style sheet, all there is", "html{font-size:62.5%}\n", "html{font-size:62.5%}", MAY),
    ("one word, all there is", "W1LL-Y0U-M4K3-1T\n", "W1LL-Y0U-M4K3-1T", MAY),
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
    ("a dump of accounts", "Administrator:500:%s:%s:::\n" % (B, A), None, NOT),
    ("one account", "administrator:Summer2024!\n", None, NOT),
    ("code", '{"error":"a{b}"}\nint main{return 0;}\n', None, NOT),
    ("an error", "cat: /root/root.txt: Permission denied\n", None, NOT),
    ("a sentence", "nothing here\n", None, NOT),
    ("one long word", "y" * 101 + "\n", None, NOT),
]


# A folder that is no box's. From where, what the target's box holds, what
# `riso flags user` answers: the flag, or None, and what it says besides.
ITS_OWN = "this folder has its own: riso flags ."
LOOSE = [
    ("lab", {"user.txt": A}, A, ITS_OWN), ("names", {"user.txt": A}, A, ""), ("", {"user.txt": A}, A, ""),
    ("lab", {}, C, "not the target's: ~/ctf/inkblot holds no flag"),
    ("lab", None, C, "not the target's: ~/ctf/inkblot holds no flag"),
    ("lab", {"user.txt": "admin\nguest\n", "root.txt": ""}, C, "not the target's: ~/ctf/inkblot holds no flag"),
    ("lab", {"root.txt": B}, None, "no user.txt in ~/ctf/inkblot (%s)" % ITS_OWN),
    ("lab", {"loot/user.txt": "it is HTB{a}!"}, None, "~/ctf/inkblot/loot/user.txt may hold the flag, or not (part of its line): HTB{a}"),
    ("lab", {"shut/user.txt": A}, None, "no user.txt in ~/ctf/inkblot; shut cannot be opened (%s)" % ITS_OWN),
    ("lab", {"user.txt": A, "shut": "user.txt"}, None, "~/ctf/inkblot/user.txt is not readable"),
    ("lab", {"root.txt": A, "shut": "root.txt"}, None, "no user.txt in ~/ctf/inkblot (%s)" % ITS_OWN),
    ("names", {}, None, "no user.txt in ~/ctf/inkblot"),
    ("names", None, None, "~/ctf/inkblot is not there (riso case makes it)"),
    ("", {}, None, "no user.txt in ~/ctf/inkblot (%s)" % ITS_OWN),
    ("sealed", {"user.txt": A}, A, ITS_OWN), ("sealed", {}, None, "~/sealed/user.txt is not readable"),
]


def loose(case):
    where, files, flag, says = case
    # What may not be read: a folder, or the file that is named.
    files = dict(files) if files is not None else None
    shut = files and (files.pop("shut", "") or "shut/user.txt" in files and "shut")
    if (shut or where == "sealed") and os.getuid() == 0:
        return
    with Box() as box:
        for path, data in (("lab/user.txt", C), ("lab/other/user.txt", C), ("names/user.txt", "admin\nguest\n"), ("user.txt", C),
                           ("sealed/user.txt", C)):
            box.put("../../" + path, data)
        os.chmod(os.path.join(box.home, "sealed", "user.txt"), 0)
        for path, data in (files or {}).items():
            box.put(path, data)
        if shut:
            os.chmod(os.path.join(box.dir, shut), 0)
        if files is None:
            os.rmdir(box.dir)
        from_ = os.path.join(box.home, where).rstrip("/")
        what = "from ~/%s, with %s in the target's box" % (where, files)
        rc, out, err = box.riso("flags", "user", cwd=from_)
        want = (0 if flag else 1, (flag + "\n" if flag else "").encode(), ("riso: %s\n" % says if says else "").encode())
        check((rc, out, err) == want, "whose flag, " + what, (rc, out, err))
        # The list is of the same folder, and says the same.
        rc, out, err = box.riso("flags", cwd=from_)
        check(not err or err.startswith(b"riso: ") and err.count(b"\n") == 1, "the shell complains itself, " + what, err)
        if flag:
            home = "~/lab" if flag == C else "~/ctf/inkblot"
            check(rc == 0 and rows(out).get("USER", "").startswith(flag) and home in out.decode().split("\n")[1]
                  and ("   ! %s\n" % says if says else "") in out.decode() and says.count("") > 0 == (not says and "!" in out.decode()),
                  "the list, " + what, (rc, out, err))
        # The folder that is named is the one that is shown.
        if where == "lab":
            for args, one in (((".",), C), (("./other",), C)):
                rc, out, err = box.riso("flags", "user", *args, cwd=from_ if args != (".",) else from_ + "/other")
                check((rc, out, err) == (0, one.encode() + b"\n", b""), "named %s, %s" % (args, what), (rc, out, err))
            box.put("../other/user.txt", B)
            rc, out, err = box.riso("flags", "user", "other", cwd=from_)
            check((rc, out, err) == (0, B.encode() + b"\n", b""), "a box comes before a folder of its name, " + what, (rc, out, err))
        # Without a target, this folder is all there is.
        os.remove(os.path.join(box.home, "state", "risograph", "target"))
        rc, out, err = box.riso("flags", "user", cwd=from_)
        why = {"names": "not a flag by its looks", "sealed": "not readable"}.get(where)
        want = (1, b"", b"riso: ~/%s/user.txt is %s\n" % (where.encode(), why.encode())) if why else (0, C.encode() + b"\n", b"")
        check((rc, out, err) == want, "no target, " + what, (rc, out, err))


def held(case):
    name, text, flag, sure = case
    with Box() as box:
        box.put("root.txt", text)
        rc, out, err = box.riso("flags")
        row = rows(out).get("ROOT", "")
        if sure == NOT:
            right = (rc, row) == (1, NOT + "  root.txt")
        else:
            right = rc == 0 and row.startswith(flag + "  root.txt") and (MAY in row) == (sure == MAY)
        check(right, "held: " + name, (rc, out, err))
        # On to the next command goes a sure one, or nothing.
        rc, out, err = box.riso("flags", "root")
        want = {SURE: (0, flag, ""), MAY: (1, "", "riso: ~/ctf/inkblot/root.txt may hold the flag, or not"),
                NOT: (1, "", "riso: ~/ctf/inkblot/root.txt is not a flag by its looks\n")}[sure]
        check((rc, out.decode().rstrip("\n")) == want[:2] and (err.decode().startswith(want[2]) if want[2] else not err), "alone: " + name, (rc, out, err))


def planted(case):
    name, files, user, root, status = case
    with Box() as box:
        for path, data in files.items():
            box.put(path, data)
        rc, out, err = box.riso("flags")
        got = rows(out)
        check((got.get("USER"), got.get("ROOT"), rc) == (user, root, status), "planted: " + name, (rc, out, err))
        check(b"FLAGS" in out and b"~/ctf/inkblot" in out, "the folder is named: " + name, out)


def whose():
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
        # Two that differ do not go on to the next command.
        box.put("loot/user.txt", (B, 60))
        rc, out, err = box.riso("flags", "user")
        check((rc, out, err) == (1, b"", b"riso: two flags in ~/ctf/inkblot: user.txt, and an older one in loot/user.txt\n"), "alone, with another one deeper", (rc, out, err))
        rc, out, err = box.riso("flags", "user", "loot", cwd=box.dir)
        check((rc, out, err) == (0, B.encode() + b"\n", b""), "alone, from the folder that is named", (rc, out, err))
        shutil.rmtree(box.dir + "/loot")
        # The folder of all the boxes shows no box's, nor does a link to it.
        apart = b"; the boxes are left out: riso flags BOX\n"
        for args, where in ((("..",), b"~/ctf"), (("~",), b"~")):
            rc, out, err = box.riso("flags", *args)
            check((rc, out, err) == (1, b"", b"riso: no user.txt or root.txt in " + where + apart), "the folder of all the boxes: %s" % args, (rc, out, err))
        os.symlink("..", os.path.join(box.dir, "up"))
        rc, out, err = box.riso("flags")
        check((rc, rows(out).get("USER"), rows(out).get("ROOT"), b"left out" in out) == (0, A + "  user.txt", "not yet", False), "a link to all the boxes", (rc, out, err))
        rc, out, err = box.riso("flags", "nothere")
        check(rc == 1 and not out and b"no box or folder nothere" in err, "an unknown box is an error", (rc, out, err))
        for args in (("user", "root"), ("root", "user"), ("inkblot", "user", "root")):
            rc, out, err = box.riso("flags", *args)
            check(rc == 1 and not out and b"one flag at a time" in err, "one flag or both: riso flags " + " ".join(args), (rc, out, err))
        if os.getuid() != 0:
            os.chmod(os.path.join(box.dir, "user.txt"), 0)
            rc, out, err = box.riso("flags")
            check(rc == 1 and rows(out).get("USER") == "not readable  user.txt", "unreadable is not missing", (rc, out, err))
            box.put("loot/user.txt", B)
            os.chmod(os.path.join(box.dir, "loot"), 0)
            os.remove(os.path.join(box.dir, "user.txt"))
            rc, out, err = box.riso("flags")
            check(rc == 1 and b"loot cannot be opened" in err, "a closed folder is named", (rc, out, err))
            os.chmod(os.path.join(box.dir, "loot"), 0o755)
            os.chmod(os.path.join(box.dir, "loot", "user.txt"), 0)
            box.put("user.txt", "admin\nguest\n")
            rc, out, err = box.riso("flags")
            check(rc == 1 and rows(out).get("USER") == "not readable  loot/user.txt", "one it may not read is named before one that is no flag", (rc, out, err))
            box.put("user.txt", A)
            rc, out, err = box.riso("flags")
            check(rc == 0 and rows(out).get("USER") == A + "  user.txt · loot/user.txt is not readable", "and after a flag it is named too", (rc, out, err))
            shutil.rmtree(os.path.join(box.dir, "loot"))
            os.remove(os.path.join(box.dir, "user.txt"))
        os.symlink(os.path.join(box.home, "ctf", "other", "content"), os.path.join(box.dir, "link"))
        rc, out, err = box.riso("flags", "user")
        check((rc, out) == (0, B.encode() + b"\n"), "a linked folder is looked in", (rc, out, err))
        rc, out, err = box.riso("flags", "user", "root")
        check(rc == 1 and not out, "two words are not one flag", (rc, out, err))


def links():
    # A link that cannot be followed is there, and is not "not yet".
    with Box() as box:
        box.put("closed/root.txt", B)
        os.symlink("/mnt/gone/user.txt", os.path.join(box.dir, "user.txt"))
        os.symlink("closed/root.txt", os.path.join(box.dir, "root.txt"))
        if os.getuid() != 0:
            os.chmod(os.path.join(box.dir, "closed"), 0)
            rc, out, err = box.riso("flags")
            check((rows(out).get("USER"), rows(out).get("ROOT")) ==
                  ("a link that leads nowhere  user.txt", "not readable (it links to closed/root.txt)  root.txt"), "links that cannot be followed", (rc, out, err))
            os.chmod(os.path.join(box.dir, "closed"), 0o755)
        os.remove(os.path.join(box.dir, "root.txt"))
        shutil.rmtree(os.path.join(box.dir, "closed"))
        os.symlink("ring", os.path.join(box.dir, "root.txt"))
        os.symlink("root.txt", os.path.join(box.dir, "ring"))
        rc, out, err = box.riso("flags", "root")
        check(rc == 1 and err == b"riso: ~/ctf/inkblot/root.txt is a link that leads nowhere\n", "a link in a ring", (rc, out, err))


def after():
    # What to run next: the user flag comes first, and nothing for a guess.
    for own, files, want in (("", {"user.txt": A, "root.txt": B}, "riso target own user"), ("OWN_USER=1720\n", {"user.txt": A, "root.txt": B}, "riso target own root"),
                             ("", {"root.txt": B}, "riso target own root"), ("", {"user.txt": "x HTB{a} y", "root.txt": B}, "riso target own root"),
                             ("", {"user.txt": "x HTB{a} y"}, None), ("OWN_USER=1720\nOWN_ROOT=6400\n", {"user.txt": A, "root.txt": B}, None),
                             ("", {"user.txt": (A, 60), "loot/user.txt": B}, None), ("", {"user.txt": (A, 60), "loot/user.txt": B, "root.txt": B}, "riso target own root")):
        with Box(own) as box:
            for path, data in files.items():
                box.put(path, data)
            rc, out, err = box.riso("flags")
            check(rows(out).get("next") == want, "next, with %s owned and %s" % (own.split(), sorted(files)), (rc, out, err))
            both = "loot/user.txt" not in files and "x HTB{a} y" not in files.values() and len(files) == 2
            check((b"both flags" in out) == both, "both flags, or not, with %s" % sorted(files), (rc, out, err))

    # The times are the target's, and stay off every other box.
    with Box("OWN_USER=1720\nOWN_ROOT=6400\n") as box:
        box.put("user.txt", A)
        box.put("../other/user.txt", B)
        box.put("../other/root.txt", B)
        for args, want in (((), {"BOX": "inkblot  HARD  Hack The Box", "USER": A + "  user.txt · owned in 12m", "ROOT": "not saved  owned in 1h 30m"}),
                           (("other",), {"BOX": "other", "USER": B + "  user.txt", "ROOT": B + "  root.txt"})):
            rc, out, err = box.riso("flags", *args)
            check((rc, rows(out)) == (0, want), "whose times, with %s" % (args,), (rc, out, err))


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
                rc, out, err = box.riso("flags", what)
                check((rc, out, err) == (0, flag.encode() + b"\n", b""), "box %d, %s flag" % (i, what), (flag, files, rc, out, err))
    each(one, boxes)


def several(i):
    """Some files of one name: the surest counts, then the newest, then the
    nearest. Alone goes only a flag that every sure file agrees on."""
    r = random.Random(1000 + i)
    what = r.choice(("user", "root"))
    files = {}
    for _ in range(r.randint(1, 5)):
        path = "/".join([r.choice("abc") for _ in range(r.randint(0, 3))] + [r.choice((what, what.upper())) + ".txt"])
        flag, old = r.choice((A, B, C)), r.choice((0, 0, 60, 120))
        files[path] = r.choice(((2, flag, old, flag), (2, flag, old, "well done\n%s\n" % flag), (1, flag, old, "it is %s, then" % flag),
                                (0, "", old, "admin\nguest\n"), (-1, "", old, " \n")))
    near = sorted(files, key=lambda path: (path.count("/"), path.encode()))
    best = max(near, key=lambda path: (max(files[path][0], 0), files[path][0] > 0 and -files[path][2]))
    looks, flag, old, _ = files[best]
    others = [path for path in near if looks == files[path][0] == 2 and files[path][1] != flag]
    with Box() as box:
        for path, (_, _, age, text) in files.items():
            box.put(path, (text, age))
        rc, out, err = box.riso("flags")
        row = rows(out).get(what.upper(), "")
        alone = box.riso("flags", what)
    if looks > 0:
        right = rc == 0 and row.startswith("%s  %s" % (flag, best))
        said = re.search(r" · (an older|another) one in (\S+)$", row)
        right = right and (said is not None and said[2] in others and (said[1] == "an older") == (files[said[2]][2] > old) if others else not said)
        right = right and (MAY in row) == (looks == 1)
    else:
        text = [path for path in near if files[path][0] == 0]
        right = (rc, row) == (1, "%s  %s" % ((NOT, text[0]) if text else ("empty", near[0])))
    check(right, "several files, %d" % i, (files, rc, out, err))
    sure = looks == 2 and not others
    check(alone[:2] == ((0, flag.encode() + b"\n") if sure else (1, b"")) and (alone[2] == b"") == sure
          and (b"two flags in ~/ctf/inkblot: " in alone[2]) == bool(others), "alone of several files, %d" % i, (files, alone))


def exact():
    # The part that fails is the last one to run.
    for part in (lambda: each(held, HELD), lambda: each(planted, PLANTED), lambda: each(loose, LOOSE), whose, links, after,
                 lambda: each(several, range(2 * int(os.environ.get("BOXES", "60")))), made):
        part()
        if faults:
            return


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
            # And a folder that is no box's, seen beside the target's.
            lab = os.path.join(os.fsencode(box.home), b"lab", called(r, 1))
            box.put(os.path.join(lab, b"user.txt"), A)
            here += [(lab, ()), (lab, ("user",)), (lab, ("root",))]
            before = snapshot(box.home)
            os.chmod(shut, 0)
            os.chmod(closed, 0)
            for where, args in here:
                rc, out, err = box.riso("flags", *args, cwd=where)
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
                rc, out, err = box.riso("flags", seconds=5, cwd=cwd)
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
    parts = {"exact": exact, "clean": clean, "ends": ends}
    chosen = [a for a in sys.argv[1:] if a in parts] or list(parts)
    for part in chosen:
        before = len(faults)
        parts[part]()
        print("%s  %s" % ("ok  " if len(faults) == before else "FAIL", part))
    sys.exit(1 if faults else 0)
