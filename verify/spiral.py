#!/usr/bin/env python3
"""What bin/riso-spiral promises, with real windows in a sway of their own.

    python3 verify/spiral.py [PART...] [-v]

  opens   a new window takes half of the one you are on, beside it when that
          one is wider than high, else under it; no other window changes, and
          each is drawn once, at its place (six screens, two at once, then
          random walks, with several windows almost at once, too)
  rest    after any walk of keys and drags, one at a time or in a rush, no
          split holds one window, unless you made it and it waits for its
          second, no split has the focus unless you picked it, and one window
          at most has the mark: the one that the next would go to
  waits   behind a floating window, in tabs, under the launcher or the lock,
          behind a fullscreen window and on another workspace: each opens
          where it should, and none is pulled over
  keys    a walk of keys and drags leaves the windows where a sway without
          riso-spiral has them, with the same splits made by hand before each
          opening
  holds   after each step of a walk a change of theme and new titles in all
          windows move nothing, and the focus stays where it is
  lives   riso session brings a killed riso-spiral back, has one at a time,
          and leaves none when sway has ended

It needs sway and nothing else: each run starts one of its own without a
screen, in a temporary folder. The windows, the panel, the lock, the keyboard
and the mouse are this file's own. Standard library only.

It stops at the third run that goes wrong; with -v it goes on, and says how
long it took.

In the environment: WALKS and STEPS (how many walks, how many steps in each),
FROM (the first walk's number: the same number is the same walk), JOBS (how
many at once), TRACE=1 (print what there is after each step), HELPER=FILE
(another riso-spiral; HELPER= for none, and then nearly all must fail)."""
import ctypes, glob, json, os, random, resource, select, shutil, signal, socket, struct, subprocess, sys, tempfile
import threading, time, traceback
from concurrent.futures import ProcessPoolExecutor

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HELPER = os.environ.get("HELPER", os.path.join(REPO, "bin", "riso-spiral"))
SCREENS = [(1280, 720), (1280, 800), (1366, 768), (1920, 1080), (2560, 1440), (1080, 1920)]
GAP, PATIENCE = 16, 5.0
WALKS, STEPS = int(os.environ.get("WALKS", "24")), int(os.environ.get("STEPS", "40"))
FROM = int(os.environ.get("FROM", "1"))
JOBS = int(os.environ.get("JOBS", str(max(2, min(8, (os.cpu_count() or 2) // 2)))))
SHORT = {"splith": "H", "splitv": "V", "tabbed": "T", "stacked": "S"}
BELOW, BESIDE = "_spiral_below", "_spiral_beside"


LIBC = ctypes.CDLL(None)


def not_alone():
    """For a process of ours: when the check is killed it ends too."""
    LIBC.prctl(1, signal.SIGTERM)       # PR_SET_PDEATHSIG


class Wrong(Exception):
    """A promise that does not hold."""


# ── Windows, by Wayland's own protocol ─────────────────────────────────────
def string(text):
    data = text.encode() + b"\0"
    return struct.pack("=I", len(data)) + data + b"\0" * (-len(data) % 4)


class Window:
    def __init__(self, name):
        self.name, self.sizes, self.scale, self.open = name, [], None, True


class Client:
    """Opens windows and panels, locks the screen, presses keys, drags. Every
    size that sway asks of a window is written down in its `sizes`."""

    def __init__(self, path):
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.connect(path)
        self.lock, self.next, self.kind, self.globals = threading.RLock(), 2, {1: ("display", None)}, {}
        self.registry = registry = self.new("registry")
        self.send(1, 1, registry)
        self.sync()
        self.mouse = None
        self.compositor, self.shm, self.base, self.seat, self.layers, self.locker, self.output, self.scaler, keyboards = (
            self.bind(registry, name, version) for name, version in (
                ("wl_compositor", 4), ("wl_shm", 1), ("xdg_wm_base", 1), ("wl_seat", 1),
                ("zwlr_layer_shell_v1", 1), ("ext_session_lock_manager_v1", 1), ("wl_output", 1),
                ("wp_viewporter", 1), ("zwp_virtual_keyboard_manager_v1", 1)))
        # One pixel for all of them, and a keyboard with the usual keys.
        self.pixel, self.board = self.picture(1, 1), self.new("board")
        self.send(keyboards, 0, self.seat, self.board)
        with tempfile.TemporaryFile() as file:
            keymap = (b'xkb_keymap { xkb_keycodes { include "evdev" }; xkb_types { include "complete" }; '
                      b'xkb_compat { include "complete" }; xkb_symbols { include "pc+us+inet(evdev)" }; };\0')
            file.write(keymap)
            file.flush()
            self.send(self.board, 0, 1, len(keymap), fd=file.fileno())
        threading.Thread(target=self.listen, daemon=True).start()

    def new(self, kind, what=None):
        self.kind[self.next] = (kind, what)
        self.next += 1
        return self.next - 1

    def bind(self, registry, name, version):
        number = self.globals[name]
        key = self.new(name)
        self.send(registry, 0, number, name, version, key)
        return key

    def send(self, to, code, *words, fd=None):
        body = b"".join(string(word) if isinstance(word, str) else struct.pack("=I", word & 0xffffffff) for word in words)
        data = struct.pack("=II", to, (len(body) + 8) << 16 | code) + body
        with self.lock:
            if fd is None:
                self.sock.sendall(data)
            else:
                socket.send_fds(self.sock, [data], [fd])

    def read(self):
        data = b""
        while True:
            while len(data) >= 8:
                who, word = struct.unpack("=II", data[:8])
                if len(data) < word >> 16:
                    break
                self.event(who, word & 0xffff, data[8:word >> 16])
                data = data[word >> 16:]
            if not data:
                yield
            part = self.sock.recv(65536)
            if not part:
                return
            data += part

    def sync(self):
        done = self.new("sync")
        self.send(1, 0, done)
        for _ in self.reading():
            if self.kind[done] is None:
                return

    def reading(self):
        self.reader = getattr(self, "reader", None) or self.read()
        return self.reader

    def listen(self):
        try:
            for _ in self.reading():
                pass
        except OSError:
            pass

    def event(self, who, code, body):
        kind, what = self.kind.get(who) or (None, None)
        words = struct.unpack("=%dI" % (len(body) // 4), body[:len(body) // 4 * 4])
        if kind == "display" and code == 0:
            print("wayland error:", body[8:], file=sys.stderr)
        elif kind == "registry" and code == 0:
            self.globals[body[8:8 + words[1] - 1].decode()] = words[0]
        elif kind == "sync":
            self.kind[who] = None
        elif kind == "xdg_wm_base":
            self.send(who, 3, words[0])
        elif kind == "surface role" and code == 0:                  # sway wants the window drawn anew
            surface, window = what
            with self.lock:
                if window.open:
                    self.send(who, 4, words[0])
                    self.draw(surface, window)
        elif kind == "window" and code == 0:
            if words[0] and words[1] and (not what[0].sizes or what[0].sizes[-1] != words[:2]):
                what[0].sizes.append(words[:2])
        elif kind == "window" and code == 1:
            self.close(what)
        elif kind == "panel" and code == 0:
            surface, window = what
            window.sizes = [words[1:]]
            self.send(who, 6, words[0])
            self.draw(surface, window)
        elif kind == "lock surface" and code == 0:
            with self.lock:
                if self.kind[who]:                                  # not taken off meanwhile
                    self.send(who, 1, words[0])
                    self.send(what, 1, self.picture(*words[1:]), 0, 0)
                    self.send(what, 6)
        elif kind == "lock" and code == 0:
            self.locked = True

    def picture(self, width, height):
        pool, buffer = self.new("pool"), self.new("buffer")
        with tempfile.TemporaryFile() as file:
            file.truncate(width * height * 4)
            self.send(self.shm, 0, pool, width * height * 4, fd=file.fileno())
        self.send(pool, 0, buffer, 0, width, height, width * 4, 0)
        return buffer

    def draw(self, surface, window):
        """The one pixel, as large as the window."""
        if not window.scale:
            window.scale = self.new("scale")
            self.send(self.scaler, 1, window.scale, surface)
            self.send(surface, 1, self.pixel, 0, 0)
        self.send(window.scale, 2, *(window.sizes[-1] if window.sizes else (300, 200)))
        self.send(surface, 6)

    def window(self, name, full=False, fixed=False):
        """`full`: it asks to fill the screen. `fixed`: its size cannot be
        changed, as with a dialog. sway lets that one float."""
        window = Window(name)
        with self.lock:
            surface = self.new("surface")
            role = self.new("surface role", (surface, window))
            top = self.new("window")
            window.parts = (window, top, role, surface)
            self.kind[top] = ("window", window.parts)
            self.send(self.compositor, 0, surface)
            self.send(self.base, 2, role, surface)
            self.send(role, 1, top)
            self.send(top, 2, name)
            self.send(top, 3, name)
            if full:
                self.send(top, 11, 0)
            if fixed:
                self.send(top, 7, 300, 200)
                self.send(top, 8, 300, 200)
            self.send(surface, 6)
        return window

    def title(self, window, text):
        self.send(window.parts[1], 2, text)

    def close(self, parts):
        with self.lock:
            window, top, role, surface = parts
            if window.open:
                window.open = False
                for part in filter(None, (window.scale, top, role, surface)):
                    self.send(part, 0)

    def panel(self):
        """Something that has the keyboard for itself, as the launcher."""
        window = Window("panel")
        with self.lock:
            surface = self.new("surface")
            role = self.new("panel", (surface, window))
            window.parts = (role, surface)
            self.send(self.compositor, 0, surface)
            self.send(self.layers, 0, role, surface, 0, 3, "panel")
            self.send(role, 0, 20, 20)
            self.send(role, 1, 1)
            self.send(role, 4, 1)
            self.send(surface, 6)
        return window

    def close_panel(self, window):
        with self.lock:
            self.send(window.scale, 0)
            self.send(window.parts[0], 7)
            self.send(window.parts[1], 0)

    def lock_screen(self):
        self.locked = False
        with self.lock:
            lock, surface = self.new("lock"), self.new("surface")
            self.send(self.locker, 1, lock)
            self.send(self.compositor, 0, surface)
            role = self.new("lock surface", surface)
            self.send(lock, 1, role, surface, self.output)
            self.lock_parts = (lock, role, surface)

    def unlock_screen(self):
        with self.lock:
            lock, role, surface = self.lock_parts
            self.kind[role] = None
            self.send(lock, 2)
            self.send(role, 0)
            self.send(surface, 0)

    KEYS = dict(zip("1234567890", range(2, 12))) | {
        "minus": 12, "tab": 15, "w": 17, "e": 18, "r": 19, "a": 30, "s": 31, "f": 33, "h": 35, "j": 36, "k": 37, "l": 38, "c": 46, "v": 47, "b": 48, "space": 57}

    def drag(self, start, end, screen, button="left", held=True):
        """A mouse button pressed at one place and let go at another, with
        SUPER held or not. The mouse is there from the first time on."""
        button = {"left": 0x110, "right": 0x111}[button]
        with self.lock:
            if not self.mouse:
                mice = self.bind(self.registry, "zwlr_virtual_pointer_manager_v1", 1)
                self.mouse = self.new("mouse")
                self.send(mice, 0, self.seat, self.mouse)
            self.send(self.board, 2, 0x40 * held, 0, 0, 0)
            for part in range(9):
                self.send(self.mouse, 1, part, *(a + (b - a) * part // 8 for a, b in zip(start, end)), *screen)
                self.send(self.mouse, 4)
                if part in (0, 8):
                    self.send(self.mouse, 2, part, button, part == 0)
                    self.send(self.mouse, 4)
            self.send(self.board, 2, 0, 0, 0, 0)

    def press(self, keys):
        """press("super shift 2")"""
        *mods, key = keys.split()
        mask = sum({"super": 0x40, "shift": 1, "ctrl": 4}[mod] for mod in mods)
        with self.lock:
            self.send(self.board, 2, mask, 0, 0, 0)
            self.send(self.board, 1, 0, self.KEYS[key], 1)
            self.send(self.board, 1, 1, self.KEYS[key], 0)
            self.send(self.board, 2, 0, 0, 0, 0)


# ── sway ───────────────────────────────────────────────────────────────────
class Ipc:
    def __init__(self, path):
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.connect(path)

    def take(self, size):
        data = b""
        while len(data) < size:
            part = self.sock.recv(size - len(data))
            if not part:
                raise EOFError
            data += part
        return data

    def receive(self):
        _, size, kind = struct.unpack("=6sII", self.take(14))
        return kind & 0xff, json.loads(self.take(size).decode("utf-8", "replace"))

    def ask(self, kind, text=""):
        self.sock.sendall(struct.pack("=6sII", b"i3-ipc", len(text.encode()), kind) + text.encode())
        return self.receive()[1]


def leaves(node):
    if node["nodes"]:
        return [leaf for kid in node["nodes"] for leaf in leaves(kid)]
    return [node] if node["type"] == "con" else []


def every(node):
    yield node
    for kid in node["nodes"] + node["floating_nodes"]:
        yield from every(kid)


def key(node):
    """A window by its name, a split by its number."""
    return node.get("app_id") or node["id"]


def names(tree):
    """All windows, wherever they are."""
    return {node["app_id"] for node in every(tree) if node.get("app_id")}


def spaces(tree):
    return {space["name"]: space for output in tree["nodes"] if output["name"][:2] != "__" for space in output["nodes"]}


def box(node):
    """x, y, width and height, with the title bar."""
    rect, title = node["rect"], node["deco_rect"]["height"]
    return rect["x"], rect["y"] - title, rect["width"], rect["height"] + title


def text(node):
    marks = "".join("~" + mark for mark in node.get("marks", []))
    star = "*" * node["focused"] + "!" * (node["type"] != "workspace" and node.get("fullscreen_mode", 0))
    if node["type"] in ("con", "floating_con") and not node["nodes"]:
        return (node["app_id"] or "?") + star + marks
    floating = "".join(" +" + text(kid) for kid in node["floating_nodes"])
    return SHORT.get(node["layout"], "?") + star + marks + "(" + " ".join(text(kid) for kid in node["nodes"]) + ")" + floating


def show(tree):
    return "   ".join(f"{name}: {text(space)}" for name, space in spaces(tree).items())


def near(one, other, by=2):
    return all(abs(a - b) <= by for a, b in zip(one, other))


def way(room):
    return "h" if room[2] > room[3] else "v"


def drags(r, shown):
    """A drag at random: how, which window, onto which, and where in it (parts
    of 160: near its edges, or in the middle)."""
    return (r.choice(("move", "move", "title", "size")), r.choice(shown), r.choice(shown),
            r.choice(((6, 80), (154, 80), (80, 8), (80, 152), (80, 80), (r.randrange(160), r.randrange(160)))))


def moments(r, count):
    """Pauses between things that come almost at once: riso-spiral is then in
    the middle of what the one before asked of it."""
    return [r.choice((0, 0, r.random() * .006)) for _ in range(count)]


def halves(room, direction):
    """The gap between them is less where sway would make one narrower than
    100 or lower than 60."""
    x, y, width, height = room
    if direction == "h":
        gap = min(GAP, max(0, width - 200))
        first = round((width - gap) / 2)
        return (x, y, first, height), (x + first + gap, y, width - first - gap, height)
    gap = min(GAP, max(0, height - 120))
    first = round((height - gap) / 2)
    return (x, y, width, first), (x, y + first + gap, width, height - first - gap)


class Desk:
    """A sway with Risograph's own windows rules and keys, on a screen that
    nobody sees, riso-spiral beside it, and windows in it."""

    def __init__(self, size=(1280, 800), helper=HELPER, native=False):
        self.dir = tempfile.mkdtemp(prefix="spiral.")
        self.env = {"PATH": os.environ["PATH"], "HOME": self.dir, "XDG_RUNTIME_DIR": self.dir, "LANG": "C.UTF-8",
                    "XDG_CONFIG_HOME": self.dir + "/config", "XDG_DATA_HOME": self.dir + "/data",
                    "XDG_STATE_HOME": self.dir + "/state", "XDG_CACHE_HOME": self.dir + "/cache",
                    "WLR_BACKENDS": "headless", "WLR_LIBINPUT_NO_DEVICES": "1", "WLR_RENDERER": "pixman",
                    "PYTHONDONTWRITEBYTECODE": "1"}
        with open(REPO + "/sway/base.conf") as base, open(REPO + "/sway/keys.conf") as keys:
            config = [line for line in base.read().split("\n") if not line.startswith(("exec ", "xwayland "))]
            config += keys.read().split("\n")
        if native:      # the same three keys, as sway has them
            config = [line.replace("nop riso windows tabbed", "layout tabbed").replace("nop riso windows stacked", "layout stacking")
                      .replace("nop riso windows split", "layout toggle split") for line in config]
        with open(self.dir + "/sway.conf", "w") as file:
            file.write("\n".join(config + ["xwayland disable", "output HEADLESS-1 resolution %dx%d" % size]) + "\n")
        self.log = open(self.dir + "/log", "w")
        # It logs when it waited in vain for a window, and waits a second
        # instead of 0.2: this check's own windows may be slow on a busy machine.
        self.sway = subprocess.Popen(["sway", "-d", "-Dtxn-timings", "-Dtxn-timeout=1000", "-c", self.dir + "/sway.conf"],
                                     env=self.env, stdout=self.log, stderr=self.log, stdin=subprocess.DEVNULL,
                                     start_new_session=True, preexec_fn=not_alone)
        # If it crashes that is for this check to say, not for the desktop it runs on.
        resource.prlimit(self.sway.pid, resource.RLIMIT_CORE, (1, 1))
        try:
            path = self.until(lambda: glob.glob(self.dir + "/sway-ipc.*.sock"), "sway starts", 10)[0]
            screen = self.until(lambda: [name for name in glob.glob(self.dir + "/wayland-*") if name[-5:] != ".lock"], "sway has a screen")[0]
            self.env |= {"SWAYSOCK": path, "WAYLAND_DISPLAY": screen}
            self.ipc, self.events = Ipc(path), Ipc(path)
            self.events.ask(2, '["window"]')
            self.until(lambda: spaces(self.tree()), "sway has a workspace")
            self.client = Client(screen)
            self.windows, self.seen, self.came, self.count = {}, [], [], 0
            self.hand = {}          # split by hand, and alone in it: a window and the way of its split
            self.floated, self.stray = set(), set()     # floated once; and was there at a reload since
            self.helper, self.pid_file = None, self.dir + "/pid"
            if helper:
                self.start_helper(helper)
        except BaseException:
            self.close()
            raise

    def start_helper(self, helper=HELPER):
        self.helper = subprocess.Popen([sys.executable, helper, self.pid_file], env=self.env, stdout=self.log,
                                       stderr=self.log, stdin=subprocess.DEVNULL)
        # Two windows show when it is up: the second one gets the mark.
        two = [self.new() for _ in range(2)]
        self.until(lambda: len(self.boxes()) >= 2, "two windows open")
        self.until(lambda: any(node.get("marks") for node in every(self.tree())), "riso-spiral starts", 10)
        for window in two:
            self.command(f'[app_id="^{window.name}$"] kill')
            self.until(lambda: window.name not in self.boxes(), "they close")
        self.read_events()
        self.windows, self.seen, self.came, self.count = {}, [], [], 0

    def close(self):
        for process in (getattr(self, "helper", None), self.sway):
            if process and process.poll() is None:
                process.terminate()
                try:
                    process.wait(3)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()
        self.log.close()
        shutil.rmtree(self.dir, ignore_errors=True)

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.close()

    def until(self, what, name, seconds=PATIENCE):
        end = time.monotonic() + seconds
        while True:
            found = what()
            if found:
                return found
            if self.sway.poll():
                raise Wrong(f"sway crashed, status {self.sway.returncode}")
            if time.monotonic() > end:
                raise Wrong(f"not after {seconds:g} s: {name}")
            time.sleep(0.003)

    # ── What is there ──
    def command(self, line):
        return self.ipc.ask(0, line)

    def tree(self):
        return self.ipc.ask(4)

    def boxes(self, tree=None):
        return {leaf["app_id"]: box(leaf) for space in spaces(tree or self.tree()).values() for leaf in leaves(space)}

    def read_events(self):
        """Who opened, and who had the focus, in their order."""
        while select.select([self.events.sock], [], [], 0)[0]:
            _, event = self.events.receive()
            name = (event.get("container") or {}).get("app_id")
            if event["change"] == "new":
                self.came.append(name)
            elif event["change"] == "focus":
                self.seen = [name] + [other for other in self.seen if other != name]

    def last(self, space, but=()):
        """The tiled window you were on last on a workspace."""
        names = [leaf["app_id"] for leaf in leaves(space) if leaf["app_id"] not in but]
        return next((name for name in self.seen if name in names), names[-1] if names else None)

    def at(self, tree):
        """The workspace you are on, and the node with the focus. Under a
        panel sway says neither: it is the last one there was."""
        for space in spaces(tree).values():
            for node in every(space):
                if node["focused"]:
                    return space, node
        return next(((space, node) for space in spaces(tree).values() for node in every(space)
                     if self.seen and node.get("app_id") == self.seen[0]), (None, None))

    def unrest(self, tree):
        """What is not as it must be once all is done. What lies behind a
        fullscreen window waits. And while a window is tiled that floated and
        saw a reload, there may be no mark: a change of its title would pull
        it over there. In a square either side will do: at a reload sway makes
        the title bars a pixel higher, and tells nobody."""
        found, parent = [], {}
        for space in spaces(tree).values():
            covered = any(node["fullscreen_mode"] for node in every(space) if node is not space)
            floating = [node for group in space["floating_nodes"] for node in every(group)]
            for node in every(space):
                for kid in node["nodes"]:
                    parent[kid["id"]] = node
                if (node["type"] == "con" and node["layout"] in ("splith", "splitv") and len(node["nodes"]) == 1
                        and node not in floating):
                    if key(node["nodes"][0]) not in self.hand and not covered:
                        found.append("a split holds one window")
        marks = {mark: node for node in every(tree) for mark in node.get("marks", []) if mark.startswith("_")}
        space, node = self.at(tree)
        want = [{}]
        last = next((name for name in self.seen if name in names(tree)), None)
        if space and node is not space and node["nodes"] and last and last not in names(node):
            found.append("a split has the focus, and no window")
        if space and node is not space and (node["type"] == "floating_con" or node in leaves(space)):
            if node["type"] == "floating_con":
                node = next((leaf for leaf in leaves(space) if leaf["app_id"] == self.last(space)), None)
            up = node and parent[node["id"]]
            if (node and up["layout"] in ("splith", "splitv") and len(up["nodes"]) > 1
                    and not any(other["fullscreen_mode"] for other in every(space) if other is not space)):
                _, _, width, height = box(node)
                want = [{mark: node["app_id"]} for mark, over in ((BESIDE, width - height), (BELOW, height - width)) if over > -8]
        have = {mark: node.get("app_id") for mark, node in marks.items()}
        if have not in want and (have or not self.stray & self.boxes(tree).keys()):
            found.append(f"marks {have or 'none'}, not {want[0] or 'none'}")
        return found

    def naps(self):
        """How often riso-spiral has gone to sleep, None while it is awake. A
        word from sway wakes it, however long it then waits for its turn: if
        this stays the same while sway answers us, it has nothing left to do."""
        if not self.helper:
            return 0
        try:
            with open(self.pid_file) as file, open(f"/proc/{int(file.read())}/status") as status:
                told = dict(line.split(":", 1) for line in status)
        except (OSError, ValueError):
            return None                 # it is only just starting
        return int(told["voluntary_ctxt_switches"]) if told["State"].strip()[0] == "S" else None

    def rest(self):
        """The tree once riso-spiral has done what there was to do: three
        looks in a row find the same, and it slept all the while."""
        end, calm, looks = time.monotonic() + PATIENCE, None, 0
        while True:
            tree = self.tree()
            naps = self.naps()
            self.read_events()
            self.floated |= {node["app_id"] for node in every(tree) if node["type"] == "floating_con" and node.get("app_id")}
            left = self.unrest(tree) if self.helper else []
            looks = looks + 1 if calm == (tree, naps) else 0
            if not left and naps is not None and looks == 2:
                alone = {key(node["nodes"][0]) for node in every(tree) if len(node["nodes"]) == 1}
                self.hand = {name: way for name, way in self.hand.items() if name in alone}
                return tree
            calm = tree, naps
            if time.monotonic() > end:
                raise Wrong(f"not at rest after {PATIENCE:g} s: {'; '.join(left) or 'it goes on'}\n      {show(tree)}")
            time.sleep(0.002)

    # ── What you do ──
    def new(self, name=None, **how):
        if not name:
            self.count += 1
            name = f"w{self.count}"
        window = self.windows[name] = self.client.window(name, **how)
        return window

    def there(self, these):
        """All of these are open, and no other is."""
        self.until(lambda: names(self.tree()) == these, f"open: {sorted(these)}")

    def press(self, *keys):
        for key in keys:
            if key == "super shift c":
                self.stray |= self.floated & self.windows.keys()
            self.client.press(key)
            # A round trip: sway has had the key.
            self.client_sync()

    def drag(self, way, one, other, at):
        """One window dragged onto another: to its left, right, upper or lower
        edge, or its middle, with SUPER or by the title bar; or its size
        changed with SUPER and the right button. `at` is where in it. sway
        tells nobody of it: riso-spiral sees it at the next key."""
        tree = self.tree()
        output = next(output for output in tree["nodes"] if output["name"] == "HEADLESS-1")
        boxes = self.boxes(tree)
        (x, y, width, height), (left, top, across, down) = boxes[one], boxes[other]
        start = (x + width // 2, y + (12 if way == "title" else height // 2 + 12))
        end = (start[0] + at[0] - 80, start[1] + at[1] - 80) if way == "size" else (
            left + across * at[0] // 160, top + down * at[1] // 160)
        screen = output["rect"]["width"], output["rect"]["height"]
        end = tuple(min(max(1, part), size - 2) for part, size in zip(end, screen))
        self.client.drag(start, end, screen, "right" if way == "size" else "left", way != "title")
        self.press("super r", "super r")

    def client_sync(self):
        with self.client.lock:
            done = self.client.new("sync")
            self.client.send(1, 0, done)
        self.until(lambda: self.client.kind[done] is None, "sway answers")

    def focus(self, name):
        self.command(f'[app_id="^{name}$"] focus')

    def waited(self):
        """How often sway waited in vain for a window that had to draw itself
        anew: nothing new is shown in the meantime."""
        time.sleep(1.1)
        with open(self.dir + "/log", errors="replace") as file:
            return file.read().count(" timed out (")

    def drawn(self):
        """The sizes each window was asked to take, once it has them all."""
        def told():
            for leaf in every(self.tree()):
                if leaf.get("app_id") and leaf["visible"]:
                    room, sizes = leaf["window_rect"], self.windows[leaf["app_id"]].sizes
                    if not sizes or sizes[-1] != (room["width"], room["height"]):
                        return False
            return True
        self.client_sync()
        self.until(told, "every window has the size it is shown at")
        return {name: list(window.sizes) for name, window in self.windows.items()}


# ── What it must come to ───────────────────────────────────────────────────
class Model:
    """The windows of each workspace as halves of halves: a window, or
    [way, first, second], or ["tabbed" or "stacked", window...]."""

    def __init__(self):
        self.spaces, self.floating = {}, {}

    def names(self, node):
        if node is None:
            return []
        return [node] if isinstance(node, str) else [name for kid in node[1:] for name in self.names(kid)]

    def home(self, name):
        for places in (self.spaces, self.floating):
            for space, node in places.items():
                if name in (node if places is self.floating else self.names(node)):
                    return space

    def rooms(self, node, room):
        if node is None:
            return {}
        if isinstance(node, str):
            return {node: room}
        first, second = halves(room, node[0])
        return self.rooms(node[1], first) | self.rooms(node[2], second)

    def change(self, node, name, by):
        """The node with one window in it changed by a function."""
        if node == name:
            return by(node)
        if node is None or isinstance(node, str):
            return node
        if node[0] in ("tabbed", "stacked"):
            kids = [kid for kid in node[1:] for kid in ([kid] if kid != name else by(kid, node))]
            return [node[0], *kids] if kids else None
        first, second = (self.change(kid, name, by) for kid in node[1:])
        return first if second is None else second if first is None else [node[0], first, second]

    def open(self, space, name, last, room, direction=None):
        node = self.spaces.get(space)
        if node is None:
            self.spaces[space] = name
        elif not isinstance(node, str) and node[0] in ("tabbed", "stacked"):
            self.spaces[space] = self.change(node, last, lambda window, _: [window, name])
        else:
            direction = direction or way(self.rooms(node, room)[last])
            self.spaces[space] = self.change(node, last, lambda window: [direction, window, name])

    def close(self, name):
        space = self.home(name)
        if name in self.floating.get(space, ()):
            self.floating[space].remove(name)
        else:
            self.spaces[space] = self.change(self.spaces[space], name, lambda window, group=None: None if group is None else [])
        return space

    def flip(self, node, name):
        """SUPER E: the split that a window is in goes the other way."""
        if node is None or isinstance(node, str):
            return node
        if name in node[1:]:
            return ["v" if node[0] == "h" else "h", *node[1:]]
        return [node[0], *(self.flip(kid, name) for kid in node[1:])]

    def spiral(self, names, room):
        node = names[0]
        for before, name in zip(names, names[1:]):
            direction = way(self.rooms(node, room)[before])
            node = self.change(node, before, lambda window: [direction, window, name])
        return node


class Walk:
    """A desk and what it must look like, step by step."""

    def __init__(self, desk):
        self.desk, self.model, self.said, self.steps, self.arrived = desk, Model(), [], 0, None

    def room(self, space, tree):
        rect = spaces(tree)[space]["rect"]
        return rect["x"], rect["y"], rect["width"], rect["height"]

    def grouped(self, space):
        node = self.model.spaces.get(space)
        return isinstance(node, list) and node[0] in ("tabbed", "stacked")

    def check(self, focus=None):
        """What there is against what there must be."""
        tree, self.steps = self.desk.rest(), self.steps + 1
        there = spaces(tree)
        for name, node in self.model.spaces.items():
            space = there.get(name)
            have = [leaf["app_id"] for leaf in leaves(space)] if space else []
            if self.grouped(name) and self.arrived in have and sorted(have) == sorted(self.model.names(node)):
                node[1:] = have         # which tab it is, is sway's to say
            if have != self.model.names(node):
                raise Wrong(f"workspace {name} has {have}, not {self.model.names(node)}\n      {show(tree)}")
            if self.grouped(name):
                inner = space["nodes"][0] if space["layout"] in ("splith", "splitv") else space
                while inner["layout"] in ("splith", "splitv") and len(inner["nodes"]) == 1:
                    inner = inner["nodes"][0]
                if inner["layout"] != node[0] or any(kid["nodes"] for kid in inner["nodes"]):
                    raise Wrong(f"workspace {name} is not {node[0]}\n      {show(tree)}")
                continue
            have, want = {leaf["app_id"]: box(leaf) for leaf in leaves(space)} if space else {}, {}
            if node is not None:
                want = self.model.rooms(node, self.room(name, tree))
            for window in want:
                if not near(have[window], want[window]):
                    raise Wrong(f"{window} is at {have[window]}, not {want[window]}\n      {show(tree)}")
            floating = sorted(kid["app_id"] for kid in space["floating_nodes"]) if space else []
            if floating != sorted(self.model.floating.get(name, [])):
                raise Wrong(f"floating on workspace {name}: {floating}, not {self.model.floating.get(name)}\n      {show(tree)}")
        if focus and self.desk.at(tree)[1].get("app_id") != focus:
            raise Wrong(f"the focus is not on {focus}\n      {show(tree)}")
        return tree

    # ── Steps. Each says what it does, does it and looks. ──
    def open(self, count=1, once=True, pauses=()):
        """New windows, all in one instant or almost: as if one after the
        other."""
        desk, before = self.desk, self.desk.rest()
        self.said.append(f"open {count}")
        space, node = desk.at(before)
        last = None if not leaves(space) else node["app_id"] if node["type"] == "con" else desk.last(space)
        room, drawn, by_hand = self.room(space["name"], before), desk.drawn(), desk.hand.pop(last, None)
        desk.came = []
        there = names(before)
        for pause in list(pauses) or [0] * count:
            there.add(desk.new().name)
            time.sleep(pause)
        desk.there(there)
        desk.rest()
        if len(desk.came) != count:
            raise Wrong(f"{count} opened, {desk.came} came")
        split = last
        for name in desk.came:
            self.model.open(space["name"], name, last, room, by_hand)
            last, by_hand = name, None
        if self.grouped(space["name"]) and node["type"] == "floating_con":
            self.arrived = last
        tree = self.check(focus=last)
        if count == 1 and once and not self.grouped(space["name"]):
            # Drawn once, at its place; one other window made room.
            sizes = {name: sizes[len(drawn.get(name, [])):] for name, sizes in desk.drawn().items()}
            # A size that does not divide evenly may be rounded the other way:
            # one pixel for a window that has no part in it.
            here = names(spaces(tree)[space["name"]])
            moved = {name: new for name, new in sizes.items() if new and name in here and name not in (last, split)
                     and not (len(new) == 1 and drawn[name] and near(new[0], drawn[name][-1], 1))}
            if len(sizes[last]) != 1 or moved or len(sizes.get(split, [])) > 1:
                raise Wrong(f"{last} was drawn at {sizes[last]}, {split} at {sizes.get(split)}, others {moved}\n      {show(tree)}")
        return tree

    def shut(self, name):
        self.said.append(f"close {name}")
        self.desk.hand.pop(name, None)
        self.model.close(name)
        self.desk.command(f'[app_id="^{name}$"] kill')
        self.desk.until(lambda: name not in names(self.desk.tree()), f"{name} closes")
        self.desk.windows.pop(name)
        return self.check()

    def focus(self, name):
        self.said.append(f"focus {name}")
        self.desk.focus(name)
        return self.check(focus=name)

    def go(self, space):
        self.said.append(f"workspace {space}")
        self.desk.press(f"super {space}")
        return self.check()

    def arrive(self, name, space, tree):
        """A window that comes from elsewhere goes to the last one there."""
        target = spaces(tree).get(space)
        last = self.desk.last(target, [name]) if target else None
        room = self.room(space, tree) if target else None
        self.model.open(space, name, last, room, self.desk.hand.pop(last, None))
        self.arrived = name

    def send(self, space):
        tree = self.desk.rest()
        here, node = self.desk.at(tree)
        name = node["app_id"]
        self.said.append(f"send {name} to {space}")
        if here["name"] == space:
            return tree
        self.desk.hand.pop(name, None)
        self.model.close(name)
        if node["type"] == "floating_con":
            self.model.floating.setdefault(space, []).append(name)
        else:
            self.arrive(name, space, tree)
        self.desk.press(f"super shift {space}")
        return self.check()

    def float(self):
        tree = self.desk.rest()
        space, node = self.desk.at(tree)
        name = node["app_id"]
        self.said.append(f"float {name}")
        self.desk.hand.pop(name, None)
        self.model.close(name)
        if node["type"] == "floating_con":
            self.arrive(name, space["name"], tree)
        else:
            self.model.floating.setdefault(space["name"], []).append(name)
        self.desk.press("super shift space")
        return self.check(focus=name)

    def by_hand(self, key):
        """SUPER B or V, and the next window goes there."""
        tree = self.desk.rest()
        name = self.desk.at(tree)[1]["app_id"]
        self.said.append(f"SUPER {key} on {name}")
        self.desk.hand[name] = {"b": "h", "v": "v"}[key]
        self.desk.press(f"super {key}")
        return self.check(focus=name)

    def toggle(self):
        tree = self.desk.rest()
        space, node = self.desk.at(tree)
        name, home, desk = node["app_id"], space["name"], self.desk
        self.said.append(f"SUPER e on {name}")
        if self.grouped(home):
            self.model.spaces[home] = self.model.spiral(self.model.names(self.model.spaces[home]), self.room(home, tree))
        elif name in desk.hand or self.model.spaces[home] == name:
            now = desk.hand.get(name) or way(self.room(home, tree))
            desk.hand[name] = "v" if now == "h" else "h"
        else:
            self.model.spaces[home] = self.model.flip(self.model.spaces[home], name)
        desk.press("super e")
        return self.check(focus=name)

    def group(self, key):
        tree = self.desk.rest()
        space, node = self.desk.at(tree)
        self.said.append(f"SUPER {key}")
        tabs = self.model.names(self.model.spaces[space["name"]])
        for name in tabs:
            self.desk.hand.pop(name, None)
        self.model.spaces[space["name"]] = [{"w": "tabbed", "s": "stacked"}[key], *tabs]
        self.desk.press(f"super {key}")
        return self.check(focus=node["app_id"])

    def cover(self, count):
        """A window fills the screen, others open behind it, it comes back."""
        desk, tree = self.desk, self.desk.rest()
        space, node = desk.at(tree)
        name, home, room = node["app_id"], space["name"], self.room(space["name"], tree)
        self.said.append(f"{name} fills the screen, {count} open behind it")
        desk.press("super f")
        before = open_now = names(desk.rest())
        for _ in range(count):
            open_now = open_now | {desk.new().name}
            desk.there(open_now)
        tree = desk.rest()
        if desk.at(tree)[1].get("app_id") != name:
            raise Wrong(f"{name} lost the focus to a window behind it\n      {show(tree)}")
        order = [leaf["app_id"] for leaf in leaves(spaces(tree)[home]) if leaf["app_id"] not in before]
        last, by_hand = name, desk.hand.pop(name, None)
        for new in order:
            self.model.open(home, new, last, room, by_hand)
            last, by_hand = new, None
        desk.press("super f")
        return self.check(focus=name)

    def lock(self, r):
        """Windows open while the lock comes, and behind it."""
        self.said.append("lock")
        self.desk.client.lock_screen()
        count = r.randint(1, 4)
        self.open(count, once=False, pauses=moments(r, count))
        self.desk.until(lambda: self.desk.client.locked, "the screen is locked")
        self.open()
        self.desk.client.unlock_screen()
        self.desk.client_sync()
        return self.check(focus=self.desk.seen[0])

    def reload(self):
        self.said.append("reload")
        tree = self.desk.rest()
        focus = self.desk.at(tree)[1].get("app_id")
        self.desk.press("super shift c")
        time.sleep(0.03)
        self.check(focus=focus)
        return self.titles()

    def titles(self):
        self.said.append("new titles")
        focus = self.desk.at(self.desk.rest())[1].get("app_id")
        self.desk.stray = set()
        for name, window in list(self.desk.windows.items()):
            self.desk.client.title(window, f"{name} {self.steps}")
        self.desk.client_sync()
        return self.check(focus=focus)

    def screen(self, size, name="HEADLESS-1"):
        """Another size, as when you pull at the window of a virtual machine."""
        self.said.append("screen %dx%d" % size)
        self.desk.command(f"output {name} resolution %dx%d" % size)
        self.desk.until(lambda: any(output["name"] == name and (output["rect"]["width"], output["rect"]["height"]) == size
                                    for output in self.desk.tree()["nodes"]), "the screen has its new size")
        return self.check()

    def step(self, r):
        """One step, picked at random among those that make sense here."""
        tree = self.desk.rest()
        space, node = self.desk.at(tree)
        home, name = space["name"], node.get("app_id")
        tiled = self.model.names(self.model.spaces.get(home))
        here = tiled + self.model.floating.get(home, [])
        on, single = name in tiled, name in self.desk.hand
        can = [("open", 6), ("burst", 1.2), ("go", 1), ("reload", .5), ("titles", .5), ("screen", .4)]
        if len(tiled) > 7:
            can = can[2:]
        if here:
            can += [("focus", 4), ("shut", 3 + len(here) / 2)]
        if name:
            can += [("send", 1), ("float", 1)]
        if on and not self.grouped(home):
            can += [("by hand", 1), ("toggle", 1)] + [("group", 1)] * (not single) + [("cover", .8), ("lock", .5)] * (len(tiled) < 7)
        elif on:
            can += [("toggle", 3)]
        what = r.choices([one for one, _ in can], [weight for _, weight in can])[0]
        if what == "open": self.open()
        elif what == "burst": self.open(count := r.randint(2, 4), pauses=moments(r, count))
        elif what == "go": self.go(r.randint(1, 3))
        elif what == "focus": self.focus(r.choice(here))
        elif what == "shut": self.shut(r.choice(here))
        elif what == "send": self.send(str(r.randint(1, 3)))
        elif what == "float": self.float()
        elif what == "by hand": self.by_hand(r.choice("bv"))
        elif what == "toggle": self.toggle()
        elif what == "group": self.group(r.choice("ws"))
        elif what == "cover": self.cover(r.randint(1, 3))
        elif what == "lock": self.lock(r)
        elif what == "reload": self.reload()
        elif what == "titles": self.titles()
        elif what == "screen": self.screen(r.choice(SCREENS))


# ── The parts ──────────────────────────────────────────────────────────────
def screen(size):
    """Seven windows on a screen: the spiral itself."""
    with Desk(size) as desk:
        walk = Walk(desk)
        for _ in range(7):
            walk.open()
        rooms = walk.model.rooms(walk.model.spaces["1"], walk.room("1", desk.tree()))
        half = [rooms[f"w{n}"] for n in range(1, 8)]
        # Not only what the model says: each is half of the one before, and
        # they turn to the side and down by turns.
        ways = "".join("v" if one[0] == other[0] else "h" for one, other in zip(half, half[1:]))
        if ways not in ("hvhvhv", "vhvhvh"):
            raise Wrong(f"no spiral on {size}: {ways}")
        return walk.steps


def bursts(seed):
    """Windows that come almost at once, again and again: riso-spiral is
    still putting some in their place when the next one is there."""
    r, steps = random.Random(seed), 0
    with Desk() as desk:
        for _ in range(40):
            one = Walk(desk)
            one.open(2)
            count = r.randint(2, 5)
            one.open(count, pauses=[r.choice((0, r.random() * .003)) for _ in range(count)])
            steps += one.steps
            for name in list(desk.windows)[::-1]:
                one.shut(name)
    return steps


def two(_):
    """Two screens, the second one upright. It goes, and comes back."""
    with Desk() as desk:
        one = Walk(desk)
        desk.command("create_output")
        desk.until(lambda: "2" in spaces(desk.tree()), "the second screen has a workspace")
        one.screen((1080, 1920), "HEADLESS-2")
        for space in "121":
            one.go(space)
            for _ in range(3):
                one.open()
        for state in ("disable", "enable"):
            one.said.append(f"the second screen: {state}")
            desk.command(f"output HEADLESS-2 {state}")
            desk.until(lambda: (len(desk.tree()["nodes"]) == 2) == (state == "disable"), "the screen is " + state + "d")
            one.check()
            for space in "21":
                one.go(space)
                one.open()
        return one.steps


def walk(seed, after=None):
    with Desk() as desk:
        one, r = Walk(desk), random.Random(seed)
        try:
            for _ in range(STEPS):
                one.step(r)
                if after:
                    after(one)
            if desk.waited():
                raise Wrong("a new layout was shown late: sway waited for a window in vain")
        except Wrong as error:
            raise Wrong(f"walk {seed}, step {len(one.said)}: {error}\n      after: {', '.join(one.said[-12:])}") from None
        return one.steps


def still(seed):
    return walk(seed, Walk.reload)


KEYS = ["super " + key for key in "hjklhjkl"] + ["super shift " + key for key in "hjklhjkl"]


def wild(seed):
    """Keys pressed at random, moves too, one at a time or several in a rush:
    whatever comes of it, all is at rest after that, and no window is lost."""
    with Desk() as desk:
        r, said = random.Random(seed), []

        def act(there, what):
            """One thing, at once. `there` is told what is open after it."""
            if what in ("open", "burst") and len(there) > 9:
                what = "close"
            said.append(what)
            if what in ("open", "burst"):
                there.update(desk.new().name for _ in range(1 if what == "open" else 3))
            elif what == "close" and there:
                name = r.choice(sorted(there))
                desk.client.close(desk.windows.pop(name).parts)     # it ends, open yet or not
                there.discard(name)
            elif what == "lock":
                desk.client.lock_screen()
                there.update(desk.new().name for _ in range(2))
                desk.until(lambda: desk.client.locked, "the screen is locked")
                desk.client.unlock_screen()
            elif what != "close":
                desk.press(what)

        try:
            for _ in range(STEPS):
                tree = desk.rest()
                if os.environ.get("TRACE"):
                    print(f"{said[-1] if said else '':18} {show(tree)}   {sorted(desk.floated)} {sorted(desk.stray)}")
                there = names(tree)
                space, node = desk.at(tree)
                if space is None:       # sway's own: SUPER V and F on a floating window, then to the scratchpad
                    desk.focus(desk.seen[0])
                    continue
                shown = sorted(leaf["app_id"] for leaf in leaves(space) if leaf["visible"])
                what = r.choice(["open"] * 5 + ["burst"] + ["close"] * 3 + ["rush"] * 5 + ["lock"] + ["drag"] * 6 + KEYS + [
                    "super e", "super w", "super s", "super a", "super f", "super b", "super v", "super shift space",
                    "super ctrl space", "super shift minus", "super minus", "super 1", "super 2", "super tab",
                    "super shift 1", "super shift 2", "super shift c"])
                if what == "rush":
                    for pause in moments(r, r.randint(2, 5)):
                        act(there, r.choice(["open"] * 9 + ["close"] * 4 + KEYS + ["super shift space", "super shift 1",
                                             "super shift 2", "super 1", "super 2", "super f", "super e", "super w"]))
                        time.sleep(pause)
                    desk.hand |= {name: "?" for name in there}
                    desk.floated |= there       # one may have floated in between
                elif what == "drag":
                    if shown:
                        drag = drags(r, shown)
                        said.append(f"drag {drag}")
                        desk.drag(*drag)
                else:
                    # sway's own fault: these end it, in 1.10 and 1.12, when a floating window is split by hand and
                    # fills the screen.
                    if (what in ("super b", "super v", "super shift minus", "super shift 1", "super shift 2")
                            and any(node is one for top in space["floating_nodes"] for one in every(top))
                            and any(one["fullscreen_mode"] for one in every(space) if one is not space)):
                        continue
                    act(there, what)
                    alone = [one["nodes"][0] for one in every(space) if len(one["nodes"]) == 1 and one["layout"] in ("splith", "splitv")]
                    if what in ("super b", "super v") or what == "super e" and alone and (node is space or node["id"] == alone[-1]["id"]):
                        desk.hand |= {key(one): "?" for one in every(space)}
                desk.there(there)
                desk.rest()
        except Wrong as error:
            raise Wrong(f"wild walk {seed}, step {len(said)}: {error}\n      after: {', '.join(said[-12:])}") from None
        return len(said)


def waits(_):
    """Each place where a window waits, or is not to be put elsewhere."""
    count = 0
    with Desk() as desk:
        one = Walk(desk)
        for _ in range(3):
            one.open()
        # Behind a floating window: next to the one before it.
        one.float()
        one.open()
        one.focus(one.model.floating["1"][0])
        one.open()
        one.open(3)
        # A dialog floats as it opens, by sway's rule or by one in base.conf:
        # it stays where it is, and the mark where it was.
        for name, fixed in (("w70", True), ("nm-connection-editor", False)):
            one.said.append(f"a dialog, {name}")
            desk.new(name, fixed=fixed)
            desk.until(lambda: name in names(desk.tree()), "it opens")
            one.model.floating["1"].append(name)
            one.check(focus=name)
            one.open()
        # In tabs: one tab more. And out of them, in their order.
        for key in "ws":
            one.group(key)
            one.open()
            one.open(2)
            one.toggle()
            for name in one.model.names(one.model.spaces["1"])[4:]:
                one.shut(name)
        # Under the launcher, one at a time and many in one instant.
        one.focus(one.model.names(one.model.spaces["1"])[0])
        panel = desk.client.panel()
        desk.until(lambda: not any(node["focused"] for node in every(desk.tree())), "the panel has the keyboard")
        one.said.append("under a panel")
        one.open()
        one.open(4)
        desk.client.close_panel(panel)
        one.check()
        for name in one.model.names(one.model.spaces["1"])[4:]:
            one.shut(name)
        one.lock(random.Random(1))
        for name in one.model.names(one.model.spaces["1"])[3:]:
            one.shut(name)
        # Behind one that fills the screen; one that fills it as it opens.
        one.cover(1)
        one.cover(3)
        count += one.steps
    with Desk() as desk:
        one = Walk(desk)
        one.open()
        one.open()
        one.said.append("opens fullscreen")
        tree = desk.rest()
        room, last = one.room("1", tree), desk.at(tree)[1]["app_id"]
        full = desk.new(full=True).name
        desk.until(lambda: any(node.get("app_id") == full and node["fullscreen_mode"] for node in every(desk.tree())), "it fills the screen")
        desk.rest()
        one.model.open("1", full, last, room)
        desk.press("super f")
        one.check(focus=full)
        # On another workspace than yours: it stays there, though the mark is
        # on yours. A rule of the test sends it there as it opens.
        one.go(2)
        one.open()
        one.open()
        for name in ("w90", "w91"):
            desk.command(f'assign [app_id="^{name}$"] workspace number 1')
            tree = desk.rest()
            last, desk.count = desk.last(spaces(tree)["1"]), int(name[1:]) - 1
            desk.new()
            desk.until(lambda: name in desk.boxes(), f"{name} opens")
            one.model.open("1", name, last, one.room("1", tree))
            one.said.append(f"{name} opens on 1")
            one.check()
        # The same while the launcher has the keyboard: sway knows no focus.
        panel = desk.client.panel()
        desk.until(lambda: not any(node["focused"] for node in every(desk.tree())), "the panel has the keyboard")
        desk.command('assign [app_id="^w95$"] workspace number 1')
        tree = desk.rest()
        last, desk.count = desk.last(spaces(tree)["1"]), 94
        desk.new()
        desk.until(lambda: "w95" in desk.boxes(), "w95 opens")
        one.model.open("1", "w95", last, one.room("1", tree))
        one.check()
        desk.client.close_panel(panel)
        one.go(1)
        # Picked with SUPER A: beside the whole group, as sway does it.
        one.go(3)
        for _ in range(3):
            one.open()
        desk.press("super a")
        group = desk.at(desk.rest())[1]
        new = desk.new().name
        desk.until(lambda: new in desk.boxes(), "it opens")
        space = spaces(desk.rest())["3"]
        if [kid["id"] for kid in space["nodes"]][1:] != [group["id"], desk.at(desk.tree())[1]["id"]]:
            raise Wrong(f"not beside the group picked with SUPER A: {text(space)}")
        # Picked and sent to another workspace: it stays as it is.
        desk.focus(leaves(group)[0]["app_id"])
        desk.press("super a", "super shift 1")
        tree = desk.rest()
        there = next((node for node in every(spaces(tree)["1"]) if node["id"] == group["id"]), None)
        if not there or there["layout"] != group["layout"] or [leaf["app_id"] for leaf in there["nodes"]] != [
                leaf["app_id"] for leaf in group["nodes"]]:
            raise Wrong(f"a group that was sent is not what it was: {show(tree)}")
        count += one.steps + 3
    return count


def twins(seed):
    """The same walk of keys here and in a sway without riso-spiral, where the
    splits are made by hand: the windows come to lie at the same places."""
    r, said = random.Random(seed), []
    with Desk() as desk, Desk(helper=None, native=True) as plain:
        def tabs(space, node):
            """Is it a tab? A window dropped on a title bar makes some."""
            return any(node in one["nodes"] and one["layout"] in ("tabbed", "stacked") for one in every(space))

        def tidy():
            """What closing and moving leave behind goes there too."""
            for _ in range(9):
                tree = plain.tree()
                alone = [node["nodes"][0] for space in spaces(tree).values() for node in every(space) if node["type"] == "con"
                         and node["layout"] in ("splith", "splitv") and len(node["nodes"]) == 1
                         and node["nodes"][0].get("app_id") not in plain.hand]
                for node in alone:
                    plain.command(f"[con_id={node['id']}] split none")
                if not alone:
                    break
            space, node = plain.at(plain.tree())
            if node["type"] == "con" and node["nodes"] and plain.seen and plain.seen[0] not in [leaf["app_id"] for leaf in leaves(node)]:
                plain.focus(plain.last(node))       # the focus on a split: on to a window
            for space in spaces(plain.tree()).values():
                only = space["nodes"][0] if len(space["nodes"]) == 1 else None
                if only and not only["nodes"] and only["app_id"] not in plain.hand:
                    plain.command(f"[con_id={only['id']}] split {way(box(only))}")

        def send(name):
            """To another workspace, and into a split with the window that
            you were on last there."""
            tree = plain.tree()
            here, node = plain.at(tree)
            there = spaces(tree).get(name)
            last = there and there is not here and plain.last(there)
            if not last or node["nodes"] or node["type"] != "con":
                return plain.press("super shift " + name)
            last = next(leaf for leaf in leaves(there) if leaf["app_id"] == last)
            if last["app_id"] not in plain.hand and not tabs(there, last):
                plain.command(f"[con_id={last['id']}] split {way(box(last))}")
            plain.command(f"[con_id={last['id']}] mark x")
            plain.command(f"[con_id={node['id']}] move container to mark x")
            plain.command("unmark x")

        def same():
            tidy()
            here, there = desk.rest(), plain.rest()
            one, other = ({name: {leaf["app_id"]: box(leaf) for leaf in leaves(space)} for name, space in spaces(tree).items()}
                          for tree in (here, there))
            focus = [node.get("app_id") or [leaf["app_id"] for leaf in leaves(node)] for node in (desk.at(here)[1], plain.at(there)[1])]
            if (one.keys() != other.keys() or any(one[name].keys() != other[name].keys() or not all(
                    near(one[name][window], other[name][window], 3) for window in one[name]) for name in one) or focus[0] != focus[1]):
                raise Wrong(f"not the same:\n      {show(here)}   {one}\n      {show(there)}   {other}")
            return there

        try:
            for _ in range(STEPS):
                tree = same()
                if os.environ.get("TRACE"):
                    print(f"{said[-1] if said else '':14} {show(desk.tree()):60}   {show(tree):50} "
                          f"{[box[2:] for box in desk.boxes().values()]} {[box[2:] for box in plain.boxes().values()]}")
                space, node = plain.at(tree)
                there = sorted(names(space))
                what = r.choice(["open"] * 9 + ["close"] * 4 + KEYS * 2 + ["super a", "super b", "super v", "super 1", "super 2",
                                "super shift 1", "super shift 2", "super e", "wider", "wider", "higher", "higher"]
                               + ["drag"] * 5)
                if what == "open" and len(there) > 8:
                    what = "close"
                group = bool(node["nodes"])
                if node is space and len(leaves(space)) > 1 and what == "open":
                    continue            # all of a workspace: sway takes it for this or that
                if (group or node is space) and what in ("super shift 1", "super shift 2"):
                    continue            # what sway makes of a group there has no twin (see `waits`)
                if what in ("super b", "super v", "super e") and (node is space or group or node["type"] != "con"):
                    continue
                if what == "super e" and tabs(space, node):
                    continue            # riso-spiral's own: from tabs back to the spiral (see `waits`)
                if what == "drag":
                    if there:
                        what = drags(r, there)
                        said.append(f"drag {what}")
                        for one in (desk, plain):
                            one.drag(*what)
                    continue
                said.append(what)
                if what == "open":
                    # By hand what riso-spiral does: a split of the window you are on, the way it fits.
                    # The only window counts as the one you are on.
                    at = leaves(space)[0] if node is space and len(leaves(space)) == 1 else node
                    split = (at["type"] == "con" and not at["nodes"] and at["app_id"] not in plain.hand
                             and not tabs(space, at))
                    if split:
                        plain.command(f"[con_id={at['id']}] split {way(box(at))}")
                    for one in (desk, plain):
                        name = one.new().name
                        one.until(lambda: name in one.boxes(), "it opens")
                    if split:
                        # sway remembers what share of its row a window had when it
                        # was split, for the day it is moved out. riso-spiral lets it
                        # forget, so that it gets an equal one: a move does that.
                        plain.command(f'[app_id="^{name}$"] mark x; [con_id={at["id"]}] move container to mark x; '
                                      f'[app_id="^{name}$"] swap container with con_id {at["id"]}; unmark x')
                elif what == "close":
                    if there:
                        name = r.choice(there)
                        for one in (desk, plain):
                            one.hand.pop(name, None)
                            one.command(f'[app_id="^{name}$"] kill')
                            one.until(lambda: name not in names(one.tree()), "it closes")
                else:
                    if what in ("super b", "super v") or what == "super e" and any(
                            len(one["nodes"]) == 1 and one["nodes"][0]["id"] == node["id"] for one in every(space)):
                        for one in (desk, plain):
                            one.hand[node["app_id"]] = "?"
                    for one in (desk, plain):
                        if what in ("wider", "higher"):
                            one.press("super r", *({"wider": "l", "higher": "j"}[what] * 3), "super r")
                        elif one is plain and what[:-1] == "super shift " and what[-1] in "12":
                            send(what[-1])
                        else:
                            one.press(what)
            same()
        except Wrong as error:
            raise Wrong(f"twins {seed}, step {len(said)}: {error}\n      after: {', '.join(said[-12:])}") from None
    return len(said)


def lives(_):
    """riso session --spiral, the loop that keeps it running."""
    shell, count = os.environ.get("RISO_SH", "sh"), 0
    with Desk(helper=None) as desk:
        os.makedirs(desk.dir + "/risograph", exist_ok=True)
        pid_file = desk.pid_file = desk.dir + "/risograph/spiral.pid"
        keeper = subprocess.Popen([shell, REPO + "/bin/riso", "session", "--spiral"], env=desk.env, stdout=desk.log, stderr=desk.log,
                                  stdin=subprocess.DEVNULL, start_new_session=True)

        def running():
            try:
                with open(pid_file) as file:
                    pid = int(file.read())
                with open(f"/proc/{pid}/cmdline") as file:
                    return pid if "riso-spiral" in file.read() else None
            except (OSError, ValueError):
                return None

        def marked():
            return [mark for node in every(desk.tree()) for mark in node.get("marks", [])]

        try:
            pid = desk.until(running, "riso session starts riso-spiral")
            desk.helper = True          # from here on `rest` looks for the mark
            one = Walk(desk)
            one.open(once=False)
            one.open(once=False)
            for how in (signal.SIGKILL, signal.SIGKILL, signal.SIGTERM):
                os.kill(pid, how)
                pid = desk.until(lambda: running() if running() != pid else None, "a killed riso-spiral is back")
                one.open(once=False)
                count += 1
            again = subprocess.run([sys.executable, HELPER, desk.dir + "/other"], env=desk.env, timeout=5, capture_output=True)
            if again.returncode != 3 or os.path.exists(desk.dir + "/other") or running() != pid:
                raise Wrong(f"a second riso-spiral ran beside the first: status {again.returncode}")
            # Stopped, the keeper too: no mark stays, and windows open in columns.
            os.kill(keeper.pid, signal.SIGSTOP)
            os.kill(pid, signal.SIGTERM)
            desk.until(lambda: not running() or not marked(), "it takes its mark along")
            os.kill(keeper.pid, signal.SIGCONT)
            pid = desk.until(lambda: running() if running() != pid else None, "it is back")
            one.open(once=False)
            # sway ends: both end.
            desk.helper = None
            try:
                desk.command("exit")
            except EOFError:
                pass                    # it left without an answer
            desk.until(lambda: keeper.poll() is not None, "riso session ends with sway")
            desk.until(lambda: not running(), "riso-spiral ends with sway")
            count += 3
        finally:
            desk.helper = None
            if keeper.poll() is None:
                os.killpg(keeper.pid, signal.SIGKILL)
                keeper.wait()
    # One that cannot run is given up, and said once.
    with Desk(helper=None) as desk, tempfile.TemporaryDirectory(prefix="spiral.") as home:
        shutil.copy(REPO + "/bin/riso", home + "/riso")
        for body, path, said in (("raise SystemExit(1)", None, "failed 5 times in a row"), ("", "/nowhere", "needs python3")):
            with open(home + "/riso-spiral", "w") as file:
                file.write(body + "\n")
            env = dict(desk.env)
            if path:                    # a PATH with all it calls but python3
                os.makedirs(home + "/bin", exist_ok=True)
                for tool in ("dirname", "readlink", "mkdir", "date", "sleep", "cat", "id"):
                    os.symlink(shutil.which(tool), f"{home}/bin/{tool}")
                env["PATH"] = home + "/bin"
            done = subprocess.run([shutil.which(shell), home + "/riso", "session", "--spiral"], env=env, timeout=20,
                                  capture_output=True, text=True)
            log = open(desk.dir + "/state/risograph/shell.log").read()
            if done.returncode or log.count(said) != 1:
                raise Wrong(f"not said once: {said}\n      {log[-400:]}")
            count += 1
    return count


PARTS = {
    "opens": [(screen, SCREENS), (two, [0]), (bursts, range(FROM, FROM + 8)), (walk, range(FROM, FROM + WALKS))],
    "rest": [(wild, range(FROM, FROM + WALKS))],
    "waits": [(waits, [0])],
    "keys": [(twins, range(FROM, FROM + WALKS))],
    "holds": [(still, range(FROM, FROM + WALKS))],
    "lives": [(lives, [0])],
}


def one(job):
    part, name, what = job
    try:
        return part, globals()[name](what), None
    except Wrong as error:
        return part, 0, str(error)
    except Exception:
        return part, 0, f"{name} {what} broke off\n      " + traceback.format_exc().strip().replace("\n", "\n      ")


def main():
    parts = [arg for arg in sys.argv[1:] if arg[0] != "-"] or list(PARTS)
    if set(parts) - set(PARTS):
        sys.exit("one of: " + " ".join(PARTS))
    if not shutil.which("sway"):
        sys.exit("FAIL  sway is not installed: these are real windows")
    jobs = [(part, run.__name__, what) for part in parts for run, over in PARTS[part] for what in over]
    every_one, begun = "-v" in sys.argv, time.monotonic()
    bad, runs, steps = (dict.fromkeys(parts, 0) for _ in range(3))
    with ProcessPoolExecutor(JOBS, initializer=not_alone) as pool:
        for part, count, error in pool.map(one, jobs):
            runs[part] += 1
            steps[part] += count
            if error:
                bad[part] += 1
                print(f"FAIL  {part}: {error}", flush=True)
                if bad[part] == 3 and not every_one:
                    print("      Three are enough: the rest is left out (-v runs them all).")
                    pool.shutdown(cancel_futures=True)
                    break
    for part in parts:
        if runs[part]:
            print(f"{'FAIL' if bad[part] else 'ok  '}  {part}: {steps[part]} steps in {runs[part]} runs"
                  + (f", {bad[part]} of them wrong" if bad[part] else ""))
    if every_one:
        print(f"      {time.monotonic() - begun:.0f} s")
    return 1 if any(bad.values()) else 0


if __name__ == "__main__":
    sys.exit(main())
