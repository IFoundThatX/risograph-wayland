# Risograph Cyber · Wayland edition

The Quickshell shell of Risograph 3.0 as the whole desktop: on Wayland,
Quickshell draws everything you see (the desk and its wallpaper, the hard
shadow under every window, the bar, notices, OSD, keyboard panels and the
lock screen) and sway only places windows and composites them, on the CPU.
No X server, picom, i3lock, swaybg, swayidle, waybar, mako or rofi.

The i3 edition (`../Risograph-Quickshell`) stays the X11 one. Both install
the same `riso-*` commands, so a VM runs one edition at a time; each
installer's rollback script brings back what was there before.

## Can it be only Quickshell?

Not quite, on any platform: Quickshell is a toolkit for shells, not a window
manager. On X11 it cannot manage windows at all (that is i3's job in the i3
edition). On Wayland it cannot be the compositor, but it can be everything
else, which is what this edition does. Something still has to tile and
composite: here that is sway.

- **sway**, because it renders on the CPU (wlroots' pixman renderer: no GPU
  and no llvmpipe, which is all a VM without 3D acceleration has), speaks
  i3's IPC (Quickshell's i3 module drives it unchanged, `nop riso` keys
  included), reads an i3-style config (the keys are the same), and is
  packaged by Kali, Debian and Parrot.
- **Hyprland** is Quickshell's most integrated compositor, but it needs a
  GPU: in a VM that means 3D acceleration (VMware 3D, virgl), and through
  llvmpipe it would cost far more than the shell itself.
- Sway draws no effects. The risograph shadow is printed by the shell instead,
  on the desk under the windows, in the gaps between tiles.

## In a VM

Measured in an isolated sway session (pixman renderer) at 1920×1080:

| | Wayland edition |
| --- | --- |
| shell memory (PSS), fresh | ~63 MB: ~37 MB its own (the wallpaper alone is 8 MB), ~22 MB Qt's libraries (shared with any other Qt program), ~12 MB window buffers it shares with sway |
| after two rounds of every panel | ~73 MB, then flat (the panel sheet keeps its buffers for the next panel) |
| shell threads at rest | 7 (two are Qt's Wayland event threads) |
| shell at idle | no frames between the clock's minute rolls (12 wakeups in 50 s); the roll is ~28 small frames, ~10–30 ms CPU a minute |
| sway at idle | ~56 wakeups a minute, ~0 ms CPU; ~64 MB RSS, 40 MB of it the clients' shared buffers |
| opening and closing a panel | shell ~120 ms CPU, sway ~30 ms (before this round: ~350 ms and ~70 ms) |
| typing in the launcher: open, 7 letters, 3 moves, 7 deletes, close (4.8 s) | shell 0.32–0.40 s CPU, sway 0.06–0.08 s |

The i3 edition measured ~42 MB fresh: there the X server holds the wallpaper,
which on Wayland is the shell's own desk, and its window buffers.

### Why it stays smooth

In a VM, every pixel that changes costs three times: the shell paints it (on
the CPU), sway composites it again with every window over it (on the CPU),
and the virtual GPU ships it to the host's window (SPICE, VNC, VMware's
display), which is the slowest part. So the shell is built to change as few
pixels per frame as it can:

