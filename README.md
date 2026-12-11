# Risograph

IFoundThatX's desktop for hacking on camera: [sway](https://swaywm.org) and
a [Quickshell](https://quickshell.org) shell, made for the Parrot (or Kali)
VM that records the CTF videos, and dressed like the writeups site: paper
and ink, hard offset shadows, rubber stamps, terminal title bars with three
dots.

Everything on screen is about the box you are on. Set it once and the bar,
the desk, the terminals, the prompt, tmux and the screenshot folder all know
its address, its name and how long you have been at it.

## What is on screen

- **The bar.** The persona, IFoundThat with its red X stamp (a click opens
  the launcher), workspaces, the
  box in the middle (name, RHOST, difficulty stamp, time on the box, USER and
  ROOT stamps as they fall), your LHOST (the VPN address first: `tun`, `wg`;
  a click copies it), REC and Quiet when they are on, the date and the clock.
- **The desk.** On an empty workspace, the case card: the box's name, its
  folder, LHOST and the clock, or the persona and the first keys when no box
  is set. Tiled windows cast the site's 6px hard shadow, cyan under the
  focused one, with one 16px gutter between them and around them.
- **Panels.** Target (`SUPER T`), launcher (`SUPER Space`), every key
  (`SUPER F1`), looks (`SUPER Shift W`), session (`SUPER Shift E`). All of
  them work from the keyboard; `Esc` closes.
- **Notices.** Notifications with their actions, a quiet mode that holds them
  while you record, an on-screen display for volume, microphone, theme and
  copies, and a USER / ROOT OWNED stamp slammed across the screen when a flag
  falls.
- **The lock.** A CLASSIFIED card over the wallpaper with the persona on it
  (never your account name), password by PAM.
- **Terminals.** foot in the site's palette. The prompt is one line, the box
  as a stamp in its difficulty's colour, the folder and `$`
  (` inkblot  ~/ctf/inkblot $`), and exports `RHOST`, `LHOST`, `TARGET` and
  `CASE`; tmux gets a status bar to match.

## Install

On Kali, Parrot 7 or Debian 13, as your user (not root):

```sh
git clone <this repository> risograph
cd risograph
./install.sh
```

It asks before anything that needs `sudo`: the packages
(`sway swaybg quickshell qt6-wayland foot grim slurp wl-clipboard jq
libnotify-bin xwayland fontconfig python3`, and when available `wf-recorder swaylock
xdg-desktop-portal-wlr tmux`) and a **Risograph** entry on the login screen.
Then log out, pick **Risograph** (not the plain "Sway" entry next to it) in
the session menu and log in. From a text console, `riso start` does the same.

Quickshell 0.3 or later is needed. Parrot 7 has it in `echo-backports`, which
Parrot turns on by itself; Debian 13 has it in `trixie-backports`, which you
add first; Kali has it in `kali-rolling`. The installer says so if apt cannot
find it.

| Option | |
| --- | --- |
| `--yes` | no questions |
| `--no-packages` | leave apt alone (install the list yourself) |
| `--no-session` | no login-screen entry |
| `--no-prompt` | leave `~/.bashrc` and `~/.zshrc` alone |
| `--no-tmux` | leave the tmux config alone |

What it writes: the program and its files in `~/.local/share/risograph`,
`riso` in `~/.local/bin`, the fonts in `~/.local/share/fonts/risograph`,
`~/.config/sway/config`, `~/.config/foot/foot.ini`, the GTK colour scheme,
one marked line in `~/.bashrc` / `~/.zshrc` and in your tmux config.

Every file it replaces is copied first, and the installer prints the way
back: `~/.local/state/risograph/backup-<time>/rollback.sh` puts the copies
back, takes the marked lines out (edits you made since stay) and removes what
it added. Running `./install.sh` again upgrades in place and keeps your
settings.

## A box, start to finish

1. `SUPER T`, type `10.10.11.42 inkblot htb hard`, `Enter`. The address field
   takes the whole line in any order; the platform and difficulty buttons do
   the same with the mouse. The clock starts.
2. `SUPER Enter` opens a terminal in `~/ctf/inkblot`, which holds `content/`,
   `nmap/`, `exploits/` and `scripts/`. `$RHOST`, `$LHOST`, `$TARGET` and
   `$CASE` are set in it, and in every terminal already open at the next
   prompt. `extractPorts nmap/allPorts` lists the open ports of an
   `nmap -oG` scan and copies them.
3. **Hosts** in the target panel (or `riso target hosts`) adds `inkblot.htb`
   to `/etc/hosts` inside a marked block, with sudo. Run it again on the next
   box and the block is replaced, not added to.
4. `SUPER N` opens `notes.md`, a writeup skeleton with the front matter the
   writeups site expects in `_writeups/`.
5. `Print` takes a region into `~/ctf/inkblot/shots/` and the clipboard.
   `SUPER Shift R` records the screen (wf-recorder, x264) into `~/Videos`;
   the same key stops it. `SUPER Shift N` holds notifications meanwhile.
6. **User owned** and **Root owned** in the target panel stamp the screen and
   keep the time each flag took. Owning one again only replays the stamp.

## Keys

`SUPER F1` shows all of them, read from the same file sway reads. Every
binding is a letter, a digit or a named key, so they sit where they say on
any layout, Spanish included. The ones for the job:

| Keys | |
| --- | --- |
| `SUPER Enter` | terminal in the box's folder (`SUPER Shift Enter`: at home) |
| `SUPER Space` (or `SUPER D`) | launcher: apps, actions, and `>` runs a command |
| `SUPER T` | the target panel |
| `SUPER C` / `SUPER X` | copy LHOST / RHOST |
| `SUPER N` | the box's notes |
| `SUPER M` | Hack The Box: the machines, start them, submit flags |
| `Print`, `Shift Print`, `Ctrl Print` | screenshot a region, a window, the screen |
| `SUPER Shift R` | record the screen, again to stop |
| `SUPER Shift W` | looks: theme, wallpaper, title bars, shadows, motion |
| `SUPER Shift T` | dark or light |
| `SUPER Shift N` | quiet: hold notifications |
| `SUPER Esc` | lock |
| `SUPER Shift E` | lock, log out, restart, shut down |
| `SUPER H J K L` | focus (with `Shift`: move); arrows work too |
| `SUPER 1` … `0` | workspaces (with `Shift`: send the window there) |
| `SUPER F` | fullscreen |
| `SUPER B` / `V` / `S` / `W` | split side by side, top and bottom; stacked; tabbed |
| `SUPER F1` | every key |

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
box
  riso target IP [NAME] [PLATFORM] [LEVEL]    set the box; the rest in any order
      PLATFORM: htb thm pg ctf     LEVEL: easy medium hard insane
  riso target                     show it, with LHOST and the clock
  riso target own user|root       capture a flag (undo clears both)
  riso target hosts [NAME...]     add it to /etc/hosts (NAME.htb, NAME.thm); remove
  riso target timer [reset]       time on the box
  riso target env                 export lines: eval "$(riso target env)"
  riso target clear
  riso case                       the box's folder (cd "$(riso case)")
  riso notes                      open its notes.md (a writeup skeleton)

capture
  riso shot [region|window|screen|all]   saved to the box's shots/, copied
  riso rec [start [screen|region]|stop|toggle|status]   wf-recorder, x264

look
  riso theme [dark|light|toggle]
  riso wall [NAME|next|prev|list]
  riso set KEY VALUE | riso get KEY | riso settings

session
  riso term [--home] [-- CMD]     terminal in the box's folder
  riso open browser|burp|files    riso copy [lhost|rhost|LABEL VALUE]
  riso lock | riso dnd [on|off] | riso restart | riso doctor
  riso vol [up|down|mute|mic] | riso bright [up|down]
  riso display [list|auto|1920x1080]
```

## Settings

`riso settings` lists them; `riso set KEY VALUE` changes one and applies it.
They live in `~/.config/risograph/settings`.

| Key | Default | |
| --- | --- | --- |
| `THEME` | `dark` | `dark` or `light` |
| `WALLPAPER_DARK`, `WALLPAPER_LIGHT` | `duel`, `lake-suwa` | one per theme, a name from `riso wall list` |
| `MASTHEAD` | `IFoundThatX` | the name on the bar, the desk, the lock and the session panel; a final X is stamped in the red tile |
| `TITLEBARS`, `SHADOWS`, `MOTION`, `DESK_CARD` | `on` | `on`, `off` or `toggle` |
| `DND` | `off` | quiet mode |
| `IDLE_LOCK`, `IDLE_MINUTES` | `off`, `10` | lock when idle (a fullscreen video holds it off) |
| `FONT_SIZE` | `12` | the terminal's, in points |
| `TERM_THEME` | `dark` | `dark`: terminals stay dark like the site's code panels; `match`: they follow the theme |
| `RENDERER` | `software` | `gl` for a VM with working 3D (next login) |
| `CURSOR` | `auto` | `software` if the pointer is invisible or lags (next login) |
| `CASES`, `SHOTS`, `VIDEOS` | `~/ctf`, `~/Pictures/Screenshots`, `~/Videos` | where boxes, screenshots without a box, and recordings go |
| `REC_AUDIO` | `off` | record the desktop's sound too |

## In a VM

- **Rendering.** sway draws with pixman and the shell with Qt's software
  renderer: no 3D acceleration needed, and nothing to break on VirtualBox,
  VMware or QEMU. With working 3D, `riso set RENDERER gl`.
- **Screen size.** The installer picks it: a VM's screen that is still on
  the hypervisor's default (QEMU's 1280x800) gets 1920x1080, or the largest
  mode under it; one whose viewer passed its window size, and a real
  monitor, keep their own. `riso display 2560x1440` sets any other (a
  virtual GPU takes any mode) and keeps it for the next login; `riso
  display auto` picks the best again.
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
  `riso theme dark`: sway, foot, GTK and the shell follow.
- **The prompt:** `RISO_PROMPT=off` before the marked line in your rc file
  keeps your own; the variables (`RHOST`, …) come with `eval "$(riso target
  env)"`.

