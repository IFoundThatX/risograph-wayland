#!/usr/bin/env python3
"""What the rollback of install.sh does to ~/.bashrc and its like.

    python3 verify/rollback.py

The block between Risograph's marks goes. Every other line stays as it was,
byte for byte, also when a mark was deleted by hand. The sed of install.sh runs
on made-up files in a temporary folder. Standard library only."""
import os, random, re, subprocess, sys, tempfile

INSTALL = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "install.sh")
BEGIN, END = b"# >>> risograph >>>", b"# <<< risograph <<<"
THEIRS = [b"alias ll='ls -l'", b"", b"  # >>> risograph >>>", b"# >>> risograph target >>>", b"# caf\xe9 in Latin-1", b"\\n \\1 &", b"export A=1 "]


def outside(lines):
    """The lines that are not Risograph's: all but its whole blocks."""
    keep, held = [], []
    for line in lines:
        if line == BEGIN:
            keep, held = keep + held, [line]
        elif held:
            held = [] if line == END else held + [line]
        else:
            keep.append(line)
    return keep + held


def main():
    with open(INSTALL) as f:
        found = re.search(r"LC_ALL=C (sed -i --follow-symlinks) '(/\^# >>> risograph >>>\$/.*?)' \"\$f\"", f.read(), re.S)
    if not found:
        sys.exit("FAIL  no sed in install.sh takes the block out")
    r, bad, n = random.Random(4), 0, int(os.environ.get("FILES", "400"))
    with tempfile.TemporaryDirectory(prefix="rollback.") as home:
        path = os.path.join(home, "bashrc")
        for i in range(n):
            lines = [r.choice(THEIRS) for _ in range(r.randint(0, 6))]
            for _ in range(r.randint(0, 2)):            # whole blocks, and marks on their own
                at = r.randint(0, len(lines))
                lines[at:at] = r.choice(([BEGIN, b". prompt.sh", END], [BEGIN, b". prompt.sh"], [b". prompt.sh", END], [END, BEGIN], [BEGIN, END]))
            text = b"\n".join(lines) + (b"\n" if lines and r.random() < .7 else b"")
            lines = text.split(b"\n")
            last = lines.pop()                           # what follows the last newline
            want = outside(lines + ([last] if last else []))
            with open(path, "wb") as f:
                f.write(text)
            subprocess.run([*found[1].split(), found[2], path], check=True, env={**os.environ, "LC_ALL": "C"})
            with open(path, "rb") as f:
                got = f.read()
            if (got[:-1] if got.endswith(b"\n") else got).split(b"\n") != (want or [b""]):
                bad += 1
                print("FAIL  file %d\n      was:  %r\n      got:  %r" % (i, text, got))
    print("%s  %d made-up shell files" % ("FAIL" if bad else "ok  ", n))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