- **Nothing fades the whole screen.** The dimmed sheet behind a panel is laid
  down in the panel's first frame and lifted after it, instead of fading
  through a dozen full-screen frames; a new wallpaper is rolled on in bands,
  top to bottom, each band printed once; the theme's colours ease only on
  the bar, the panels and the notices, while the full-screen surfaces (the
  desk's paper, the panel sheet) take the new colour at once.
- **Shadows are only what shows.** A window's hard shadow is two 4px strips
  (its right edge and its bottom), not a window-sized block behind it, so a
  window opening, closing or being resized changes a few thin strips of the
  desk, not the whole area under it.
- **Only translation and opacity move.** Qt's software renderer draws text
  from cached glyphs; a card that turns or scales while it moves has every
  letter rasterised again in every frame. Panels and notices now drop in and
  land on their own shadows instead of tilting and scaling; motion is
  rounded to whole pixels, so text stays crisp. (The fixed tilts, the OSD's
  -1.4°, cost nothing after the first frame.)
- **What a card covers is not drawn.** Each card has a square, solid core,
  which the software renderer counts as opaque, so the halftoned sheet under
  a panel is not repainted each time the panel changes.
- **Lists change in place.** A panel's rows are matched by key: a switch
  that flips re-stamps its own badge, a row that goes leaves the others where
  they are, and the list never rebuilds or scrolls back to the top.
- **A locked screen left alone draws nothing.** The caret blinks while
  someone types, then holds still.

Measured on this rig, a panel's frames went from 1–6 ms each to under 1 ms
(all but the first, full-screen one, ~4 ms), and opening and closing a panel
from about 350 ms of shell CPU to about 120 ms.

Caveats worth knowing before switching a VM to Wayland:

- **Host clipboard and window resize** go through the hypervisor's guest
  agents. They are X11 programs (spice-vdagent, VBoxClient, vmware-user);
  `riso-session` starts them under Xwayland, and sway keeps the X11 and
  Wayland clipboards in step, but this is **untested** on real hypervisors.
  Resizing the VM window reaches sway as a new preferred mode from the
  virtual GPU (virtio-gpu, vmwgfx); also untested here.
- A floating window over tiled ones casts no visible shadow: the desk is
  under all windows, and sway has no layer between tiles and floats.
- foot, the default terminal, reads the theme when a window opens; terminals
  already open keep their colours after a theme switch (kitty, if you use it,
  still recolours live).

## What Quickshell draws

| | |
| --- | --- |
| desk | one per output, under every window: the paper, the theme's wallpaper composition (rolled on in bands when it changes) and the hard shadow of each visible window, which grows out from under a new window as it opens |
| bar | skull tile and wordmark, workspace tabs under a sliding plate, the focused window typed out, target, VPN or LAN address, volume, quiet mode, rolling clock |
| notices | speech-balloon cards under the bar, all in one surface (so the stack slides smoothly): urgency strip, markup, images, action stamps, progress meters, a burning fuse for the timeout, a starburst on critical ones; only the cards take clicks |
| OSD | volume as halftone dots, switches stamped ON or OFF, "COPIED" |
| panels | apps (with `=` calculator and `>` run), menu, system, keys, windows, clipboard history, clipboard and primary, target, background, theme, capture, toggles, notice history |
| lock screen | a classified file on the desk: rolling clock, SESSION LOCKED tab, what you type shown only as redaction bars, DENIED slammed on a wrong password, GRANTED on the right one |
| services | notification server, idle lock, clipboard history (memory only, password managers skipped), VPN and LAN addresses, output changes, dynamic tiling |

The motion is the site's curves, kept to what a CPU paints cheaply: a panel
drops 16px onto the sheet in 400 ms on `cubic-bezier(.34,1.56,.64,1)`, held
5px above the paper, and lands, its face pressing past its shadow's edge for
a moment; it leaves in 140 ms, lifting off as it fades. Notices rise 10px on
the same curve and drop 8px as they leave; lists reveal 22 ms apart; a theme
change eases every ink on the bar and the panels in 420 ms.
`riso-ctl set MOTION off` stills all of it.

## The lock screen

The lock is `ext-session-lock`: once sway confirms it, sway shows nothing
but the lock sheets and no input reaches any window until the shell says so.

- The password goes to PAM through the system's `login` stack, as swaylock
  and the console use it, so the distribution's rules (delays, faillock)
  apply. It is held only until PAM asks for it.
- If the shell dies while locked, sway keeps the session locked (a red
  screen) and `riso-session` brings the shell back, which locks again at
  once. If the shell will not stay up while locked, `riso-session` hands the
  lock to swaylock, when it is installed, so the screen can still be unlocked.
- `SUPER Ctrl L` or `riso-ctl lock`; `riso-ctl lock suspend` suspends once the
  lock is confirmed, so the machine always wakes up locked.
- `IDLE_LOCK=on` locks after ten minutes without input; a video or anything
  else that inhibits idle holds it off.

## Install / Rollback

```sh
./install.sh                 # install, validate, write a rollback script
./install.sh --yes           # also install missing apt packages without asking
./install.sh --no-packages   # never touch apt
```

```sh
~/.local/share/risograph/backups/<timestamp>/rollback.sh
```

Then log out and pick **Risograph** on the login screen. The installer offers
to add that entry (`/usr/share/wayland-sessions/risograph.desktop`, with
sudo, only when it can ask you); without it, log in on a console and run
`riso-start`. `riso-start` decides what must be set before sway starts:
the pixman renderer, the keyboard layout from `/etc/default/keyboard` (sway
does not read it, the console and Xorg do), and the environment apps need
(Firefox and Qt on Wayland, Java's `_JAVA_AWT_WM_NONREPARENTING` so Burp and
Ghidra do not draw grey windows under a tiler).

Run from an i3 session, the installer stops that session's shell first
(Quickshell reloads changed files, and this shell only runs on Wayland), then
installs; the i3 session stays up, without its shell, until you log out.

Quickshell must be 0.3 or later, with its Wayland, i3, PAM and notification
modules; the installer loads them to check. Debian sid and Kali package it.
`riso-build-quickshell` builds it from source with Wayland, sway IPC, PAM and
notifications enabled; it downloads the source and is **untested** on a real
Kali or Parrot VM, so read it first.

## Keys (`SUPER + K` shows every one)

The i3 edition's keys, read from `~/.config/sway/keybindings`:

| Key | |
| --- | --- |
| `SUPER Space` | apps: fuzzy search; `=2^16` calculates, `>nmap -sV host` runs in a terminal |
| `SUPER Alt Space` | menu: every panel |
| `SUPER Escape` | system: lock, log out, suspend, reboot, power off, restart the shell |
| `SUPER K` | keys; Enter runs the binding |
| `SUPER Tab` | windows, with their workspace |
| `SUPER V` / `SUPER Ctrl V` | clipboard history / clipboard and primary now |
| `SUPER Alt T` | target |
| `SUPER Ctrl Space` / `SUPER Shift Ctrl Space` | background / theme (worn as you pass it) |
| `SUPER Ctrl C` | capture: region, window, display, display in 5 s (grim, slurp) |
| `SUPER Ctrl O` | toggles: motion, tiling, shadows, quiet mode, clipboard history, idle lock, bar |
| `SUPER Ctrl L` | lock |
| `SUPER Return` / ``SUPER ` `` | terminal (foot) / scratch terminal |
| `SUPER 1..5` | workspaces; the bar's tabs go to the same ones |
| `SUPER Shift C` / `SUPER Shift R` | reload sway / restart the shell |

Volume and brightness keys work while locked.

## Settings and `riso-ctl`

```sh
riso-ctl status                 # what the shell is doing
riso-ctl set SHADOWS toggle     # MOTION AUTOTILE SHADOWS DND CLIPBOARD IDLE_LOCK: on|off|toggle
riso-ctl set RENDERER gl        # software (default) | gl: sway and the shell, at the next login
riso-ctl set MASTHEAD "HTB LAB" # the wordmark beside the logo
riso-ctl lock [suspend]
riso-ctl check                  # compile the installed shell (inside sway)
riso-ctl restart
riso-display 1600x900           # the focused output's mode (auto: back to the config)
```

`RENDERER=gl` is for a VM with 3D acceleration: sway then composites with
the GPU and the shell renders with OpenGL.

## Themes, wallpapers, target, prompt

As in the i3 edition: seven themes from eight tokens each, rendered into
sway, foot, kitty, GTK, tmux and Neovim (`riso-theme <name>`); wallpaper
compositions recoloured to the theme and rendered at the output's size;
`riso-target`, the VPN address on the bar, and the prompt with `$LHOST`,
`$RHOST` and `$TARGET`.

## Validation

`install.sh` ends with a report:

```
> Validating
  + scripts          ok
  + prompt           ok
  + sway             ok
  + foot             ok
  + pam              ok
  + shell            ok
  + fonts            ok
  + tmux             ok
  + neovim           ok
  + previews         ok
  + paper grain      ok
  + themes           ok
```

`sway -C` checks the config (headless: it needs no seat), `foot
--check-config` the terminal's; "pam" makes sure the lock screen has a stack
to ask; "shell" compiles every QML file against the compositor (skipped
outside a session: run `riso-ctl check` in sway).

## Layout

```
install.sh
shell/shell.qml                    # Quickshell entry (qs -c risograph)
shell/desk/                        # wallpaper and window shadows, per output
shell/lock/                        # ext-session-lock + PAM
shell/services/                    # singletons: sway, notices, net, audio, clipboard, display, theme, settings
shell/ink/                         # the drawing vocabulary (Stamp, Card, Plate, Halftone, Ticker, ...)
shell/bar/  shell/notices/  shell/overlays/  shell/stage/
config/sway/{keybindings,workspaces,autostart,input}
templates/                         # sway.config, foot.ini, kitty, GTK, tmux, nvim
themes/  fonts/  config/risograph/prompt.sh
scripts/riso-start                 # the login session: environment, then sway
scripts/riso-*                     # installed to ~/.local/bin
```

## Notes

- Every window of the shell is a layer surface: the desk on the background
  layer, the bar on top, notices, OSD and panels as overlays (above
  full-screen windows). The panels take the keyboard only while they are up.
- Programs started from a panel get the session's environment, not the
  shell's (software renderer, Wayland platform).
- Untested: real hypervisors (guest agents, resize, clipboard sharing);
  `riso-build-quickshell`; sway older than 1.9, which may lack the idle
  notification protocol that idle locking uses.
- No credentials, keys or secrets; nothing is downloaded at runtime.

## Sources

- Quickshell packages: [Debian sid](https://packages.debian.org/sid/quickshell),
  [Debian tracker](https://tracker.debian.org/quickshell),
  [Kali pool](https://ftp.nl.freebsd.org/os/Linux/distr/kali/pool/main/q/quickshell/)
- Building Quickshell:
  [BUILD.md (upstream)](https://git.outfoxxed.me/quickshell/quickshell/src/branch/master/BUILD.md),
  [BUILD.md (GitHub mirror)](https://raw.githubusercontent.com/quickshell-mirror/quickshell/master/BUILD.md)
- Icons: [lucide](https://lucide.dev) (ISC, `shell/ink/LUCIDE-LICENSE`)
