#!/usr/bin/env python3
"""What bin/riso-spiral promises, with real windows in a sway of their own.

    python3 verify/spiral.py [PART...] [-v]

  opens   a new window takes half of the one you are on, beside it when that
          one is wider than high, else under it; no other window changes, and
          each is drawn once, at its place (six screens, two at once, then
          random walks, with several windows almost at once, too)
  rest    after any walk of keys, drags and clicks beside the windows, one at
          a time or in a rush, no split holds one window, unless you made it
          and it waits for its second, a window has the keyboard, unless you
          picked a group, and one at most has the mark: the one that the next
          would go to
  waits   behind a floating window, in tabs, under the launcher or the lock,
          behind a fullscreen window, on another workspace, and just after
          another has closed: each opens where it should, and none is pulled
          over
  keys    a walk of keys and drags leaves the windows where a sway without
          riso-spiral has them, with the same splits made by hand before each
          opening; out of tabs or a stack they come back to where they
          would be had they never gone in, with the sizes you gave them; and
          a key is for the windows that are there when it is done, also when
          one opens or closes in the same instant
  holds   after each step of a walk a change of theme and new titles in all
          windows move nothing, not even a dialog that you tiled by hand, and
          the focus stays where it is; and to press the mouse on a window that
          has just closed does not end sway
  lives   riso session brings a killed riso-spiral back, has one at a time,
          and leaves none when sway has ended; one that cannot run is given
          up in so many words, and its keys do what sway has for them

It needs sway and nothing else: each run starts one of its own without a
screen, in a temporary folder. The windows, the panel, the lock, the keyboard
and the mouse are this file's own. Standard library only.

It stops at the third run that goes wrong; with -v it goes on, and says how
long it took.

In the environment: WALKS and STEPS (how many walks, how many steps in each),
FROM (the first walk's number: the same number is the same walk), JOBS (how
many at once), TRACE=1 (print what there is after each step), HELPER=FILE
(another riso-spiral; HELPER= for none, and then nearly all must fail)."""
import ctypes, glob, json, multiprocessing, os, random, resource, select, shutil, signal, socket, struct
import subprocess, sys, tempfile, threading, time, traceback
from concurrent.futures import ProcessPoolExecutor

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HELPER = os.environ.get("HELPER", os.path.join(REPO, "bin", "riso-spiral"))
SCREENS = [(1280, 720), (1280, 800), (1366, 768), (1920, 1080), (2560, 1440), (1080, 1920)]
GAP, PATIENCE = 16, 5.0
WALKS, STEPS = int(os.environ.get("WALKS", "24")), int(os.environ.get("STEPS", "40"))
FROM = int(os.environ.get("FROM", "1"))
JOBS = int(os.environ.get("JOBS", str(max(2, min(8, (os.cpu_count() or 2) // 2)))))
SHORT = {"splith": "H", "splitv": "V", "tabbed": "T", "stacked": "S"}
GROUPS = ("tabbed", "stacked")
BELOW, BESIDE = "_spiral_below", "_spiral_beside"
DIALOG = "Open File"        # a title that a rule of base.conf lets float


FOLDERS = []    # those of this process


def started():
    """What this process has started, and what that has started: its children,
    also one that no desk knows yet, and all that have a folder of it."""
    found = []
    for path in glob.glob("/proc/[0-9]*"):
        try:
            with open(path + "/stat", errors="replace") as file:
                ours = int(file.read().rsplit(")", 1)[1].split()[1]) == os.getpid()
            if not ours:
                with open(path + "/environ", "rb") as file:
                    env = file.read()
                ours = any(folder.encode() in env for folder in FOLDERS)
        except OSError:
            continue            # somebody else's, or gone by now
        if ours:
            found.append(int(path[6:]))
    return found


def not_alone():
    """For a process of the check: when that is killed, at Ctrl+C or when the
    terminal closes, this one ends what it has started, takes its folders away
    and ends too."""
    signs = (signal.SIGTERM, signal.SIGINT, signal.SIGHUP)

    def end(*_):
        for sign in signs:
            signal.signal(sign, signal.SIG_IGN)     # another one may follow
        for _ in range(50):
            left = started()
            for process in left:
                try:
                    os.kill(process, signal.SIGKILL)
                    os.waitpid(process, 0)
                except OSError:
                    pass        # gone by now, or no child to wait for
            if not left:
                break
        for folder in FOLDERS:
            shutil.rmtree(folder, ignore_errors=True)
        os._exit(1)
    for sign in signs:
        if signal.getsignal(sign) != signal.SIG_IGN:        # as with nohup
            signal.signal(sign, end)
    ctypes.CDLL(None).prctl(1, signal.SIGTERM)      # PR_SET_PDEATHSIG


class Wrong(Exception):
    """A promise that does not hold."""


# ── Windows, by Wayland's own protocol ─────────────────────────────────────
def string(text):
    data = text.encode() + b"\0"
    return struct.pack("=I", len(data)) + data + b"\0" * (-len(data) % 4)


class Window:
    def __init__(self, name, title=None):
        self.name, self.title, self.sizes, self.scale, self.open = name, title or name, [], None, True
        self.slow = False       # it does not draw itself anew before it is told to
        self.asked = None       # sway waits for that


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
        self.mouse, self.locked = None, False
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
            what[1].asked = words[0]
            if not what[1].slow:
                self.answer(what[1])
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

    def window(self, name, full=False, fixed=False, title=None):
        """`full`: it asks to fill the screen. `fixed`: its size cannot be
        changed, as with a dialog. sway lets that one float."""
        window = Window(name, title)
        with self.lock:
            surface = self.new("surface")
            role = self.new("surface role", (surface, window))
            top = self.new("window")
            window.parts = (window, top, role, surface)
            self.kind[top] = ("window", window.parts)
            self.send(self.compositor, 0, surface)
            self.send(self.base, 2, role, surface)
            self.send(role, 1, top)
            self.send(top, 2, window.title)
            self.send(top, 3, name)
            if full:
                self.send(top, 11, 0)
            if fixed:
                self.send(top, 7, 300, 200)
                self.send(top, 8, 300, 200)
            self.send(surface, 6)
        return window

    def answer(self, window):
        """The window draws itself at the size that sway asked of it last."""
        with self.lock:
            if window.open and window.asked is not None:
                _, _, role, surface = window.parts
                self.send(role, 4, window.asked)
                self.draw(surface, window)
            window.asked = None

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
            self.kind[role], self.locked = None, False
            self.send(lock, 2)
            self.send(role, 0)
            self.send(surface, 0)

    KEYS = dict(zip("1234567890", range(2, 12))) | {
        "minus": 12, "tab": 15, "w": 17, "e": 18, "r": 19, "a": 30, "s": 31, "f": 33, "h": 35, "j": 36, "k": 37, "l": 38,
        "c": 46, "v": 47, "b": 48, "space": 57}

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
            try:
                part = self.sock.recv(size - len(data))
            except ConnectionError:
                part = b""
            if not part:
                raise Wrong("sway ended in the middle of it")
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


def stands(node):
    """How the windows of a node stand to each other, without the levels that
    hold only one thing. Tabs with one tab, and that a group, are to be seen:
    there is one more bar."""
    while len(node["nodes"]) == 1 and not (node["layout"] in GROUPS and node["nodes"][0]["nodes"]):
        node = node["nodes"][0]
    return node.get("app_id") or SHORT.get(node["layout"], "?") + "(" + " ".join(stands(kid) for kid in node["nodes"]) + ")"


def show(tree):
    return "   ".join(f"{name}: {text(space)}" for name, space in spaces(tree).items())


def near(one, other, by=2):
    return all(abs(a - b) <= by for a, b in zip(one, other))


def way(room):
    return "h" if room[2] > room[3] else "v"


def drags(r, space, shown):
    """A drag at random: how, which window, onto which, and where in it (parts
    of 160: near its edges, or in the middle; never just between two halves of
    a title bar, where a pixel decides). None for the two that sway itself
    cannot take: to resize what fills the screen (see `waits`), and to
    drop the tab of a whole group on a window deep in that group, which ends
    sway 1.10."""
    how = r.choice(("move", "move", "title", "size"))
    drag = (how, r.choice(shown), r.choice(shown),
            r.choice(((6, 80), (154, 80), (93, 8), (80, 152), (80, 80), (r.randrange(1, 160, 2), r.randrange(160)))))
    if how == "size" and any(node["fullscreen_mode"] for node in every(space) if node is not space) or how == "title" and any(
            kid["nodes"] for node in every(space) if node["layout"] in GROUPS for kid in node["nodes"]):
        return None
    return drag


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

    def __init__(self, size=(1280, 800), helper=HELPER, native=False, wait=200):
        self.dir, self.helper, self.sway = tempfile.mkdtemp(prefix="spiral."), None, None
        FOLDERS.append(self.dir)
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
        self.pid_file = self.dir + "/pid"
        self.log = open(self.dir + "/log", "w")
        # It logs when it waited in vain for a window (see `waited`).
        self.sway = subprocess.Popen(["sway", "-d", "-Dtxn-timings", f"-Dtxn-timeout={wait}", "-c", self.dir + "/sway.conf"],
                                     env=self.env, stdout=self.log, stderr=self.log, stdin=subprocess.DEVNULL,
                                     start_new_session=True)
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
            self.whole = None       # the workspace picked with SUPER A, all of it
            self.closed = 0         # when a window closed last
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
        if self.dir not in FOLDERS:
            return
        for process in (self.helper, self.sway):
            if process and process.poll() is None:
                process.terminate()
                try:
                    process.wait(3)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()
        shutil.rmtree(self.dir, ignore_errors=True)
        FOLDERS.remove(self.dir)

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.close()

    def ours(self, word):
        """The processes of this desk that have a word in their command."""
        found = []
        for path in glob.glob("/proc/[0-9]*"):
            try:
                with open(path + "/environ", "rb") as env, open(path + "/cmdline", "rb") as line:
                    if self.dir.encode() in env.read() and word in line.read().replace(b"\0", b" ").decode(errors="replace"):
                        found.append(int(path[6:]))
            except OSError:
                pass                # not ours, or gone by now
        return found

    def marks(self):
        return [mark for node in every(self.tree()) for mark in node.get("marks", [])]

    def alive(self):
        """sway runs, and riso-spiral if it did (`lives` starts its own)."""
        if self.sway.poll():
            raise Wrong(f"sway crashed, status {self.sway.returncode}")
        if isinstance(self.helper, subprocess.Popen) and self.helper.poll() is not None:
            raise Wrong(f"riso-spiral ended, status {self.helper.returncode}")

    def until(self, what, name, seconds=PATIENCE):
        end = time.monotonic() + seconds
        while True:
            found = what()
            if found:
                return found
            self.alive()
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
            elif event["change"] == "close":
                self.closed = time.monotonic()
            elif event["change"] == "focus":
                self.seen = [name] + [other for other in self.seen if other != name]

    def last(self, space, but=()):
        """The tiled window you were on last on a workspace."""
        names = [leaf["app_id"] for leaf in leaves(space) if leaf["app_id"] not in but]
        return next((name for name in self.seen if name in names), names[-1] if names else None)

    def at(self, tree):
        """The workspace you are on, and the node with the focus. Under a
        panel sway says neither: it is the last one there was, or none when
        that one has ended."""
        for space in spaces(tree).values():
            for node in every(space):
                if node["focused"]:
                    return space, node
        return next(((space, node) for space in spaces(tree).values() for node in every(space)
                     if self.seen and node.get("app_id") == self.seen[0]), (None, None))

    def unrest(self, tree):
        """What is not as it must be once all is done. What lies behind a
        fullscreen window waits. In a square either side will do: at a reload
        sway makes the title bars a pixel higher, and tells nobody."""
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
        if space and node is space and names(space) and space["name"] != self.whole:
            found.append("the workspace has the focus, and no window")
        if (space and node["focused"] and space["nodes"] and space["layout"] in GROUPS
                and not any(other["fullscreen_mode"] for other in every(space) if other is not space)):
            found.append("the workspace is in tabs itself, and no key gets it out")
        if space and node is not space and (node["type"] == "floating_con" or node in leaves(space)):
            if node["type"] == "floating_con":
                node = next((leaf for leaf in leaves(space) if leaf["app_id"] == self.last(space)), None)
            up = node and parent[node["id"]]
            if (node and up["layout"] in ("splith", "splitv") and len(up["nodes"]) > 1
                    and not any(other["fullscreen_mode"] for other in every(space) if other is not space)):
                _, _, width, height = box(node)
                want = [{mark: node["app_id"]} for mark, over in ((BESIDE, width - height), (BELOW, height - width)) if over > -8]
        have = {mark: node.get("app_id") for mark, node in marks.items()}
        if have not in want:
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
            left = self.unrest(tree) if self.helper else []
            looks = looks + 1 if calm == (tree, naps) else 0
            if not left and naps is not None and looks == 2:
                space, node = self.at(tree)
                if not space or node is not space or space["name"] != self.whole:
                    self.whole = None
                alone = {key(node["nodes"][0]) for node in every(tree) if len(node["nodes"]) == 1}
                self.hand = {name: way for name, way in self.hand.items() if name in alone}
                return tree
            calm = tree, naps
            self.alive()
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

    def shut(self, *those):
        self.command("; ".join(f'[app_id="^{name}$"] kill' for name in those))
        self.until(lambda: not names(self.tree()) & set(those), f"close: {those}")
        for name in those:
            self.windows.pop(name)
            self.hand.pop(name, None)

    def there(self, these):
        """All of these are open, and no other is."""
        self.until(lambda: names(self.tree()) == these, f"open: {sorted(these)}")

    def press(self, *keys):
        for key in keys:
            self.client.press(key)
            # A round trip: sway has had the key.
            self.client_sync()
            if key == "super a":
                space, node = self.at(self.tree())
                self.whole = space["name"] if space and node is space else None

    def drag(self, way, one, other, at):
        """One window dragged onto another: to its left, right, upper or lower
        edge, or its middle, with SUPER or by the title bar; or its size
        changed with SUPER and the right button. `at` is where in it. sway
        does not always tell of it: riso-spiral sees it at the next key.

        Not on what sway still shows of a window that closed: when it was the
        last one in its split sway crashes, by itself too (see `remains`)."""
        time.sleep(max(0, self.closed + 0.45 - time.monotonic()))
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

    def beside(self):
        """A click beside the windows, into the gap at the screen's edge:
        sway takes the focus from all of them, and tells nobody."""
        output = next(output for output in self.tree()["nodes"] if output["name"] == "HEADLESS-1")
        screen = output["rect"]["width"], output["rect"]["height"]
        self.client.drag((5, 200), (5, 200), screen, "left", False)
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
        self.spaces, self.floating, self.before = {}, {}, {}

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
        if node[0] in GROUPS:
            kids = [kid for kid in node[1:] for kid in ([kid] if kid != name else by(kid, node))]
            return [node[0], *kids] if kids else None
        first, second = (self.change(kid, name, by) for kid in node[1:])
        return first if second is None else second if first is None else [node[0], first, second]

    def open(self, space, name, last, room, direction=None):
        node = self.spaces.get(space)
        if node is None:
            self.spaces[space] = name
        elif node in (["tabbed"], ["stacked"]):     # they wait for their first window
            self.spaces[space] = [*node, name]
        elif not isinstance(node, str) and node[0] in GROUPS:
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

    def back(self, space, room):
        """From tabs to how the windows stood before: without those that went,
        and those that came halve the one before them. With none or one left
        of them it is a spiral."""
        row, node = self.names(self.spaces[space]), self.before.pop(space, None)
        for name in self.names(node):
            if name not in row:
                node = self.change(node, name, lambda window: None)
        if node is None or isinstance(node, str):
            node = row[0]
        for n, name in enumerate(row):
            if name not in self.names(node):
                at = row[n - 1] if n else self.names(node)[0]
                direction = way(self.rooms(node, room)[at])
                node = self.change(node, at, lambda window: [direction, window, name])
        names = iter(row)

        def named(node):
            return next(names) if isinstance(node, str) else [node[0], *(named(kid) for kid in node[1:])]
        return named(node)


class Walk:
    """A desk and what it must look like, step by step."""

    def __init__(self, desk):
        self.desk, self.model, self.said, self.steps, self.arrived = desk, Model(), [], 0, None

    def room(self, space, tree):
        rect = spaces(tree)[space]["rect"]
        return rect["x"], rect["y"], rect["width"], rect["height"]

    def grouped(self, space):
        node = self.model.spaces.get(space)
        return isinstance(node, list) and node[0] in GROUPS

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
        if count == 1 and once:
            # Drawn once, at its place; one other window made room, or in tabs
            # and a stack all of them.
            sizes = {name: sizes[len(drawn.get(name, [])):] for name, sizes in desk.drawn().items()}
            # A size that does not divide evenly may be rounded the other way:
            # one pixel for a window that has no part in it.
            here = set() if self.grouped(space["name"]) else names(spaces(tree)[space["name"]])
            moved = {name: new for name, new in sizes.items() if new and name in here and name not in (last, split)
                     and not (len(new) == 1 and drawn[name] and near(new[0], drawn[name][-1], 1))}
            if any(len(sizes[name]) > 1 for name in sizes) or not sizes[last] or moved:
                raise Wrong(f"{last} was drawn at {sizes[last]}, {split} at {sizes.get(split)}, others {moved}\n      {show(tree)}")
        return tree

    def dialog(self):
        """One that floats by a rule. Tiled by hand it is like any other, also
        after a change of theme: then that rule is new to it."""
        tree = self.desk.rest()
        space, name = self.desk.at(tree)[0]["name"], self.desk.new(title=DIALOG).name
        self.said.append(f"dialog {name}")
        self.desk.there(names(tree) | {name})
        self.model.floating.setdefault(space, []).append(name)
        return self.check(focus=name)

    def shut(self, *those):
        """These close, all in one instant."""
        self.said.append(f"close {' '.join(those)}")
        for name in those:
            self.desk.hand.pop(name, None)
            self.model.close(name)
        self.desk.shut(*those)
        return self.check()

    def focus(self, name):
        self.said.append(f"focus {name}")
        self.desk.focus(name)
        return self.check(focus=name)

    def go(self, space):
        self.said.append(f"workspace {space}")
        home = self.desk.at(self.desk.rest())[0]["name"]
        if (str(space) != home and self.grouped(home) and not self.model.names(self.model.spaces[home])
                and not self.model.floating.get(home)):
            self.model.spaces.pop(home)         # it is empty: sway forgets it, tabs and all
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

    def beside(self):
        """A click beside the windows; with the next key the focus is where
        it was."""
        name = self.desk.at(self.desk.rest())[1]["app_id"]
        self.said.append("a click beside the windows")
        self.desk.beside()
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
        name, home, desk = node.get("app_id"), space["name"], self.desk
        self.said.append(f"SUPER e on {name or 'an empty workspace'}")
        if not name:
            self.model.spaces.pop(home, None)
        elif self.grouped(home):
            self.model.spaces[home] = self.model.back(home, self.room(home, tree))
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
        tabs = self.model.names(self.model.spaces.get(space["name"]))
        for name in tabs:
            self.desk.hand.pop(name, None)
        if not self.grouped(space["name"]):
            self.model.before[space["name"]] = self.model.spaces.get(space["name"])
        self.model.spaces[space["name"]] = [{"w": "tabbed", "s": "stacked"}[key], *tabs]
        self.desk.press(f"super {key}")
        return self.check(focus=node.get("app_id"))

    def front(self):
        """The tab you are on is moved to the first place."""
        space, node = self.desk.at(self.desk.rest())
        name, tabs = node["app_id"], self.model.spaces[space["name"]]
        self.said.append(f"{name} moved to the front of its tabs")
        self.desk.press(*["super shift " + {"tabbed": "h", "stacked": "k"}[tabs[0]]] * (tabs.index(name) - 1))
        tabs.remove(name)
        tabs.insert(1, name)
        return self.check(focus=name)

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
        focus, self.arrived = self.desk.at(tree)[1].get("app_id"), None
        self.desk.press("super shift c")
        time.sleep(0.03)
        self.check(focus=focus)
        return self.titles()

    def titles(self):
        self.said.append("new titles")
        focus = self.desk.at(self.desk.rest())[1].get("app_id")
        for window in list(self.desk.windows.values()):
            self.desk.client.title(window, f"{window.title} {self.steps}")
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
        can = [("open", 6), ("burst", 1.2), ("dialog", 1), ("go", 1), ("reload", .5), ("titles", .5), ("screen", .4)]
        # Behind a floating window sway itself says which split of yours, still
        # empty, the next one belongs to.
        if len(tiled) > 7 or name not in tiled and self.desk.last(space) in self.desk.hand:
            can = can[3:]
        if here:
            can += [("focus", 4), ("shut", 3 + len(here) / 2)]
        else:
            can += [("group", 1.5)] + [("toggle", 1)] * self.grouped(home)
        if name:
            can += [("send", 1), ("float", 1), ("beside", 1)]
        if on and not self.grouped(home):
            can += [("by hand", 1), ("toggle", 1)] + [("group", 1)] * (not single) + [("cover", .8), ("lock", .5)] * (len(tiled) < 7)
        elif on:
            can += [("toggle", 3), ("lock", .5)]
        what = r.choices([one for one, _ in can], [weight for _, weight in can])[0]
        if what == "open": self.open()
        elif what == "burst": self.open(count := r.randint(2, 4), pauses=moments(r, count))
        elif what == "dialog":
            self.dialog()
            if r.random() < .7:
                self.float()
        elif what == "go": self.go(r.randint(1, 3))
        elif what == "focus": self.focus(r.choice(here))
        elif what == "shut": self.shut(r.choice(here))
        elif what == "send": self.send(str(r.randint(1, 3)))
        elif what == "float": self.float()
        elif what == "beside": self.beside()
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
    """Seven windows on a screen: the spiral itself. In tabs all close but
    two: those come back as halves of it, though one was a pixel larger than
    the other when they were small."""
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
        walk.group("w")
        walk.shut("w1", "w2", "w5", "w6", "w7")
        walk.toggle()
        one, other = (desk.boxes()[name] for name in ("w3", "w4"))
        if not near(one[2:], other[2:], 1):
            raise Wrong(f"no halves on {size}: {one}, {other}")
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
            for name in list(desk.windows)[::-1]:
                desk.shut(name)
            steps += one.steps
    return steps


def races(seed):
    """You go to one window, and in the next instant to another, where a
    third one is tiled again: riso-spiral is still busy with the first."""
    r = random.Random(seed)
    with Desk() as desk:
        one = Walk(desk)
        for _ in range(5):
            one.open()
        for _ in range(30):
            moved, first, then = r.sample(one.model.names(one.model.spaces["1"]), 3)
            one.focus(moved)
            one.float()
            room = one.room("1", desk.rest())
            one.said.append(f"{moved} tiled again next to {then}, just after {first}")
            desk.focus(first)
            time.sleep(r.random() * .002)
            desk.command(f'[app_id="^{then}$"] focus; [app_id="^{moved}$"] floating disable')
            one.model.close(moved)
            one.model.open("1", moved, then, room)
            one.check(focus=then)
        return one.steps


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
    # sway waits a second for each window instead of 0.2: this check's own ones
    # may be slow on a busy machine, and it looks whether that was in vain.
    with Desk(wait=1000) as desk:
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


# A dialog that you tiled by hand: the how manieth window it is, of how many,
# and what you do before the theme changes.
KEPT = [(at, count, *keys) for at, count in ((1, 1), (1, 2), (2, 2), (1, 4), (2, 4), (4, 4))
        for keys in ((), ("super r", *"llljj", "super r"), ("super w",), ("super s",))]


def kept(number):
    """It stays where it is, as do the others, with the sizes that you gave
    them, though it would float by a rule that is new to it now. Also when the
    next key comes before riso-spiral had a look at the windows."""
    at, count, *keys = KEPT[number]
    with Desk() as desk:
        def see():
            space, node = desk.at(desk.rest())
            return stands(space), node.get("app_id"), desk.boxes(), [leaf["app_id"] for leaf in leaves(space) if leaf["visible"]]

        def same(what, one, other):
            if one[:2] + one[3:] != other[:2] + other[3:] or any(not near(one[2][name], other[2][name], 1) for name in other[2]):
                raise Wrong(f"a dialog among {count}, {' '.join(keys)}, {what}:\n      {one}\n      {other}")

        one = Walk(desk)
        for n in range(count):
            if n + 1 == at:
                one.dialog()
                one.float()
            else:
                one.open()
        spiral = see()
        desk.press(*keys)
        if len(keys) != 1:
            spiral = see()
        for focus in (f"w{count}", "w1", f"w{at}"):
            desk.focus(focus)
            before = see()
            desk.press("super shift c")
            time.sleep(0.03)
            same("a change of theme", see(), before)
        if not desk.helper:
            raise Wrong("no riso-spiral runs here that could come late")
        desk.focus(f"w{count}")
        desk.rest()
        desk.helper.send_signal(signal.SIGSTOP)
        desk.press("super shift c", "super w")
        desk.helper.send_signal(signal.SIGCONT)
        if count > 1:
            names_now = " ".join(leaf["app_id"] for leaf in leaves(desk.at(desk.rest())[0]))
            if see()[0] != f"T({names_now})" or sorted(names_now.split()) != sorted(spiral[2]):
                raise Wrong(f"a dialog among {count}, a change of theme and SUPER W at once: {see()}")
            desk.press("super e")
            same("a change of theme, SUPER W at once and SUPER E", see(), spiral)
        return one.steps + 5


def remains(how):
    """A window closes, and its neighbour takes its time to draw itself anew:
    for so long sway shows the last picture of the closed one. A drag that
    starts there takes hold of the split around it. That one must not be gone
    yet: sway would crash. In the end a window has the keyboard."""
    with Desk() as desk:
        one = Walk(desk)
        for _ in range(3):
            one.open()
        tree, slow = desk.rest(), desk.windows["w2"]
        split = next(node["id"] for node in every(tree) if any(kid.get("app_id") == "w3" for kid in node["nodes"]))
        x, y, width, height = desk.boxes(tree)["w3"]
        start = x + width * 3 // 4, y + height * 3 // 4
        slow.slow = True
        desk.client.close(desk.windows.pop("w3").parts)
        desk.there({"w1", "w2"})
        time.sleep(0.05)
        desk.client.drag(start, (start[0] + 40, start[1] + 20), (1280, 800), *how)
        desk.client_sync()
        end = time.monotonic() + 0.3
        while time.monotonic() < end:
            if not any(node["id"] == split for node in every(desk.tree())):
                raise Wrong("the split around a closed window is gone while sway still shows that window")
            time.sleep(0.01)
        slow.slow = False
        desk.client.answer(slow)
        tree = desk.rest()
        if desk.at(tree)[1].get("app_id") not in ("w1", "w2"):
            raise Wrong(f"no window has the keyboard: {show(tree)}")
        return one.steps + 1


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
                there.update(desk.new(title=r.choice([None] * 7 + [DIALOG])).name for _ in range(1 if what == "open" else 3))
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
                    print(f"{said[-1] if said else '':18} {show(tree)}")
                there = names(tree)
                space, node = desk.at(tree)
                if space is None:       # sway's own: SUPER V and F on a floating window, then to the scratchpad
                    desk.focus(desk.seen[0])
                    continue
                shown = sorted(leaf["app_id"] for leaf in leaves(space) if leaf["visible"])
                what = r.choice(["open"] * 5 + ["burst"] + ["close"] * 3 + ["rush"] * 5 + ["lock"] + ["drag"] * 6 + ["beside"] * 2 + KEYS + [
                    "super e", "super w", "super s", "super a", "super f", "super b", "super v", "super shift space",
                    "super ctrl space", "super shift minus", "super minus", "super 1", "super 2", "super tab",
                    "super shift 1", "super shift 2", "super shift c"])
                if what == "rush":
                    for pause in moments(r, r.randint(2, 5)):
                        act(there, r.choice(["open"] * 9 + ["close"] * 4 + KEYS + ["super shift space", "super shift 1",
                                             "super shift 2", "super 1", "super 2", "super f", "super e", "super w"]))
                        time.sleep(pause)
                    desk.hand |= {name: "?" for name in there}
                elif what == "drag":
                    if drag := shown and drags(r, space, shown):
                        said.append(f"drag {drag}")
                        desk.drag(*drag)
                elif what == "beside":
                    said.append(what)
                    desk.beside()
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
                        # Of a whole workspace sway makes a new group for it.
                        desk.hand |= {key(one): "?" for one in (*every(space), *every(desk.tree()))}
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
        for _ in range(4):
            one.open()
        # Tiled again, sway puts it at the end of the split it knows: it goes
        # to the window that you were on before.
        one.focus("w2")
        one.focus("w3")
        one.float()
        one.float()
        # The one you are on ends while the launcher is open: a new window goes
        # to the one that takes its room, not to the one you were on before.
        # And without a new window the next key finds the focus on one.
        for more in (1, 0):
            one.focus("w1")
            one.focus(ends := one.model.names(one.model.spaces["1"])[-1])
            tree, panel = desk.rest(), desk.client.panel()
            desk.until(lambda: not any(node["focused"] for node in every(desk.tree())), "the panel has the keyboard")
            one.shut(ends)
            if more:
                last, new = one.model.names(one.model.spaces["1"])[-1], desk.new().name
                desk.until(lambda: new in desk.boxes(), "it opens")
                one.model.open("1", new, last, one.room("1", tree))
                one.check()
            desk.client.close_panel(panel)
            desk.press("super r", "super r")
            one.check()
        one.beside()
        # All of a workspace picked with SUPER A: one more column, as sway does
        # it, and not a split with the window that you were on.
        one.go(2)
        one.open()
        first = desk.seen[0]
        one.open()
        second = desk.seen[0]
        one.focus(first)
        one.open()
        one.focus(second)
        desk.press("super a")
        kids = [key(kid) for kid in spaces(desk.rest())["2"]["nodes"]]
        new = desk.new().name
        desk.until(lambda: new in desk.boxes(), "it opens")
        after = spaces(desk.rest())["2"]
        if [key(kid) for kid in after["nodes"]] != kids + [new]:
            raise Wrong(f"not a column beside all that was picked with SUPER A: {kids}, then {text(after)}")
        # A split that is sent as a whole stays as you made it, also where a
        # new one would go the other way.
        desk.focus(first)
        desk.press("super a", "super shift 4")
        sent = spaces(desk.rest())["4"]
        if sent["layout"] != "splitv" or [key(kid) for kid in sent["nodes"]] != [first, "w8"]:
            raise Wrong(f"a split that was sent is not what it was: {text(sent)}")
        count += one.steps + 2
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
        for letter in "ws":
            one.group(letter)
            one.open()
            one.open(2)
            one.front()
            one.toggle()
            one.shut(*one.model.names(one.model.spaces["1"])[4:])
        # Under the launcher, one at a time and many in one instant.
        one.focus(one.model.names(one.model.spaces["1"])[0])
        panel = desk.client.panel()
        desk.until(lambda: not any(node["focused"] for node in every(desk.tree())), "the panel has the keyboard")
        one.said.append("under a panel")
        one.open()
        one.open(4)
        desk.client.close_panel(panel)
        one.check()
        one.shut(*one.model.names(one.model.spaces["1"])[4:])
        one.lock(random.Random(1))
        one.shut(*one.model.names(one.model.spaces["1"])[3:])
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
    # The moment after a window closed, while its split is still there. SUPER E
    # is for the windows as you see them; and one that opens then is drawn
    # once, at its place, though that split went the other way.
    with Desk() as desk:
        one = Walk(desk)
        for _ in range(3):
            one.open()
        desk.shut("w3")
        one.model.close("w3")
        one.model.spaces["1"] = one.model.flip(one.model.spaces["1"], "w2")
        desk.press("super e")
        one.check(focus="w2")
        one.open()
        one.toggle()
        tree = desk.rest()
        desk.shut("w4")
        one.model.close("w4")
        time.sleep(0.05)
        new = desk.new().name
        desk.until(lambda: new in desk.boxes(), "it opens")
        one.model.open("1", new, "w2", one.room("1", tree))
        one.check(focus=new)
        if len(desk.drawn()[new]) != 1:
            raise Wrong(f"{new} was drawn at {desk.drawn()[new]}")
        count += one.steps
    # sway loses count when a window that fills the screen is resized with the
    # mouse while another waits behind it: all sizes there are endless then.
    # riso-spiral keeps out of it, and tabs show the windows again.
    with Desk() as desk:
        for name in ("w1", "w2", "w3"):
            desk.new()
            desk.until(lambda: name in names(desk.tree()), "it opens")
            desk.rest()
            if name == "w2":
                desk.press("super f")
        desk.drag("size", "w2", "w2", (20, 140))
        desk.press("super f")
        time.sleep(0.2)
        if max(abs(size) for room in desk.boxes().values() for size in room) < 1 << 24:
            desk.rest()                 # a sway that can do it
        else:
            desk.new()
            desk.there({"w1", "w2", "w3", "w4"})
            desk.press("super shift h", "super shift l")
            time.sleep(0.2)
            if any(node["nodes"] for node in spaces(desk.tree())["1"]["nodes"]):
                raise Wrong(f"splits where sway has lost count: {show(desk.tree())}")
        desk.press("super w")
        desk.until(lambda: all(100 < size < 1300 for room in desk.boxes().values() for size in room[2:]), "tabs show them all")
        count += 7
    # One that filled the screen goes to the scratchpad, another fills it, and
    # you click at its edge: sway 1.10 gives the focus to the hidden one, and
    # says that no workspace has it. riso-spiral lives through that.
    with Desk() as desk:
        one = Walk(desk)
        one.open()
        desk.press("super f", "super shift minus")
        one.model.close("w1")
        one.open()
        desk.press("super f")
        desk.beside()
        desk.rest()
        count += one.steps
    return count


# Two windows and then one, two or three in one instant; the focus on one of
# them; that one moved, twice. It is where a window has a share of its row that
# it got when it was one of three. All of these, not only those a walk comes by.
PLANS = [[step for focus in focuses for move in "hjkl" for step in (
              "open", "open", *more, *focus, "super shift " + move, "super shift " + move, "clear")]
         for more in (["open"], ["open", "open"], ["burst"]) for focuses in ([[], ["super k"]], [["super h"], ["super l"]])]


def plans(number):
    return twins(number, PLANS[number])


def twins(seed, plan=None):
    """The same walk of keys here and in a sway without riso-spiral, where the
    splits are made by hand: the windows come to lie at the same places."""
    r, said = random.Random(seed), []
    with Desk() as desk, Desk(helper=None, native=True) as plain:
        def tabs(space, node):
            """Is it a tab? A window dropped on a title bar makes some."""
            return any(node in one["nodes"] and one["layout"] in GROUPS for one in every(space))

        def bar(space, node):
            """Is there a bar with one tab over the group that it is in?"""
            return any(node in list(every(one)) and one["layout"] in GROUPS and len(one["nodes"]) == 1 for one in every(space))

        def tidy():
            """What closing and moving leave behind goes there too, and the
            focus goes from a split or a workspace on to a window."""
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
            if space["nodes"] and space["layout"] in GROUPS:
                # Tabs that the workspace is itself become a group in it.
                one = f"[con_id={space['nodes'][0]['id']}]"
                there, back = ([], []) if node is space else (
                    ["mark --add y", f"{one} focus parent"], ["[con_mark=y] focus", "unmark y"])
                plain.command("; ".join([*there, f"layout split{way(box(space))}", *back,
                                         f"{one} layout {space['layout'].replace('stacked', 'stacking')}"]))
            plain.read_events()
            tree = plain.tree()
            space, node = plain.at(tree)
            last = next((name for name in plain.seen if name in names(tree)), None)
            if (node["type"] == "con" and node["nodes"] and last and last not in names(node)
                    or node is space and leaves(space) and space["name"] != plain.whole):
                plain.focus(plain.last(node))
            for space in spaces(plain.tree()).values():
                only = space["nodes"][0] if len(space["nodes"]) == 1 and space["layout"] in ("splith", "splitv") else None
                if only and not only["nodes"] and only["app_id"] not in plain.hand:
                    plain.command(f"[con_id={only['id']}] split {way(box(only))}")

        def opens(name):
            """By hand what riso-spiral does: a split of the window you are
            on, the way it fits. The only window counts as that one."""
            space, node = plain.at(plain.rest())
            at = leaves(space)[0] if node is space and len(leaves(space)) == 1 else node
            split = at["type"] == "con" and not at["nodes"] and at["app_id"] not in plain.hand and not tabs(space, at)
            if split:
                plain.command(f"[con_id={at['id']}] split {way(box(at))}")
            plain.new(name)
            plain.until(lambda: name in plain.boxes(), "it opens")
            if split:
                # sway remembers what share of its row a window had when it was
                # split, for the day it is moved out. riso-spiral lets it
                # forget, so that it gets an equal one: a move does that.
                plain.command(f'[app_id="^{name}$"] mark x; [con_id={at["id"]}] move container to mark x; '
                              f'[app_id="^{name}$"] swap container with con_id {at["id"]}; unmark x')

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

        def pick(there, space, node):
            """What next? One that has the same meaning on both sides."""
            what = r.choice(["open"] * 9 + ["burst"] * 2 + ["close"] * 4 + ["drag"] * 5 + KEYS * 2 + [
                "super a", "super b", "super v", "beside", "wider", "wider", "higher", "higher"] + [
                "super e", "super 1", "super 2", "super shift 1", "super shift 2"] * 2)
            if what in ("open", "burst") and len(there) > (8 if what == "open" else 6):
                what = "close"
            group, whole = bool(node["nodes"]), node is space
            if what == "close":
                return there and what
            if what == "drag":
                return there and drags(r, space, there)
            if what in ("open", "burst"):       # all of a workspace: sway takes it for this or that
                return not (whole and len(leaves(space)) > 1) and what
            if what in ("super shift 1", "super shift 2"):      # what sway makes of a group has no twin (see `waits`)
                return not (group or whole) and what
            if what in ("super b", "super v", "super e"):       # from tabs to the spiral is riso-spiral's own
                return not (group or whole or node["type"] != "con"
                            or what == "super e" and (tabs(space, node) or bar(space, node))) and what
            return what

        try:
            for step in plan or range(STEPS):
                tree = same()
                if os.environ.get("TRACE"):
                    print(f"{said[-1] if said else '':14} {show(desk.tree()):60}   {show(tree):50} "
                          f"{[box[2:] for box in desk.boxes().values()]} {[box[2:] for box in plain.boxes().values()]}")
                space, node = plain.at(tree)
                there = sorted(names(space))
                what = step if plan else pick(there, space, node)
                if not what:
                    continue
                said.append(what if isinstance(what, str) else f"drag {what}")
                if what in ("open", "burst"):
                    desk.read_events()
                    desk.came, all_of_them = [], names(tree)
                    for _ in range(1 if what == "open" else 3):
                        all_of_them.add(desk.new().name)
                    desk.there(all_of_them)
                    desk.read_events()
                    for name in desk.came:
                        opens(name)
                    plain.count = desk.count
                elif what in ("close", "clear"):
                    gone = [r.choice(there)] if what == "close" else there
                    for one in (desk, plain):
                        one.shut(*gone)
                elif not isinstance(what, str):
                    for one in (desk, plain):
                        one.drag(*what)
                else:
                    if what in ("super b", "super v") or what == "super e" and any(
                            len(one["nodes"]) == 1 and one["nodes"][0]["id"] == node["id"] for one in every(space)):
                        for one in (desk, plain):
                            one.hand[node["app_id"]] = "?"
                    for one in (desk, plain):
                        if what == "beside":
                            one.beside()
                        elif what in ("wider", "higher"):
                            one.press("super r", *({"wider": "l", "higher": "j"}[what] * 3), "super r")
                        elif one is plain and what[:-1] == "super shift " and what[-1] in "12":
                            send(what[-1])
                        else:
                            one.press(what)
            same()
        except Wrong as error:
            raise Wrong(f"twins {seed}, step {len(said)}: {error}\n      after: {', '.join(said[-12:])}") from None
    return len(said)


def peeks(seed):
    """Tabs and a stack are only another look at the windows. On one desk you
    go into them, close some, move one, open others and come back; on the
    other you came back at once and do the same where they stand. Then they
    lie at the same places, with the sizes that you gave them by hand."""
    r, said, count = random.Random(seed), [], 0

    def tabs(space):
        return [one for one in every(space) if one["layout"] in GROUPS]

    def see(desk):
        """How they stand, where, which of them you see, and who has the
        keyboard; and if one is not larger than what a size can be set to. A tab
        that is a split counts as new to sway when it is made again: then
        another one of these tabs may be in front."""
        tree = desk.rest()
        space, node = desk.at(tree)
        fronts = not any(kid["nodes"] for one in tabs(space) for kid in one["nodes"])
        return (stands(space), {leaf["app_id"]: box(leaf) for leaf in leaves(space)},
                [leaf["app_id"] for leaf in leaves(space) if leaf["visible"] and fronts], node.get("app_id")), any(
                    box(one)[2] <= 100 or box(one)[3] <= 60 for one in every(space) if one is not space)

    def same(one, other, what, by=5, seen=True):
        """What was measured to a pixel in a small room may be some more off
        in a large one."""
        if (one[0] != other[0] or seen and one[2] != other[2] or one[3] != other[3]
                or not all(near(one[1][name], other[1][name], by) for name in one[1])):
            raise Wrong(f"{what}:\n      {one}\n      {other}")

    with Desk() as desk, Desk() as other:
        def do(what, *words, on=(desk, other)):
            """The same on both, or on one. New windows have the same names."""
            said.append(" ".join(map(str, (what, *words))))
            for one in on:
                if what == "open":
                    one.there(names(one.tree()) | {one.new().name})
                elif what == "trade":           # of a command sway tells nobody: a key does
                    one.command(f'[app_id="^{words[0]}$"] mark x; [app_id="^{words[1]}$"] swap container with mark x; unmark x')
                    one.press("super r", "super r")
                else:
                    {"close": one.shut, "focus": one.focus, "press": one.press, "drag": one.drag}[what](*words)
                one.rest()

        def step():
            """Any windows, moved about and resized by hand."""
            space, node = desk.at(desk.rest())
            there = [leaf["app_id"] for leaf in leaves(space)]
            what = r.choice(["open"] * 5 + ["size"] * 5 + ["move", "drag"] * 2 + ["close", "hand", "turn"])
            if len(there) < 2 or what == "open" and len(there) < 7:
                do("open")
            elif what == "close" or what in ("open", "hand") and len(there) > 6:
                do("close", there.pop(r.randrange(len(there))))
                do("focus", r.choice(there))    # which one it goes to depends on where you were
            elif what == "hand" and node.get("app_id"):
                for one in (desk, other):
                    one.hand[node["app_id"]] = "?"
                do("press", "super " + r.choice("bv"))
                do("open")
            elif what == "size":
                do("press", "super r", *["hjkl"[r.randrange(4)]] * r.randint(1, 6), "super r")
            elif what == "drag" and (drag := drags(r, space, [leaf["app_id"] for leaf in leaves(space) if leaf["visible"]])):
                do("drag", *drag)
            elif what in ("move", "turn"):
                do("press", "super e" if what == "turn" else r.choice(KEYS))
            (one, one_small), (two, two_small) = see(desk), see(other)
            if one_small or two_small:
                do("close", *one[1])
            else:
                same(one, two, "two desks and the same steps")

        def peek():
            """There and back at once on the other desk, then all the rest."""
            space, node = desk.at(desk.rest())
            into = ["super " + key for key in r.choice(("w", "s", "sw", "wsw"))]
            (before, small), times = see(other), r.choice((1, 1, 4))
            for _ in range(times):
                do("press", *into, "super e", on=[other])
            # A bar with one tab left does not come back (see `BARS`).
            if not small and not any(len(one["nodes"]) == 1 for one in tabs(space)):
                # With four side by side half a pixel falls this way or that.
                even = max([len(one["nodes"]) for one in every(space) if len(one["nodes"]) in (4, 6, 8)], default=0)
                same(before, see(other)[0], "into tabs and back", by=1 + even * times)
            do("press", *into, on=[desk])
            # Some close, then one tab changes places with the next, then some
            # open next to one of them.
            there = [leaf["app_id"] for leaf in leaves(space)]
            gone = r.sample(there, min(r.choice((0, 0, 1, 2)), len(there) - 1))
            there = [name for name in there if name not in gone]
            if gone:
                do("close", *gone)
                do("focus", r.choice(there))
            lone = any(len(one["nodes"]) == 1 for one in tabs(other.at(other.rest())[0]))
            trade = r.random() < .3 and len(there) > 1
            if trade:
                at = r.randrange(len(there) - 1)
                do("focus", there[at])
                do("press", "super shift l" if into[-1] == "super w" else "super shift j", on=[desk])
                do("trade", there[at], there[at + 1], on=[other])
            if r.random() < .5:
                do("focus", r.choice(there))
                for _ in range(r.randint(1, 2)):
                    _, _, width, height = other.boxes()[other.at(other.rest())[1]["app_id"]]
                    if abs(width - height) > 8:     # else either side will do
                        do("open")
            do("press", "super e", on=[desk])
            (one, one_small), (two, two_small) = see(desk), see(other)
            small, left = small or one_small or two_small, tabs(other.at(other.tree())[0])
            # sway keeps tabs with one left, this does not. And when tabs are all
            # that is left, SUPER E is to leave them.
            if not (small or lone or two[0][0] in "TS"):
                # To close or to trade one may bring another of some tabs to the front.
                same(one, two, "in tabs, and where they stand", seen=not (gone or trade))
            # Once in tabs all of it stands in a group of its own. Where one
            # window was left alone in between that one is gone: then a drop
            # at the edge and a move out of the row find one place less.
            around = {(space["layout"], [bool(kid["nodes"]) for kid in space["nodes"]] == [True])
                      for space, _ in (one.at(one.tree()) for one in (desk, other))}
            if small or left or len(around) > 1:
                do("close", *one[1])
            else:
                for name in r.sample(sorted(one[1]), len(one[1])):
                    do("focus", name)               # where a move goes depends on where you were

        try:
            for _ in range(max(1, STEPS // 8)):
                for _ in range(r.randint(4, 12)):
                    step()
                space, node = desk.at(desk.rest())
                own = [kid["app_id"] for one in every(space) if one["layout"] in ("splith", "splitv") for kid in one["nodes"] if kid.get("app_id")]
                if not own or stands(space)[0] in "TS":     # nothing, or tabs around it all
                    continue
                if node.get("app_id") not in own:
                    do("focus", own[0])
                peek()
                count += 1
        except Wrong as error:
            raise Wrong(f"peeks {seed}: {error}\n      after: {', '.join(said[-14:])}") from None
    return count


def groups(_):
    """What the random walks of `peeks` seldom come to."""
    def new(desk, count=1):
        for _ in range(count):
            desk.there(names(desk.tree()) | {desk.new().name})
            desk.rest()

    def split(desk, *keys):
        """The window you are on, by hand, and what is pressed after it."""
        desk.hand[desk.at(desk.tree())[1]["app_id"]] = "?"
        for key in keys:
            desk.press("super " + key)
            desk.rest()

    with Desk() as desk:
        def now(what, want, focus):
            space, node = desk.at(desk.rest())
            if (stands(space), node.get("app_id")) != (want, focus):
                raise Wrong(f"{what}: {stands(space)} with {node.get('app_id')} in front, not {want} with {focus}")

        # Tabs of your own for the second window, and one more in them. All of
        # it in tabs, and one more there: it goes to its neighbour's tabs.
        new(desk, 2)
        split(desk, "b", "w")
        new(desk)
        now("tabs inside the spiral", "H(w1 T(w2 w3))", "w3")
        before = desk.boxes()
        desk.press("super w")
        now("SUPER W", "T(w1 w2 w3)", "w3")
        desk.focus("w2")
        new(desk)
        now("one more next to w2", "T(w1 w2 w4 w3)", "w4")
        desk.press("super e")
        now("SUPER E", "H(w1 T(w2 w4 w3))", "w4")
        after = desk.boxes()
        if any(not near(after[name], before[name], 1) for name in before) or after["w4"] != after["w2"]:
            raise Wrong(f"tabs inside the spiral came back as {after}, not {before}")
        # In front comes the tab you were on last, not one that w4 traded
        # places with on its way.
        desk.press("super w")
        desk.shut("w4")
        now("SUPER W, and w4 closed", "T(w1 w2 w3)", "w2")
        # Two workspaces in tabs at once: each comes back as it stood.
        for space, letter, three in ((2, "w", "w5 w6 w7"), (3, "s", "w8 w9 w10")):
            first, *pair = three.split()
            desk.press(f"super {space}")
            new(desk, 3)
            desk.press("super e")
            now("a pair turned", f"H({first} H({' '.join(pair)}))", pair[1])
            desk.press("super " + letter)
        desk.press("super e")
        now("the last one that went into tabs", "H(w8 H(w9 w10))", "w10")
        desk.press("super w", "super 2", "super e")
        now("the first one", "H(w5 H(w6 w7))", "w7")

    # A split in one of your own tabs has less room than they have, by their
    # title bars: it comes back with the sizes it had.
    for letter, tabs in ("w", "T"), ("s", "S"):
        with Desk() as desk:
            new(desk, 2)
            split(desk, "b", letter)
            new(desk)
            split(desk, "v")
            new(desk)
            desk.press("super r", *"kkkkkk", "super r")
            now("a split in a tab", f"H(w1 {tabs}(w2 V(w3 w4)))", "w4")
            before = desk.boxes()
            for _ in range(3):
                desk.press("super w", "super e")
                now("SUPER W and E", f"H(w1 {tabs}(w2 V(w3 w4)))", "w4")
            # Picked with SUPER A, it alone goes into tabs in that tab and back.
            desk.press("super a", "super w")
            now("SUPER A and W", f"H(w1 {tabs}(w2 T(w3 w4)))", None)
            desk.press("super e")
            now("SUPER E", f"H(w1 {tabs}(w2 V(w3 w4)))", None)
            after = desk.boxes()
            if any(not near(after[name], before[name], 1) for name in before):
                raise Wrong(f"a split in a tab came back as {after}, not {before}")
    # Three side by side, and one of them very wide: on the way back no other
    # one may get too narrow in between, or sway leaves out what comes after.
    for wide in "w1", "w3":
        with Desk() as desk:
            new(desk, 3)
            desk.press("super shift l")
            desk.rest()
            desk.focus(wide)
            desk.press("super r", *"l" * 24, "super r")
            now("one very wide", "H(w1 w2 w3)", wide)
            before = desk.boxes()
            desk.press("super w", "super e")
            now("SUPER W and E", "H(w1 w2 w3)", wide)
            after = desk.boxes()
            if any(not near(after[name], before[name], 1) for name in before):
                raise Wrong(f"a wide one came back as {after}, not {before}")
    # Six title bars in a stack leave a room that is still a bit higher than
    # wide: a window that comes from elsewhere goes under the last one there.
    with Desk() as desk:
        new(desk, 2)
        split(desk, "b", "s")
        new(desk, 5)
        split(desk, "b")
        new(desk)
        desk.press("super r", *"llllllllllll", "super r", "super 2")
        desk.rest()
        new(desk)
        desk.press("super shift 1", "super 1")
        now("one sent into a split in a stack", "H(w1 S(w2 w3 w4 w5 w6 H(w7 V(w8 w9))))", "w9")

    # A window that was in tabs, and is moved out of its split later, gets as
    # much of the row as one that never was in them.
    for last in ("w1", "w5"):
        with Desk() as desk, Desk() as other:
            for there in (desk, other):
                new(there, 5)
                there.focus(last)
            desk.press("super w", "super e")
            for name, way_out in (("w4", "h"), ("w2", "l")):
                for there in (desk, other):
                    there.rest()
                    there.focus(name)
                    there.press("super shift " + way_out)
                    there.rest()
                one, two = desk.boxes(), other.boxes()
                if any(not near(one[key], two[key], 3) for key in two):
                    raise Wrong(f"{name} moved out of its split, with {last} in front of the tabs before: {one}, not {two}")

    # sway keeps a share of the width and one of the height for each window and
    # each split. The one that does not count where they stand counts when they
    # move out: SUPER E leaves none, not from before the tabs (here one narrow
    # window gives its width to a split), and not from while it was at work.
    for name, steps, want, way in (
            ("w3", [2, "w1", *"h" * 20, "e", "w2", 1, "w1", 1, "w3", "w e", "close w2", "shift l"], "H(w4 w1 w3)", 2),
            ("w4", [4, *"k" * 6, "w e", "shift j"], "H(w1 V(w2 w3 w4))", 3)):
        with Desk() as desk:
            for step in steps:
                if isinstance(step, int):
                    new(desk, step)
                elif step in names(desk.tree()):
                    desk.focus(step)
                elif step.startswith("close"):
                    desk.shut(step.split()[1])
                elif step in "hk":
                    desk.press("super r", step, "super r")
                else:
                    desk.press(*("super " + key for key in ([step] if "shift" in step else step.split())))
                desk.rest()
            now(f"{name} moved out", want, name)
            row = [box[way] for key, box in desk.boxes().items() if key != "w1" or way == 2]
            if max(row) - min(row) > 2:
                raise Wrong(f"{name} moved out of its split has an old share: {desk.boxes()}")
    return 33


# riso-spiral with a gate in front of one of its functions. While there is one,
# it stops there.
GATED = """
import importlib.machinery, importlib.util, os, time
loader = importlib.machinery.SourceFileLoader("spiral", {helper!r})
spiral = importlib.util.module_from_spec(importlib.util.spec_from_loader("spiral", loader))
loader.exec_module(spiral)
owner = spiral if hasattr(spiral, {place!r}) else spiral.Spiral
behind = getattr(owner, {place!r})
def gated(*these):
    if os.path.exists({gate!r}):
        os.rename({gate!r}, {gate!r} + ".here")
        while os.path.exists({gate!r} + ".here"):
            time.sleep(.002)
    return behind(*these)
setattr(owner, {place!r}, gated)
spiral.main()
"""
# Where the gate is: it knows how the windows stand, and not yet what to do;
# it is about to say it to sway; it has said it, and has not looked at what
# came of it. A key with three windows open, what happens meanwhile, how the
# windows stand then, and after SUPER E. The last window has the focus.
LATE = [(place, *scene) for place in ("gather", "run", "look") for scene in (
    ("w", "close w3", "T(w1 w2)", "H(w1 w2)"),
    ("w", "open", "T(w1 w2 w3 w4)", "H(w1 V(w2 H(w3 w4)))"),
    ("s", "close w3", "S(w1 w2)", "H(w1 w2)"),
    ("s", "open", "S(w1 w2 w3 w4)", "H(w1 V(w2 H(w3 w4)))"),
    ("e", "close w3", "H(w1 w2)"),          # out of tabs
    ("e", "open", "H(w1 V(w2 H(w3 w4)))"))] + [
    # One that you are not on: with a move too many the last one would end up
    # on the next screen.
    ("gather", "w", "close w2", "T(w1 w3)", "H(w1 w3)"),
    ("gather", "s", "close w1", "S(w2 w3)", "V(w2 w3)"),
    ("gather", "e", "close w2", "H(w1 w3)"),
    ("gather", "e", "close w1", "V(w2 w3)"),
    # You are on a dialog then, and the keys are not for that one.
    ("run", "w", "dialog", "H(w1 V(w2 w3))"),
    ("run", "e", "dialog", "T(w1 w2 w3)")]


def late(number):
    """A window opens, or one closes, in the same instant as one of the three
    keys: that is for the windows that are there then."""
    place, key, what, *wants = LATE[number]
    with Desk(helper=None) as desk:
        gate, file = desk.dir + "/gate", desk.dir + "/gated.py"
        with open(file, "w") as out:
            out.write(GATED.format(helper=os.path.abspath(HELPER), gate=gate, place=place))
        desk.start_helper(file)
        desk.command("create_output")
        desk.until(lambda: "2" in spaces(desk.tree()), "the second screen has a workspace")
        for _ in range(3):
            desk.there(names(desk.tree()) | {desk.new().name})
            desk.rest()
        if key == "e":
            desk.press("super w")
            desk.rest()
        open(gate, "w").close()
        desk.press("super " + key)
        desk.until(lambda: os.path.exists(gate + ".here"), f"SUPER {key} is at the gate")
        if what in ("open", "dialog"):
            desk.there(names(desk.tree()) | {desk.new(title=DIALOG if what == "dialog" else None).name})
        else:
            desk.shut(what.split()[1])
        os.remove(gate + ".here")
        for want in wants:
            if want is not wants[0]:
                desk.press("super e")
            try:
                desk.until(lambda: stands(desk.at(desk.tree())[0]) == want, want)
            except Wrong as error:
                raise Wrong(f"SUPER {key}, and then {what}, at {place}: {error}\n      {show(desk.tree())}") from None
            desk.rest()
    return 1 + len(wants)


# Tabs or a stack around all there is, whoever made them, and the way out: a
# number of windows that open, keys (with SUPER), or what there must be then.
BARS = (
    # On an empty workspace SUPER W is for the windows to come.
    ["w", 3, "T(w1 w2 w3)", "s", "S(w1 w2 w3)", "e", "H(w1 V(w2 w3))", 1, "H(w1 V(w2 H(w3 w4)))"],
    ["s", 2, "S(w1 w2)", "e", "H(w1 w2)", 1, "H(w1 V(w2 w3))"],
    ["s", 1, "e", 2, "H(w1 V(w2 w3))"],
    ["w", "e", 2, "H(w1 w2)"],
    ["w", 2, "close w1", "close w2", 2, "H(w3 w4)"],
    # Of two windows one is dropped on the title bar of the other.
    [2, "drop w2 w1", "T(w1 w2)", "e", "H(w1 w2)", 1, "H(w1 V(w2 w3))"],
    [2, "drop w2 w1", "close w1", "close w2", 2, "H(w3 w4)"],
    # The windows open while the launcher has the keyboard, or behind the lock.
    ["w", "panel", 2, "e", "H(w1 w2)", "panel", 1, "H(w1 V(w2 w3))"],
    ["w", "lock", 2, "lock", "T(w1 w2)", "e", "H(w1 w2)"],
    # A tab holds a split, and the other tabs close: a bar with one tab. It
    # goes with the first of the three keys.
    [2, "w", "v", 1, "close w1", "T(V(w2 w3))", "e", "V(w2 w3)", "e", "H(w2 w3)"],
    [2, "w", "v", 1, "close w1", "w", "T(w2 w3)", "e", "V(w2 w3)"],
    [2, "w", "v", 1, "close w1", "s", "S(w2 w3)", "e", "V(w2 w3)"],
    # From that split you pick the tabs around it.
    [2, "w", "v", 1, "a", "a", "e", "H(w1 V(w2 w3))"],
    # The keys come before riso-spiral had a look at the windows.
    ["w", "wait", 2, "e", "wait", "H(w1 w2)"],
    # On another screen they are left alone until you go there: the way out
    # takes the focus along, and the mouse with it.
    ["screen", 1, "2", "w", "1", 1, "shift 2", "own 2 tabbed", "2", 1, "T(w2 w3)", "e", "H(w2 w3)"],
    # A dialog that you tiled by hand is alone in them, or in a split of yours,
    # when the theme changes.
    ["s", "dialog", "shift c", 1, "S(w1 w2)"],
    [1, "dialog", "b", "shift c", 1, "H(w1 H(w2 w3))"],
)


def bars(number):
    """No bar is there to stay: what SUPER E and the other two make of it."""
    said, panel, waits = [], None, False
    with Desk() as desk:
        for step in BARS[number]:
            said.append(str(step))
            what, *those = str(step).split()
            if isinstance(step, int):
                for _ in range(step):
                    desk.there(names(desk.tree()) | {desk.new().name})
                    waits or desk.rest()
            elif "(" in step:
                space, node = desk.at(desk.rest())
                last = max(names(space), key=lambda name: int(name[1:]))
                if (stands(space), node.get("app_id") or [leaf["app_id"] for leaf in leaves(node)][-1]) != (step, last):
                    raise Wrong(f"{text(space)}, not {step} with the focus on {last}\n      after: {', '.join(said)}")
            elif what == "dialog":
                desk.there(names(desk.tree()) | {desk.new(title=DIALOG).name})
                desk.press("super shift space")
                desk.rest()
            elif what == "close":
                desk.shut(*those)
            elif what == "drop":
                desk.drag("title", *those, (93, 4))
            elif what == "panel":
                panel = desk.client.close_panel(panel) if panel else desk.client.panel()
                desk.until(lambda: bool(panel) != any(node["focused"] for node in every(desk.tree())), "the panel has the keyboard, or not")
            elif what == "lock":
                if desk.client.locked:
                    desk.client.unlock_screen()
                else:
                    desk.client.lock_screen()
                    desk.until(lambda: desk.client.locked, "the screen is locked")
            elif what == "screen":
                desk.command("create_output")
                desk.until(lambda: "2" in spaces(desk.tree()), "the second screen has a workspace")
            elif what == "own":
                space, layout = those
                if (own := spaces(desk.rest())[space]["layout"]) != layout:
                    raise Wrong(f"workspace {space} is itself {own}, not {layout}\n      after: {', '.join(said)}")
            elif what == "wait":
                with open(desk.pid_file) as file:
                    os.kill(int(file.read()), signal.SIGCONT if waits else signal.SIGSTOP)
                waits = not waits
            else:
                if what in ("b", "v"):
                    desk.hand[desk.at(desk.tree())[1]["app_id"]] = "?"
                desk.press("super " + step)
                waits or desk.rest()
    return len(said)


def stand_in(tree, event):
    """Beside riso-spiral stands something that answers as sway would with
    these windows open, tells it one event, and breaks off as a sway that has
    crashed does: its socket stays behind. sway 1.10 says at times that no
    workspace has the focus: riso-spiral goes on, and ends without a word."""
    with tempfile.TemporaryDirectory(prefix="spiral.") as folder, socket.socket(socket.AF_UNIX) as door:
        FOLDERS.append(folder)
        door.bind(folder + "/sway")
        door.listen()
        door.settimeout(PATIENCE)
        helper = subprocess.Popen([sys.executable, HELPER], env=dict(os.environ, SWAYSOCK=folder + "/sway"),
                                  stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        answers = {0: [{"success": True}], 2: {"success": True}, 4: tree}

        def frame(kind, body):
            return struct.pack("=6sII", b"i3-ipc", len(body), kind) + body

        def talk():
            """Answers until it has nothing to ask for a while; how often it asked."""
            asked = 0
            while ready := select.select(lines, [], [], 0.3)[0]:
                for line in ready:
                    head = line.recv(14, socket.MSG_WAITALL)
                    if not head:
                        raise Wrong(f"it ended: {helper.communicate()[0]}")
                    _, size, kind = struct.unpack("=6sII", head)
                    if size:
                        line.recv(size, socket.MSG_WAITALL)
                    line.sendall(frame(kind, json.dumps(answers[kind]).encode()))
                    asked += 1
            return asked

        try:
            lines = [door.accept()[0] for _ in range(2)]
            talk()
            lines[1].sendall(frame(1 << 31, json.dumps(event).encode()))
            if not talk():
                raise Wrong(f"it did not look after {event}")
            for one in (*lines, door):
                one.close()
            said = helper.communicate(timeout=PATIENCE)[0]
            if helper.returncode or said:
                raise Wrong(f"sway broke off, and it ended with status {helper.returncode}: {said}")
        except (TimeoutError, subprocess.TimeoutExpired):
            raise Wrong("it does not run beside something that answers like sway, or does not end with it") from None
        finally:
            helper.kill()
            helper.wait()


def lives(_):
    """riso session --spiral, the loop that keeps it running, and --spiral-now,
    with which riso restart and an update start it anew."""
    shell, count = os.environ.get("RISO_SH", "sh"), 0
    with Desk(helper=None) as desk:
        os.makedirs(desk.dir + "/risograph", exist_ok=True)
        pid_file = desk.pid_file = desk.dir + "/risograph/spiral.pid"
        riso = [shell, REPO + "/bin/riso", "session"]
        keeper = subprocess.Popen([*riso, "--spiral"], env=desk.env, stdout=desk.log, stderr=desk.log,
                                  stdin=subprocess.DEVNULL, start_new_session=True)

        def running():
            try:
                with open(pid_file) as file:
                    pid = int(file.read())
                with open(f"/proc/{pid}/cmdline") as file:
                    return pid if "riso-spiral" in file.read() else None
            except (OSError, ValueError):
                return None

        def another(pid):
            return running() if running() != pid else None

        def one_of_each():
            return len(desk.ours("bin/riso-spiral")) == len(desk.ours("session --spiral")) == 1

        try:
            pid = desk.until(running, "riso session starts riso-spiral")
            desk.helper = True          # from here on `rest` looks for the mark
            one = Walk(desk)
            one.open(once=False)
            one.open(once=False)
            for how in (signal.SIGKILL, signal.SIGKILL, signal.SIGTERM):
                os.kill(pid, how)
                pid = desk.until(lambda: another(pid), "a killed riso-spiral is back")
                one.open(once=False)
                count += 1
            again = subprocess.run([sys.executable, HELPER, desk.dir + "/other"], env=desk.env, timeout=5, capture_output=True)
            if again.returncode != 3 or os.path.exists(desk.dir + "/other") or running() != pid:
                raise Wrong(f"a second riso-spiral ran beside the first: status {again.returncode}")
            # Stopped, the keeper too: no mark stays, and windows open in columns.
            os.kill(keeper.pid, signal.SIGSTOP)
            os.kill(pid, signal.SIGTERM)
            desk.until(lambda: not running(), "it ends")
            if desk.marks():
                raise Wrong(f"its mark stays when it ends: {desk.marks()}")
            tree = desk.tree()
            row = next(node["id"] for node in every(tree) if any(kid["focused"] for kid in node["nodes"]))
            new = desk.new().name
            desk.until(lambda: new in desk.boxes(), "a window opens without it")
            if not any(node["id"] == row and any(kid.get("app_id") == new for kid in node["nodes"]) for node in every(desk.tree())):
                raise Wrong(f"without it that is no column: {show(desk.tree())}")
            desk.shut(new)
            os.kill(keeper.pid, signal.SIGCONT)
            pid = desk.until(lambda: another(pid), "it is back")
            one.open(once=False)
            # Started anew while it runs, and when nothing of it does any more.
            for left in (True, False):
                if not left:
                    for old in desk.ours("session --spiral") + desk.ours("bin/riso-spiral"):
                        os.kill(old, signal.SIGKILL)
                    desk.until(lambda: not desk.ours("-spiral"), "nothing of it runs")
                subprocess.run([*riso, "--spiral-now"], env=desk.env, timeout=10, check=True)
                pid = desk.until(lambda: another(pid), "it is started anew")
                desk.until(one_of_each, "one runs, and one keeps it running")
                one.open(once=False)
            # What only some versions of sway do, told by something else.
            stand_in(desk.rest(), {"change": "focus", "old": None, "current": None})
            count += 1
            # sway ends: both end.
            desk.helper = None
            try:
                desk.command("exit")
            except Wrong:
                pass                    # it left without an answer
            desk.until(lambda: not desk.ours("-spiral"), "all of it ends with sway")
            for log in ("/log", "/state/risograph/shell.log"):
                with open(desk.dir + log, errors="replace") as file:
                    if "== riso-spiral" in (said := file.read()):
                        raise Wrong("it broke off: " + said[said.index("== riso-spiral"):][:600])
            count += 6
        finally:
            desk.helper = None
            for left in desk.ours("session --spiral") + desk.ours("bin/riso-spiral"):
                os.kill(left, signal.SIGKILL)
            keeper.wait()
    return count


def given_up(python):
    """One that cannot run is given up. That is said once, in the log and in
    a notice as soon as there is a shell to show it. Its mark goes, windows
    open in columns, and its keys do what sway has for them, until it runs
    again."""
    shell = shutil.which(os.environ.get("RISO_SH", "sh"))
    with Desk(helper=None) as desk, tempfile.TemporaryDirectory(prefix="spiral.") as home:
        FOLDERS.append(home)
        os.mkdir(home + "/bin")
        shutil.copy(REPO + "/bin/riso", home + "/riso")
        with open(home + "/riso-spiral", "w") as file:
            file.write("raise SystemExit(1)\n")
        # The shell answers the second time only; a notice is written down.
        for name, body in (("qs", f'echo "$*" >>{home}/asked; [ "$(cat {home}/asked | wc -l)" -gt 1 ]'),
                           ("notify-send", f'printf "%s\\n" "$*" >>{home}/told')):
            with open(f"{home}/bin/{name}", "w") as file:
                file.write(f"#!{shell}\n{body}\n")
            os.chmod(f"{home}/bin/{name}", 0o755)
        if not python:                  # a PATH with all it calls but python3
            for tool in ("dirname", "readlink", "mkdir", "date", "sleep", "cat", "id", "wc", "swaymsg"):
                os.symlink(shutil.which(tool), f"{home}/bin/{tool}")
        said = "failed 5 times" if python else "needs python3"
        env = dict(desk.env, PATH=home + "/bin" + (":" + desk.env["PATH"]) * python)
        log, told = (lambda name=name: open(name).read() if os.path.exists(name) else ""
                     for name in (desk.dir + "/state/risograph/shell.log", home + "/told"))

        def opens(count):
            for _ in range(count):
                there = names(desk.tree()) | {desk.new().name}
                desk.there(there)
            return desk.rest()

        def now(what, want):
            desk.until(lambda: text(spaces(desk.tree())["1"]).replace("*", "") == want, f"{what}: {want}")

        opens(2)
        desk.command(f"[con_id={desk.at(desk.tree())[1]['id']}] mark --add {BELOW}")
        keeper = subprocess.Popen([shell, home + "/riso", "session", "--spiral"], env=env, stdout=desk.log, stderr=desk.log,
                                  stdin=subprocess.DEVNULL, start_new_session=True)
        try:
            desk.until(lambda: said in log() and not desk.marks(), "it is given up, and its mark is gone", 10)
            opens(1)
            now("a window without it", "H(w1 w2 w3)")
            desk.until(told, "a notice says so", 10)
            for key, want in (("w", "H(T(w1 w2 w3))"), ("s", "H(S(w1 w2 w3))"), ("e", "H(H(w1 w2 w3))"), ("e", "H(V(w1 w2 w3))")):
                desk.press("super " + key)
                now("SUPER " + key, want)
            if log().count(said) != 1 or told().count("Windows open in columns") != 1 or said not in told():
                raise Wrong(f"not said once: {said}\n      {log()[-400:]}\n      {told()}")
            # It can run again: from then on the keys are its own.
            shutil.copy(HELPER, home + "/riso-spiral")
            subprocess.run([shell, home + "/riso", "session", "--spiral-now"], env=dict(env, PATH=desk.env["PATH"]), timeout=10, check=True)
            desk.until(desk.marks, "it runs again")
            desk.shut("w1", "w2", "w3")
            opens(3)
            now("a window with it", "H(w4 V(w5 w6~_spiral_beside))")
            desk.press("super w")
            now("SUPER w", "H(T(w4 w5 w6))")
            desk.press("super e")
            now("SUPER e", "H(H(w4 V(w5 w6~_spiral_beside)))")
            try:
                desk.command("exit")
            except Wrong:
                pass                    # it left without an answer
            desk.until(lambda: not desk.ours("riso"), "all of it ends with sway")
        finally:
            for left in desk.ours("riso"):
                os.kill(left, signal.SIGKILL)
            keeper.wait()
    return 12


PARTS = {
    "opens": [(screen, SCREENS), (two, [0]), (bursts, range(FROM, FROM + 8)), (races, range(FROM, FROM + 4)),
              (walk, range(FROM, FROM + WALKS))],
    "rest": [(wild, range(FROM, FROM + WALKS))],
    "waits": [(waits, [0])],
    "keys": [(plans, range(len(PLANS))), (twins, range(FROM, FROM + WALKS)), (groups, [0]), (bars, range(len(BARS))),
             (late, range(len(LATE))),
             (peeks, range(FROM, FROM + WALKS))],
    "holds": [(kept, range(len(KEPT))), (remains, [("left", True), ("left", False), ("right", True)]),
              (still, range(FROM, FROM + WALKS))],
    "lives": [(lives, [0]), (given_up, [True, False])],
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
    signal.signal(signal.SIGINT, lambda *_: os._exit(130))      # the others end with this one
    bad, runs, steps = (dict.fromkeys(parts, 0) for _ in range(3))
    # Forked, so that each is a child of this one and ends with it.
    with ProcessPoolExecutor(JOBS, multiprocessing.get_context("fork"), not_alone) as pool:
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
