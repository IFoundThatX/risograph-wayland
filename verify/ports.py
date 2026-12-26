#!/usr/bin/env python3
"""What extractPorts promises, tried on scans made up for it.

    python3 verify/ports.py

Every open port of the scan is listed once, under its host and protocol, lowest
first, and the nmap lines to run next hold those ports and hosts and no others;
a scan without an open port ends with status 1. PORTS_SH names the shell that
runs it; sh is the default. No clipboard is touched. Standard library only."""
import os, random, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

TOOL = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "bin", "extractPorts")
PROTOCOLS = ("tcp", "udp", "sctp")
LETTER, SCAN = dict(zip(PROTOCOLS, "TUS")), dict(zip(PROTOCOLS, "SUY"))
faults = []


def grepable(scan):
    """nmap -oG: a line per host, its ports in one field."""
    yield "# Nmap 7.95 scan initiated as: nmap -oG allPorts"
    for host, ports in scan:
        yield "Host: %s ()\tStatus: Up" % host
        items = ", ".join("%d/%s/%s//%s///" % (n, state, proto, "http") for n, proto, state in ports)
        yield "Host: %s ()\tPorts: %s\tIgnored State: closed (65000)" % (host, items)
    yield "# Nmap done"


def normal(scan):
    """nmap -oN: a heading per host, a line per port."""
    for i, (host, ports) in enumerate(scan):
        yield "Nmap scan report for %s" % (host if i % 2 else "box%d.htb (%s)" % (i, host))
        yield "Host is up (0.05s latency).\nPORT      STATE SERVICE VERSION"
        for n, proto, state in ports:
            yield "%-9s %s http 22/tcp open ssh" % ("%d/%s" % (n, proto), state)
        yield "|_http-title: 8080/tcp open\n"


def spec(found):
    """A list as nmap -p takes it: 22,80 for one protocol, T:22,U:161 for more."""
    sets = [(p, sorted({n for n, proto in found if proto == p})) for p in PROTOCOLS]
    sets = [(p, ns) for p, ns in sets if ns]
    return ",".join((LETTER[p] + ":" if len(sets) > 1 else "") + ",".join(map(str, ns)) for p, ns in sets)


def types(found):
    kinds = {proto for _n, proto in found}
    return "" if kinds <= {"tcp"} else "-s" + "".join(SCAN[p] for p in PROTOCOLS if p in kinds) + " "


def expected(scan):
    """The lines under the stamp, without their colours and notes."""
    found = {}
    for host, ports in scan:
        for n, proto, state in ports:
            if state.startswith("open"):
                found.setdefault(host, {}).setdefault((n, proto), state)
    rows, every = [], {k for ports in found.values() for k in ports}
    for host, ports in found.items():
        rows.append("HOST " + host)
        for p in PROTOCOLS:
            mine = {n: s for (n, proto), s in ports.items() if proto == p}
            if mine:
                full = sum(s == "open" for s in mine.values())
                note = ", ".join(t for t in ("%d open" % full if full else "", "%d open|filtered" % (len(mine) - full) if len(mine) > full else "") if t)
                rows.append("%s %s  %s" % (p.upper() if types(every) else "PORTS", ",".join(map(str, sorted(mine))), note))
    if len(found) > 1:
        rows.append("ALL %s  %d ports, %d hosts" % (spec(every), len(every), len(found)))
    label = "next "
    families = sorted({":" in h for h in found}, key=[":" in h for h in found].index)
    for six in families:
        hosts = [h for h in found if (":" in h) == six]
        those = {k for h in hosts for k in found[h]}
        rows.append("%snmap %s%s-sCV -p%s -oN OUT%s %s" % (label, "-6 " if six else "", types(those), spec(those), "6" if six and len(families) > 1 else "", " ".join(hosts)))
        label = ""
    return rows


def one(seed):
    r = random.Random(seed)
    hosts = r.sample(["10.10.11.42", "10.10.11.7", "192.168.1.5", "dead:beef::1", "fe80::2"], r.randint(1, 3))
    protocols = r.choice((("tcp",), ("tcp",), ("tcp", "udp"), ("udp",), PROTOCOLS))
    states = ["open"] * 4 + ["open|filtered", "closed", "filtered"]
    scan = []
    for h in hosts:
        keys = sorted({(r.choice((22, 80, 443, 8080, 1, 65535, r.randint(1, 65535))), r.choice(protocols)) for _ in range(r.randint(0, 9))}, key=lambda _: r.random())
        scan.append((h, [(n, p, r.choice(states)) for n, p in keys]))
    # A port listed twice, and a host: nmap --append-output puts scans together.
    if r.random() < .3:
        for h, ports in scan:
            ports.extend((n, p, r.choice(states)) for n, p, _state in r.sample(ports, min(2, len(ports))))
        scan.append(r.choice(scan))
    text = "\n".join(r.choice((grepable, normal))(scan)) + "\n"
    text = text.replace("\n", "\r\n") if r.random() < .1 else text
    with tempfile.TemporaryDirectory(prefix="ports.") as home:
        os.mkdir(home + "/nmap")
        with open(home + "/nmap/allPorts", "w", newline="") as f:
            f.write(text)
        env = {"HOME": home, "PATH": "/usr/bin:/bin", "LANG": "C.UTF-8", "TERM": "xterm"}
        p = subprocess.run([os.environ.get("PORTS_SH", "sh"), TOOL, "nmap/allPorts"], cwd=home, env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=20)
    want = expected(scan)
    if not any(row.startswith("HOST") for row in want):
        good = p.returncode == 1 and not p.stdout and "no open ports in nmap/allPorts" in p.stderr
        got = (p.returncode, p.stdout, p.stderr)
    else:
        got = [re.sub("^(HOST|PORTS|TCP|UDP|SCTP|ALL|next) +", r"\1 ", line[3:].lstrip()) for line in p.stdout.splitlines()
               if line.startswith("   ") and not line.startswith(("   !", "   EXTRACT PORTS "))]
        got = [re.sub(r"-oN \S*?(6?) ", r"-oN OUT\1 ", line) if "-oN" in line else line for line in got]
        good = p.returncode == 0 and got == want
    if not good:
        faults.append(seed)
        print("FAIL  scan %d\n      want: %r\n      got:  %r\n      %r" % (seed, want, got, text))


if __name__ == "__main__":
    n = int(os.environ.get("SCANS", "300"))
    with ThreadPoolExecutor(8) as pool:
        list(pool.map(one, range(n)))
    print("%s  %d made-up scans" % ("FAIL" if faults else "ok  ", n))
    sys.exit(1 if faults else 0)
