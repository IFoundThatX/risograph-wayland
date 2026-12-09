# Risograph Cyber · Quickshell edition

The i3 desktop for cybersecurity work from Risograph 2.0, with its shell
rewritten in QML for [Quickshell](https://quickshell.org) so that the printed
look of the writeups site moves the way the site does. Stamps pop in on the
site's overshooting curve, the selection is a yellow plate printed out of
register with a cyan one, the clock rolls its digits, window titles type
themselves out, and a theme can be tried on live as you scroll past it.

It is still an i3 session on X11 for a Kali, Parrot or Debian VM: i3 tiles,
picom draws the hard offset shadows, kitty, tmux and Neovim are themed with
the rest, and the `riso-*` tools carry over from 2.0 (`riso-ink` and the rofi
menus are what the Quickshell shell replaces).

## Quickshell in a VM?

Yes, with one condition: Qt Quick must use its **software renderer**. A VM
without GPU passthrough has no real OpenGL, and Qt then renders through Mesa's
llvmpipe, which costs memory, a thread per core and a lot of CPU. The session
sets `QT_QUICK_BACKEND=software` (the `RENDERER` setting) for that reason.

| | 2.0 (`riso-ink`, Python + GDK) | 3.0, software renderer | 3.0 on llvmpipe GL |
| --- | --- | --- | --- |
| memory (PSS), fresh | ~24 MB | ~42 MB | ~117 MB |
| memory after using every panel | ~24 MB (menus are rofi processes that exit) | ~80 MB, then flat | not measured |
| threads | not measured | 6 at rest (image loaders come and go) | 48 |
| idle | 1 wakeup a minute | the clock's digit roll once a minute: ~60 wakeups, 0–20 ms CPU | ~115 wakeups a second |
| 5 s of typing and moving in a panel | not comparable (rofi) | shell 0.8 s CPU, X server 0.26–0.49 s, picom 0.03–0.06 s | shell 13.6 s CPU, X server 1.9 s |

Measured in an isolated Xvfb + i3 session with picom running, the same way
2.0 was measured. PSS counts shared Qt libraries in proportion, so it reads a
little differently next to other Qt programs; "after using every panel" is
two rounds of opening all of them, after which the caches (icons, previews,
glyphs, compiled panels) stop growing.

So: 3.0 is affordable on a VM with 2 vCPUs and 4 GB, and costs next to
nothing at idle: the only thing that moves on its own is the clock, for under
half a second a minute. Its animations spend CPU while they play, which is the
point of it.
For the smallest guests (1 vCPU, 2 GB), or if you only want the look and not
the motion, 2.0 is still the leaner shell; `riso-ctl set MOTION off` gets 3.0
close to it in CPU, not in memory.

## What is in the shell

| | |
| --- | --- |
| bar | skull tile and wordmark, workspace tabs under a sliding plate, the focused window typed out, target, VPN or LAN address, volume, quiet mode, rolling clock |
| notices | speech-balloon cards under the bar: urgency strip, markup, images, action stamps, progress meters, a burning fuse for the timeout, a starburst on critical ones; the login sheet types itself like a tty |
| OSD | volume as a row of halftone dots (red past 100%), switches stamped ON or OFF, "COPIED" when something lands on the clipboard |
| panels | apps (with `=` calculator and `>` run), menu, system, keys, windows, clipboard history, clipboard and primary, target, background, theme, capture, toggles, notice history |
| tiling | each new window halves the focused one along its longer side (Hyprland's dwindle), from i3 events, no extra process |
| services | notification server, clipboard history (memory only, password managers skipped), VPN and LAN addresses, picom supervision, display changes |

The motion is the site's: enter 400 ms on `cubic-bezier(.34,1.56,.64,1)` from
10px below and a -1° tilt, leave 200 ms tipping 1° as it drops; hover lifts a
stamp by half its shadow, pressing sinks it; lists reveal 28 ms apart; a
theme change cross-fades every ink in 420 ms. `riso-ctl set MOTION off` sets
every duration to zero: nothing animates and no frames are drawn for it.

## Stack

| | |
| --- | --- |
| `qs -c risograph` | the shell (Quickshell 0.3+, `~/.config/quickshell/risograph/`) |
| `riso-session` | login setup (cursor, blanking, wallpaper, VM guest agents), then runs the shell and restarts it if it crashes |
| `riso-ctl` | talks to the shell (`qs ipc`), edits settings, checks the install |
| picom | hard offset shadows and see-through panels; started and supervised by the shell |
| kitty · tmux · neovim | terminal stack, themed with the rest |
| i3lock (or i3lock-color) | lock screen |

rofi, dunst and polybar are not used. Keys that belong to the shell are
`nop riso ...` bindings: i3 runs nothing for them, the shell hears the binding
on i3's socket, so opening a panel costs no process at all.

## Install / Rollback

```sh
./install.sh                 # install, validate, write a rollback script
./install.sh --yes           # also install missing apt packages without asking
./install.sh --no-packages   # never touch apt
```

```sh
~/.local/share/risograph/backups/<timestamp>/rollback.sh
```

Quickshell must be 0.3 or later, with its i3 and notification modules. The
installer loads those modules headless to check, rather than trusting a
version number. Debian sid and Kali package it (`apt install quickshell`).
Where the distribution's package is missing or too old, `riso-build-quickshell`
builds it from source with only X11, i3 IPC and notifications enabled; it
downloads the source and is **untested** on a real Kali or Parrot VM, so read
it first.

A reinstall keeps your theme, wallpaper and settings. Run inside a 2.0
session, it stops `riso-ink` and starts the Quickshell shell in its place;
inside a 3.0 session it restarts the shell on the new files.

## Panels and keys (`SUPER + K` shows every key)

| Key | Panel |
| --- | --- |
| `SUPER Space` | apps: fuzzy search, recent first; `=2^16` calculates (Enter copies), `>nmap -sV host` runs in a terminal |
| `SUPER Alt Space` | menu: every panel, with live details |
| `SUPER Escape` | system: lock, log out, suspend, reboot, power off, restart the shell; the drastic ones ask "SURE?" first |
| `SUPER K` | keys, read from `~/.config/i3/keybindings`; Enter runs the binding, so it doubles as a command palette |
| `SUPER Tab` | windows, with their workspace |
| `SUPER V` | clipboard history: Delete forgets one, Ctrl+Delete all |
| `SUPER Ctrl V` | clipboard and primary as they are now |
| `SUPER Alt T` | target: type `10.10.11.42 box`; copy it, copy the `/etc/hosts` line, clear it, pick a recent one |
| `SUPER Ctrl Space` | background: compositions recoloured to the theme, and your own images |
| `SUPER Shift Ctrl Space` | theme: each one is worn as you pass it; Enter applies, Escape keeps yours |
| `SUPER Ctrl C` | capture: region, window, display, display in 5 s |
| `SUPER Ctrl O` | toggles: motion, tiling, compositor, quiet mode, clipboard history, idle lock, bar |
| `SUPER Ctrl Alt ,` | notice history: Enter shows one again |

In every panel: type to filter, arrows, Tab or `Ctrl+J/K` to move, Enter to
run, Escape clears the query and then closes. Clicking outside closes too.

The other bindings are 2.0's (Omarchy's layout): `SUPER Return` terminal,
``SUPER ` `` scratch terminal, `SUPER B/F/N/T` browser, files, editor,
monitor, `SUPER Ctrl L` lock, `SUPER Shift Space` bar, `SUPER ,` close the
newest notice (`Shift`: all, `Alt`: open it, `Shift Alt`: bring the last one
back), `SUPER Ctrl ,` quiet mode, `SUPER Shift A` tiling, `Print` captures,
`SUPER 1..5`, arrows and `H`/`L` for workspaces and focus.

## Settings and `riso-ctl`

```sh
riso-ctl status                 # what the shell is doing
riso-ctl settings               # every setting
riso-ctl set DND toggle         # MOTION AUTOTILE COMPOSITOR DND CLIPBOARD IDLE_LOCK: on|off|toggle
riso-ctl set MASTHEAD "HTB LAB" # the wordmark beside the logo
riso-ctl set CLOCK 12h          # 24h | 12h
riso-ctl set SCALE 1.25         # auto | factor, for HiDPI guests (restart to apply)
riso-ctl set RENDERER software  # software | gl (restart to apply; see above)
riso-ctl open launcher          # any panel: open, toggle, close
riso-ctl notice "Title" "body" low
riso-ctl osd volume 0.6
riso-ctl check                  # compile the installed shell against the display
riso-ctl restart                # restart the shell (supervised)
```

Settings live in `~/.config/risograph/settings` and apply live; the shell
watches the file.

## Themes and wallpapers

Seven themes (`riso-dark`, `riso-light`, `blueprint`, `phosphor`, `amber`,
`mono`, `carbon`) from eight tokens each, derived into every role the way the
site does, as in 2.0. `riso-theme <name>` re-renders i3, kitty, picom, GTK 3/4,
tmux and Neovim and reloads what runs; the shell re-inks itself from the role
snapshot with a cross-fade. The theme panel goes further: the shell wears each
theme as you pass it, before anything is written.

Wallpapers are the SVG compositions in `themes/_wallpapers/`, recoloured to
the theme, plus your own images in `~/.local/share/risograph/wallpapers/`.
`riso-wallpaper-set <name>` or the background panel.

## Target, VPN and prompt

```sh
riso-target 10.10.11.42 box     # on the bar; click the stamp to copy it, right-click for the panel
riso-target hosts               # 10.10.11.42  box.htb
riso-target clear
```

The bar shows the VPN address (`tun`, `tap`, `wg`, `ppp`, followed with
`ip monitor`, no polling) or the LAN one; clicking copies it. The prompt
(bash and zsh) is 2.0's: it forks nothing, and exports `$LHOST`, `$RHOST` and
`$TARGET` while they are known.

## Notifications

The shell owns `org.freedesktop.Notifications`:

- markup (`<b>`, `<i>`, `<u>`), images and app icons, action buttons, `value`
  progress, replacement by id and by `x-dunst-stack-tag`, `expire 0`
- 4 s low, 6 s normal, 12 s when there are buttons to press, critical stays;
  hovering a balloon stops its fuse
- quiet mode files normal notices into the history (the bar counts them);
  critical ones still show
- held while the screen is locked, released on unlock
- history of 40; up to five balloons, the rest queue
- balloons are override-redirect windows: never focused, framed or tiled

## Compositor

picom draws the hard offset shadow and lets the panels' backdrop and the
balloons' tilt show through. picom 13 crashes the first time it draws a
zero-radius shadow, which is exactly this look: the shell restarts it with a
1px radius after the first crash, which looks the same, and remembers that for
that picom build. More than three crashes in ten minutes leave the session
uncomposited, and the shell draws opaque instead of see-through. picom runs
under `setpriv --pdeathsig`, so it never outlives the shell.

The session runs Qt with `QT_XCB_NO_MITSHM=1`. Qt's shared-memory upload
reached the window without the damage picom repaints by, and whole regions of
a panel stayed stale on screen; plain uploads are damaged correctly, and cost
less in total.

## Validation

`install.sh` ends with a report:

```
> Validating
  + scripts          ok
  + prompt           ok
  + i3               ok
  + picom            ok
  + shell            ok
  + fonts            ok
  + tmux             ok
  + neovim           ok
  + previews         ok
  + paper grain      ok
  + themes           ok
```

"shell" compiles every QML file of the installed shell, the panels included,
against the display, without creating a window or starting anything
(`riso-ctl check` runs the same). Before installing, the Quickshell step loads
the modules the shell imports, headless.

## Layout

```
install.sh
shell/shell.qml                    # Quickshell entry (qs -c risograph)
shell/services/                    # singletons: i3, notices, net, audio, clipboard, compositor, theme, settings
shell/ink/                         # the drawing vocabulary: Stamp, Card, Plate, Halftone, Grain, Ticker,
                                   #   Typewriter, Starburst, Meter, Splat, Fuse, Keycap, Icon (lucide paths)
shell/bar/  shell/notices/  shell/overlays/
shell/stage/                       # keyboard panels: one floating window, a panel per file in panels/
fonts/                             # Space Grotesk subsets, licence, fontconfig alias
templates/                         # @ROLE@ app configs
themes/<name>/theme.conf           # 8 tokens + variant + wallpaper
themes/_wallpapers/*.svg           # sheet compositions
config/i3/{keybindings,workspaces,autostart}
config/risograph/prompt.sh
scripts/riso-lib                   # shared shell helpers
scripts/riso-*                     # installed to ~/.local/bin
tools/gen-icons.py                 # regenerates shell/ink/Icons.js from lucide
```

## Notes

- The keyboard panels share one managed floating window (i3 floats it by its
  title, `riso-stage`): on X11 only a window the window manager manages gets
  the keyboard. Balloons and the OSD are override-redirect and never take
  focus.
- Programs started from a panel get the session's environment, not the
  shell's: the software renderer and the other Qt settings `riso-session`
  makes for the shell stay with the shell, so a terminal opened from the
  launcher is the same as one opened with `SUPER Return`.
- Long-running helpers (`ip monitor`, `pactl subscribe`, picom) die with the
  shell; a helper that keeps failing (no sound server) is retried less and
  less often, up to every five minutes.
- Untested: `riso-build-quickshell`; Quickshell builds older than 0.3 (the
  installer refuses them); a real VM's Xorg, as opposed to Xvfb.
- No credentials, keys or secrets; nothing is downloaded at runtime.

## Sources

- Quickshell packages: [Debian sid](https://packages.debian.org/sid/quickshell),
  [Debian tracker](https://tracker.debian.org/quickshell),
  [Kali pool](https://ftp.nl.freebsd.org/os/Linux/distr/kali/pool/main/q/quickshell/)
- Building Quickshell:
  [BUILD.md (upstream)](https://git.outfoxxed.me/quickshell/quickshell/src/branch/master/BUILD.md),
  [BUILD.md (GitHub mirror)](https://raw.githubusercontent.com/quickshell-mirror/quickshell/master/BUILD.md)
- Icons: [lucide](https://lucide.dev) (ISC, `shell/ink/LUCIDE-LICENSE`)