## When something is off

- **No bar, no desk.** If the shell cannot start, the wallpaper comes up
  with a red bar on top that says why, with buttons to try again, open a
  terminal or read the log; `SUPER ENTER` opens a terminal as always.
- `riso doctor` checks the packages (Quickshell's version, Qt's Wayland
  plugin), fonts, themes, wallpaper, the running shell and PAM, and prints
  what the log says when the shell is not running. From a text console
  (`CTRL ALT F3`) it reads the last session's log.
- The log is `~/.local/state/risograph/shell.log` (the session before is
  `shell.log.1`); `riso restart` starts the shell again (the session restarts
  it by itself if it crashes).
- If the shell dies while the screen is locked, sway keeps the screen
  locked; the shell comes back and takes the lock again, or `swaylock` does
  if the shell keeps failing.

## Credits

- Design: the field-comic design system of the writeups site (writeups-jekyll).
- Fonts (in `fonts/`, with their licences): Space Grotesk, Inter and
  JetBrains Mono under the SIL Open Font License; icons from
  [Lucide](https://lucide.dev) (ISC), a subset rebuilt by `tools/icons.py`.
- Wallpapers: found on [wallhaven](https://wallhaven.cc), two of them
  public-domain woodblock prints by Hokusai and Hiroshige; the artists are
  credited one by one in [`wallpapers/CREDITS.md`](wallpapers/CREDITS.md).
