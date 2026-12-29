# Risograph

IFoundThatX's desktop for hacking on camera: [sway](https://swaywm.org) and
a [Quickshell](https://quickshell.org) shell, made for the Parrot (or Kali)
VM that records the CTF videos, and dressed like the writeups site: paper
and ink, hard offset shadows, rubber stamps, terminal title bars with three
dots.

Everything on screen is about the box you are on. Set it once and the bar,
the desk, the terminals, the prompt, tmux and the screenshot folder all know
its address, its name and how long you have been at it.

![Three terminals: riso target and flags on the left, extractPorts and Hack The Box's machines on the right](docs/terminals.png)

## What is on screen

![The desk in the light theme: the box's name as a big stamp, its case file and the clock](docs/desk.jpg)

- **The bar.** The persona's red X stamp (a click opens the launcher),
  workspaces, the box in the middle (name, RHOST, difficulty stamp, time on
  the box, USER and ROOT stamps as they fall; a click opens the target
  panel), your LHOST (the VPN address first: `tun`, `wg`; a click copies
  it), REC and Quiet when they are on (a click stops the recording or lets
  the notifications through), the date, the clock and the power button. Under
  the pointer, LHOST, REC and Quiet show what a click does. On a small
  screen the date and LHOST's interface make room for the box.
- **The desk.** On an empty workspace, the case card: the box's name, its
  folder, LHOST, the clock and how long each flag took, or the persona and
  the first keys when no box is set. Tiled windows cast the site's 6px hard
  shadow, cyan under the focused one, with one 16px gutter between them and
  around them. A floating window casts none: the shadows are drawn on the
  wallpaper, under every window, and sway does not tell when one is dragged.
- **Windows.** They open in a spiral, as in Omarchy. A new one takes half of
  the window you are on: beside it when that one is wider than high, under it
  when not. When one closes, its neighbour takes the room back and the others
  stay where they are. `SUPER B` or `V` picks the side of the next one by
  hand; `SUPER W` puts them all in tabs, `SUPER S` in a stack, and `SUPER E`
  gives each its place back, with the size it had. No window is too small to
  be halved: at 1280x800 the seventh terminal has one line left, so take the
  next workspace before that.
- **Panels.** Target (`SUPER T`), launcher (`SUPER Space`), the key sheet
  (`SUPER F1`), looks (`SUPER Shift W`), session (`SUPER Shift E`). All of
  them work from the keyboard; `Esc` closes. The launcher marks the letters
  that matched, and finds *Configuración* when you type `configuracion`.
- **Notices.** Notifications with their actions and a dashed line that runs
  out with their time (not under the pointer): four at a time, and a button
  under them counts the ones that wait for room (a click closes those). A
  quiet mode holds them while you record (critical ones still show, the bar
  counts the rest, and they come in when it ends). An on-screen display for
  volume, microphone, theme and copies, and a stamp slammed across the
  screen when a flag falls: USER OWNED in cyan, ROOT OWNED in red. A panel
  that opens has the screen for itself: the notices step aside until it
  closes, and what comes meanwhile, a notice or a copy, is told in its title
  bar.
- **The lock.** A CLASSIFIED card over the wallpaper with the persona on it
  (never your account name) and the box in its footer, password by PAM. It
  says when Caps Lock is on, and when PAM says why it refuses (an account
  locked after too many tries), the card says it too.
- **Terminals.** foot in the site's palette. The prompt is one line, the box
  as a stamp in its difficulty's colour, the folder and `$`
  (` inkblot  ~/ctf/inkblot $`), and exports `RHOST`, `LHOST`, `TARGET` and
  `CASE`. In a small terminal it gets shorter, so that it stays one line: the
  folder's own name instead of the whole way, then without the box. In the
  box's own folder the box alone is enough. The title bar shows the box's name
  and the folder, or the command while one runs; tmux passes that title on and
  gets a status bar to match. `riso` and `flags` complete with Tab in bash and
  zsh.

![Six screens in both themes: the target panel, the launcher, looks, the key sheet, the lock and the ROOT OWNED stamp](docs/panels.jpg)

## Install

On Kali, Parrot 7 or Debian 13, as your user (not root):

```sh
git clone https://github.com/IFoundThatX/risograph-wayland.git risograph
cd risograph
./install.sh
```

It asks before anything that needs `sudo`: the packages
(`sway quickshell qt6-wayland foot swaybg swaylock grim slurp wl-clipboard
jq libnotify-bin xwayland fontconfig python3`, and when available
`wf-recorder xdg-desktop-portal-wlr tmux`) and a **Risograph** entry on the
login screen. Then log out, pick **Risograph** (not the plain "Sway" entry
next to it) in the session menu and log in. From a text console,
`riso start` does the same.

Quickshell 0.3 or later is needed. Parrot 7 has it in `echo-backports`, which
Parrot turns on by itself; Debian 13 has it in `trixie-backports`, which you
add first; Kali has it in `kali-rolling`. An older Quickshell is upgraded,
and the installer says so if apt has none new enough.

| Option | What it does |
| --- | --- |
| `--yes` | no questions |
| `--no-packages` | leave apt alone (install the list yourself) |
| `--no-session` | no login-screen entry |
| `--no-prompt` | leave `~/.bashrc` and `~/.zshrc` alone |
| `--no-tmux` | leave the tmux config alone |

What it writes: the program and its files in `~/.local/share/risograph`,
`riso`, `extractPorts` and `flags` in `~/.local/bin`, the fonts in
`~/.local/share/fonts/risograph`, `~/.config/sway/` (`config`, `risograph/`
with the theme and the screen modes, and `config.d/00-yours.conf` to start
your own), `~/.config/risograph/` (`settings`, and `wallpapers/` for your
own), `~/.config/foot/foot.ini`, the GTK theme, font and cursor, and one
marked line in `~/.bashrc` / `~/.zshrc` and in your tmux config. With sudo,
the login-screen entry: `/usr/share/wayland-sessions/risograph.desktop` and
the `/usr/local/bin/risograph-session` it runs.

Every file it replaces is copied first, and the installer prints the way
back: `~/.local/state/risograph/backup-<time>/rollback.sh` puts the copies
back, takes the marked lines out (edits you made since stay), removes what
it added (but `config.d/00-yours.conf`, or an rc or tmux file it had to
make, stays once you have written in it), takes the box out of `/etc/hosts`
and puts back the GTK theme, font and cursor from before. It undoes an
install that stopped half-way too. Your case folders stay, and so does what
you put in `~/.config/risograph` (your wallpapers and themes, the Hack The
Box token). Running `./install.sh` again upgrades in place, adds to the same
backup and keeps your settings.

## A box, start to finish

1. `SUPER T`, type `10.10.11.42 inkblot htb hard`, `Enter`. The address field
   takes the whole line in any order; the platform and difficulty buttons do
   the same with the mouse. The clock starts. A box set by mistake, or
   cleared, costs nothing: `riso target back` (the panel and the launcher
   have it too) returns to the one before, its clock going on from where you
   left it, with the times of its flags. `riso target back inkblot` picks
   one of the last nine. One you were on for less than five minutes, without
   a flag, is taken for a slip and forgotten five minutes later.
2. `SUPER Enter` opens a terminal in `~/ctf/inkblot`, which holds `content/`,
   `nmap/`, `exploits/` and `scripts/`. `$RHOST`, `$LHOST`, `$TARGET` and
   `$CASE` are set in it, and in every terminal already open at the next
   prompt. `extractPorts nmap/allPorts` lists the open ports of an nmap
   scan (`-oG` or `-oN`, or one piped into it), copies them and prints the
   targeted scan to run next. Where that command fits only without its
   indent, as in half of a 1280 pixel screen, it starts at the left edge: it
   stays on one line.
3. **Hosts** in the target panel (or `riso target hosts`) adds `inkblot.htb`
   to `/etc/hosts` inside a marked block, with sudo: it lists what it adds
   and takes out before it asks for the password. Run it again on the next
   box and the block is replaced, not added to; `riso target hosts remove`
   takes it out. It needs the box set by its address, not by a name such as
   `inkblot.htb`.
4. `SUPER N` opens `notes.md`, a writeup skeleton with the front matter the
   writeups site expects in `_writeups/`.
5. `Print` takes a region into `~/ctf/inkblot/shots/` and the clipboard.
   `SUPER Shift R` records the screen (wf-recorder, x264) into `~/Videos`;
   the same key, or a click on REC in the bar, stops it. `SUPER Shift N`
   holds notifications meanwhile.
6. **User owned** and **Root owned** in the target panel stamp the screen and
   keep the time each flag took. Owning one again only replays the stamp.
7. Save the flags as `user.txt` and `root.txt`, and `flags` shows what
   `cat root.txt user.txt` would, dressed as `extractPorts` does its ports,
   with USER first, as on the bar:

   ```text
   FLAGS   ~/ctf/inkblot

   BOX     inkblot   HARD   Hack The Box
   USER    0f3b1c9e5d7a4b2c8e6f0a1b2c3d4e5f  content/user.txt · owned in 33m
   ROOT    9a8b7c6d5e4f30211223344556677889  content/root.txt · owned in 1h 07m

   ✓ both flags
   ```

   It takes the two where you are, whatever is in them. One that is not
   there, or empty, comes from the rest of the box you are in, wherever in it
   you saved it; outside the boxes, with neither there, both come from the
   target's. The first line names the folder (`flags user` says on stderr that
   it is the target's), and a line tells when the target's box has flags of
   its own.

   ```sh
   flags root.txt user.txt    # these files, in the order you type
   flags inkblot              # a box, or any folder, and what is below it
   flags user                 # the user flag alone, to pipe on
   ```

   A flag is a line of its own: 32, 40 or 64 hex digits, or `HTB{...}` and
   its like. What only may be one shows without the ink, and marked so: a
   hash in a saved page, or the one line of a file, of no known form. Of
   several lines with no flag among them none shows: use `cat`. A flag is
   marked, too, when another file of the box holds a different one, as after a
   restart: the one where you are shows, else the newest, and the other is
   named. With the same flag in both files, a line says so in place of the
   tick. `flags user` prints none of these: it is for a script, and fails
   instead. `flags` fails when it has nothing to show, or a file cannot be
   read.

   **Show**, under Flags in the target panel, and "Show the flags" in the
   launcher open the target's. `riso flags` is the same command, for a shell
   where `flags` is an alias or a function of your own.

## Keys

`SUPER F1` shows them all but the media keys, read from the same file sway
reads. Every binding is a letter, a digit or a named key, so they sit where
they say on any layout, Spanish included. A key held down does its job
once; only focus, move, resize, volume and brightness go on while held. The
ones for the job:

| Keys | What they do |
| --- | --- |
| `SUPER Enter` | terminal in the box's folder (`SUPER Shift Enter`: at home) |
| `SUPER Space` (or `SUPER D`) | launcher: apps, actions, and `>` runs a command |
| `SUPER T` | the target panel |
| `SUPER C` / `SUPER X` | copy LHOST / RHOST |
| `SUPER N` | the box's notes |
| `SUPER M` | Hack The Box: the machines, start them, submit flags |
| `Print` (or `SUPER Shift S`), `Shift Print`, `Ctrl Print` | screenshot a region, a window, the screen |
| `SUPER Shift R` | record the screen, again to stop |
| `SUPER Shift W` | looks: theme, wallpaper, title bars, shadows, motion |
| `SUPER Shift T` | dark or light |
| `SUPER Shift N` | quiet: hold notifications |
| `SUPER Esc` | lock |
| `SUPER Shift E` | lock, log out, restart, shut down |
| `SUPER H J K L` | focus (with `Shift`: move); arrows work too |
| `SUPER 1` … `0` | workspaces (with `Shift`: send the window there) |
| `SUPER Shift Q` | close the window |
| `SUPER F` | fullscreen |
| `SUPER B` / `V` | the next window opens beside this one / under it |
| `SUPER W` / `S` | all windows in tabs / in a stack |
| `SUPER E` | turn the split this window is in, not those inside it; out of tabs or a stack, back to how they stood |
| `SUPER F1` | the key sheet |

Rebind anything in `~/.config/sway/config.d/` (`unbindsym` first, then
`bindsym`); a line `## Group: What it does` above a binding puts it on the
sheet.

## Hack The Box

`SUPER M` (or `riso htb` in any terminal, or "Hack The Box" in the launcher)
opens the machines: active, retired and upcoming, with their difficulty,
rating and your user and root owns, and the details of the one under the
cursor.

- `s` starts it. Once it has an address it becomes the desktop's target: the
  bar, the prompt, the case folder and the screenshots follow it. One machine
  at a time: starting another offers to stop the one running.
- `f` submits a flag, typed hidden so the recording never shows it; an
  accepted one stamps USER or ROOT OWNED across the screen.
- `x`, `r`, `e` stop, reset and extend it; `H` adds it to `/etc/hosts`;
  `/` filters (`linux easy`, `todo`, `owned`); `?` lists every key.

It needs an App Token: app.hackthebox.com, Profile, Settings, App Tokens.
Paste it on the first start; it is kept in `~/.config/risograph/htb-token`,
readable by you only, and never shown. `HTB_TOKEN` in the environment wins;
`riso htb --forget` removes the saved one. Only Python's standard library is
used: nothing to install.

## riso

The command behind every key, and the one to use in scripts:

```text
BOX
riso target IP [NAME] [WORDS]    set the box; the words in any order
                                 platform: htb, thm, pg or ctf
                                 level: easy, medium, hard or insane
riso target                      show it, with LHOST and the clock
riso target own user|root        capture a flag (undo clears both)
riso target hosts [NAME...]      add it to /etc/hosts (NAME.htb, NAME.thm)
riso target hosts remove         take it out again
riso target timer [reset]        the time on the box
riso target env                  export lines: eval "$(riso target env)"
riso target clear                no box
riso target back [NAME]          the box before, with its clock and flags
riso case                        its folder: cd "$(riso case)"
riso notes                       its notes.md, a writeup skeleton
riso htb [--window|--forget]     Hack The Box: machines, start them, flags
flags [BOX|FOLDER|FILE...]       what user.txt and root.txt hold
                                 none named: the two here, else the box's
flags user|root                  that one alone, to pipe on
extractPorts [FILE|-]            the open ports of an nmap scan, copied

CAPTURE
riso shot [PART]                 a picture, into the box's shots/ and copied
                                 part: region, window, screen or all
riso rec [toggle|stop|status]    record the screen (wf-recorder, x264)
riso rec start [screen|region]   all of it, or a part you draw

LOOK
riso theme [dark|light|toggle]   the shell, sway, GTK and terminals
riso wall [NAME|next|prev|list]  the wallpaper of this theme
riso settings                    all the settings, and what each can be
riso set KEY VALUE               change one
riso get KEY                     print one

SESSION
riso term [--home] [-- CMD]      a terminal in the box's folder
riso open browser|burp|files     start it; files in the box's folder
riso copy [lhost|rhost]          an address to the clipboard
riso copy LABEL VALUE            any text, with its name on the screen
riso dnd [on|off]                quiet: hold notifications
riso vol [up|down|mute|mic]      the volume, the microphone
riso bright [up|down]            the brightness of a laptop
riso display [list|auto|WxH]     the size of the screen
riso lock                        lock the screen
riso restart                     start the bar and the panels again
riso doctor                      check the desktop
```

## Settings

`riso settings` lists them; `riso set KEY VALUE` changes one and applies it.
They live in `~/.config/risograph/settings`.

| Key | Default | What it is |
| --- | --- | --- |
| `THEME` | `dark` | `dark` or `light` |
| `WALLPAPER_DARK`, `WALLPAPER_LIGHT` | `duel`, `lake-suwa` | one per theme, a name from `riso wall list` |
| `MASTHEAD` | `IFoundThatX` | the name on the desk, the lock and the session panel, up to 24 characters; a final X is stamped in the red tile, the bar's logo (any other name gets the skull tile) |
| `TITLEBARS`, `SHADOWS`, `MOTION`, `DESK_CARD` | `on` | `on`, `off` or `toggle` |
| `DND` | `off` | quiet mode |
| `IDLE_LOCK`, `IDLE_MINUTES` | `off`, `10` | lock when idle (a fullscreen video or a recording holds it off) |
| `FONT_SIZE` | `12` | the terminal's, in points |
| `TERM_THEME` | `dark` | `dark`: terminals stay dark like the site's code panels; `match`: they follow the theme |
| `RENDERER` | `software` | `gl` for a VM with working 3D (next login) |
| `CURSOR` | `auto` | `software` if the pointer is invisible or lags (next login) |
| `CASES`, `SHOTS`, `VIDEOS` | `~/ctf`, `~/Pictures/Screenshots`, `~/Videos` | where boxes, screenshots without a box, and recordings go: an absolute path or `~/…` |
| `REC_AUDIO` | `off` | record the desktop's sound too |

## In a VM

- **Rendering.** sway draws with pixman and the shell with Qt's software
  renderer: no 3D acceleration needed, and nothing to break on VirtualBox,
  VMware or QEMU. With working 3D, `riso set RENDERER gl`.
- **Screen size.** The installer picks it: a VM's screen that is still on
  the hypervisor's default (QEMU's 1280x800) gets 1920x1080, or the largest
  mode under it; one whose viewer passed its window size, and a real
  monitor, keep their own. `riso display 2560x1440` sets any other (a
  virtual GPU takes any mode) and keeps it for the next login;
  `riso display auto` picks the best again.
- **Larger type.** Only the desk's card grows with the screen; the bar, the
  panels and the terminals keep their size, and a larger screen shows more.
  To have all of it larger, on a 4K monitor or for a video that is watched
  small, write `output * scale 1.5` (or `2`) into
  `~/.config/sway/config.d/00-yours.conf` and log in again: letters and
  frames stay sharp. The panels need 1280x720 after the division, which a
  screen of 2560x1440 still has at 2.
- **Guest tools.** `spice-vdagent`, `VBoxClient` or `vmware-user` start with
  the session when installed, for the shared clipboard. Xwayland is on for
  them, and for the X11 tools a CTF needs.
- **Keyboard.** The layout comes from `/etc/default/keyboard` (the Kali and
  Parrot installers write it).
- **Terminals.** foot 1.23 and later switch open terminals to a new theme;
  the foot of Debian 13 and Parrot 7 (1.21) gives it to new terminals only.

## Make it yours

- **sway:** any `~/.config/sway/config.d/*.conf` is read after Risograph's:
  keys, outputs, input, rules.
- **Wallpapers:** a `.jpg` or `.png` in `~/.config/risograph/wallpapers/`
  shows up in the picker and in `riso wall list`.
- **Colours:** copy `themes/dark.theme` (or `light.theme`) into
  `~/.config/risograph/themes/`, change the `#RRGGBB` values, and run
  `riso theme dark`: sway, foot, GTK and the shell follow. Every key stays:
  `riso theme` names one that is missing or not `#RRGGBB`, and the shell
  keeps the installed theme until it is fixed.
- **The prompt:** `RISO_PROMPT=off` before the marked line in your rc file
  keeps your own prompt; `RHOST`, `LHOST`, `TARGET` and `CASE` are still
  exported.

## When something is off

- **No bar, no desk.** If the shell cannot start, the wallpaper comes up
  with a line on top that says why, with red buttons to try again, open a
  terminal or read the log; `SUPER Enter` opens a terminal as always.
- `riso doctor` checks the packages (Quickshell's version, Qt's Wayland
  plugin), fonts, themes, wallpaper, settings, the running shell, the spiral
  and PAM, and prints what the log says when the shell is not running. From a
  text console (`Ctrl Alt F3`) it reads the last session's log.
- The log is `~/.local/state/risograph/shell.log` (the session before is
  `shell.log.1`); `riso restart` starts the shell again (the session restarts
  it by itself if it crashes).
- **Windows open in columns.** Then `riso-spiral`, which gives them their
  place, is not running. The session starts it again by itself; after five
  failures in a row it gives up, and a notice says so. Until `riso restart`
  tries again, `SUPER W`, `S` and `E` do what they do in plain sway: they
  change the row or column you are in, not all windows. `riso doctor` says
  whether it runs.
- **A window opens or lands where you did not expect it.** Dropped on the
  title bar of another one, a window makes tabs with it: `SUPER E` takes them
  apart. And after `SUPER A`, which picks the whole group around a window,
  the next one opens beside or under that group, as one more column or row.
- **A prompt stands there twice.** Its window got narrower than the prompt, so
  the terminal wrapped the line, and the shell drew it once more below. Enter
  gives you one that fits.
- If the shell dies while the screen is locked, sway keeps the screen
  locked; the shell comes back and takes the lock again, or `swaylock` does
  if the shell keeps failing. `SUPER Esc` locks with `swaylock` too when the
  shell does not answer.

## Checks

What must not break has a check, run from the repository. Each makes its own
boxes, scans or files in a temporary folder and touches nothing else:

```sh
python3 verify/flags.py      # flags prints what user.txt and root.txt hold
python3 verify/target.py     # the box, its clock and /etc/hosts
python3 verify/ports.py      # extractPorts lists each open port once
python3 verify/rollback.py   # the rollback leaves your own lines alone
python3 verify/spacing.py    # every gap in the shell is one of the scale's
python3 verify/centred.py    # labels and icons in the middle, rows on two lines
python3 verify/printed.py    # one left edge, one column of names, titles that fit
python3 verify/spiral.py     # each window opens at its place in the spiral
```

`centred.py` draws the shell's parts, its panels, the bar, the desk card, the
messages, a notice and the lock without a screen, and measures them by the ink
that is seen. The bar and the desk card also go through 160 states one after
the other, beside new ones made in each: how they look must not depend on what
was there before. Meanwhile panels open and close, and no message or notice
may lie under one or over it. The owned stamp needs a session: it was measured
on virtual screens from 1280x720 to 2560x1440, in both themes, and so was
everything else.

`spiral.py` starts sways of its own without a screen, opens real windows in
them and presses the keys at random. After each step it compares every window
with its place, and with a second sway where the same splits are made by hand.
One desk goes into tabs and back while another stays as it is: both must end
alike.

They run on Debian 13, the base of Parrot 7, in containers with the versions
it has, drawn in software, on virtual screens: `flags`, too, was typed there
and not on a real VM. They say nothing about what only a real VM has: 3D
(`RENDERER gl`), sound, a second screen plugged in, and the login from its
own login screen. Look at those once after an update.

## Licence

None has been chosen for this code yet. Until one is, all rights are
reserved: ask before you use it in something of your own. The fonts and the
pictures have their own terms, below.

## Credits

- Design: the field-comic design system of the writeups site (writeups-jekyll).
- Fonts (in `fonts/`, with their licences): Space Grotesk, Inter and
  JetBrains Mono under the SIL Open Font License; icons from
  [Lucide](https://lucide.dev) (ISC), a subset rebuilt by `tools/icons.py`.
- Wallpapers: found on [wallhaven](https://wallhaven.cc), two of them
  public-domain woodblock prints by Hokusai and Hiroshige. The others belong
  to their artists, who are credited where they are known in
  [`wallpapers/CREDITS.md`](wallpapers/CREDITS.md); four have no name there.
