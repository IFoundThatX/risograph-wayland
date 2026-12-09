#!/bin/sh
# Risograph Cyber (Wayland edition: Quickshell on sway) installer.
# Backs up existing config, installs the shell, templates, tools and fonts,
# renders the theme, validates, and writes a rollback script. Nothing is
# downloaded except the apt packages you agree to (and, only if you ask for
# it, the Quickshell source for riso-build-quickshell).
set -eu

RICE=risograph
SRC=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
CONF=${XDG_CONFIG_HOME:-"$HOME/.config"}
DATA=${XDG_DATA_HOME:-"$HOME/.local/share"}
BIN="$HOME/.local/bin"
LIBDIR="$HOME/.local/lib/risograph"          # 2.0's Python shell, retired
QSDIR="$CONF/quickshell/risograph"
FONTDIR="$DATA/fonts/risograph"
STAMP=$(date +%Y%m%d-%H%M%S)
BACKUP="$DATA/$RICE/backups/$STAMP"
MANIFEST="$BACKUP/manifest.tsv"
INSTALLED="$BACKUP/installed.tsv"
NO_PACKAGES=0
ASSUME_YES=0

for arg in "$@"; do
    case "$arg" in
        --no-packages) NO_PACKAGES=1 ;;
        --yes|-y) ASSUME_YES=1 ;;
        --help|-h) printf '%s\n' "Usage: ./install.sh [--yes] [--no-packages]"; exit 0 ;;
        *) printf '%s\n' "Unknown option: $arg" >&2; exit 2 ;;
    esac
done

# The installer stays self-contained: it runs before anything is installed, and
# sourcing riso-lib here would overwrite the paths computed above.
if [ -t 1 ]; then
    C_RESET=$(printf '\033[0m'); C_DIM=$(printf '\033[2m')
    C_RED=$(printf '\033[31m');  C_GREEN=$(printf '\033[32m')
    C_YELLOW=$(printf '\033[33m'); C_CYAN=$(printf '\033[36m')
else
    C_RESET=''; C_DIM=''; C_RED=''; C_GREEN=''; C_YELLOW=''; C_CYAN=''
fi

step()  { printf '\n%s>%s %s\n' "$C_CYAN" "$C_RESET" "$*"; }
item()  { printf '  %s%s%s\n' "$C_DIM" "$*" "$C_RESET"; }
ok()    { printf '%s+%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn()  { printf '%s!%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
have()  { command -v "$1" >/dev/null 2>&1; }
first_line() { _l=''; [ -r "$1" ] && IFS= read -r _l < "$1" || true; printf '%s' "$_l"; }

mkdir -p "$CONF" "$DATA/$RICE" "$BIN" "$BACKUP"
: > "$MANIFEST"
: > "$INSTALLED"

# ---------------------------------------------------------------- dependencies
# The whole desktop shell (desk, bar, notices, OSD, panels, lock screen,
# tiling, clipboard) is one Quickshell process on sway, so waybar, mako,
# fuzzel, swaybg, swayidle and swaylock are not needed (swaylock only stands
# in if the shell cannot come back while the screen is locked). Quickshell
# must be 0.3 or later, with its Wayland, i3 (sway's IPC), PAM and
# notification modules: the validation step loads them rather than trusting
# a version number.
REQUIRED="sway swaymsg qs foot grim slurp wl-copy wl-paste rsvg-convert"
OPTIONAL="tmux nvim notify-send pactl playerctl brightnessctl htop setpriv python3 swaylock Xwayland"
APT_PACKAGES="sway quickshell qml6-module-qtquick-shapes qml6-module-qtquick-window
qt6-svg-plugins qt6-wayland foot grim slurp wl-clipboard librsvg2-bin xwayland dbus
tmux neovim libnotify-bin pulseaudio-utils playerctl brightnessctl htop python3
swaylock fonts-inter fonts-jetbrains-mono"

missing=""
for c in $REQUIRED; do have "$c" || missing="$missing $c"; done
fc-list 'Inter' family 2>/dev/null | grep -q . || missing="$missing fonts-inter"
fc-list 'JetBrains Mono' family 2>/dev/null | grep -q . || missing="$missing fonts-jetbrains-mono"

# Load the Quickshell modules the shell imports, headless, and quit: proof
# that this Quickshell can run it (I3IpcListener arrived in 0.3). The
# Wayland types are only compiled, not made: there is no compositor here.
quickshell_ok() {
    have qs || return 1
    _p=$(mktemp -d)
    cat > "$_p/shell.qml" <<'QML'
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.I3
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Notifications
ShellRoot {
    I3IpcListener { subscriptions: [] }
    Component { WlSessionLock {} }
    Component { IdleMonitor {} }
    Component { PamContext {} }
    Component.onCompleted: { console.info("RISO-PROBE-OK"); Qt.callLater(Qt.quit) }
}
QML
    _o=$(QT_QPA_PLATFORM=offscreen QS_DISABLE_CRASH_HANDLER=1 timeout 20 qs --no-color -p "$_p" 2>&1 || true)
    rm -rf "$_p"
    case $_o in *RISO-PROBE-OK*) return 0 ;; esac
    QS_PROBE_ERR=$(printf '%s\n' "$_o" | sed -n 's/.*caused by //p' | tail -n 1)
    return 1
}

check_quickshell() {
    step "Quickshell"
    if quickshell_ok; then
        ok "$(qs --version 2>/dev/null | head -n 1) loads every module the shell needs"
        return 0
    fi
    if have qs; then
        warn "$(qs --version 2>/dev/null | head -n 1) is too old or lacks a module${QS_PROBE_ERR:+ ($QS_PROBE_ERR)}"
    else
        warn "Quickshell is not installed, and this distribution's apt did not provide it"
    fi
    item "riso-build-quickshell can build 0.3 from source (Wayland, sway IPC, PAM, notices;"
    item "it downloads the source and needs build packages; marked untested)"
    [ "$ASSUME_YES" -eq 1 ] && return 0
    printf '  build it now? [y/N] '
    read -r ans || ans=n
    case "$ans" in
        y|Y|yes|YES) sh "$SRC/scripts/riso-build-quickshell" && quickshell_ok && ok "Quickshell built" ;;
        *) warn "the session will have no shell until Quickshell 0.3+ is installed" ;;
    esac
}

check_packages() {
    step "Dependencies"
    absent=''
    for c in $OPTIONAL; do have "$c" || absent="$absent $c"; done
    if [ -z "$missing" ]; then
        ok "all required present"
        [ -z "$absent" ] || item "optional, not installed:$absent"
        return
    fi
    warn "missing:$missing"
    [ "$NO_PACKAGES" -eq 1 ] && { warn "skipping package installation (--no-packages)"; return; }
    have apt-get || { warn "not an apt system; install the commands manually"; return; }
    if [ "$ASSUME_YES" -eq 0 ]; then
        printf '  install the packages from apt? [y/N] '
        read -r ans || ans=n
        case "$ans" in y|Y|yes|YES) ;; *) warn "package installation skipped"; return ;; esac
    fi
    # sudo must stay in the foreground so its password prompt works.
    sudo apt-get update
    # shellcheck disable=SC2086
    if ! sudo apt-get install -y --no-install-recommends $APT_PACKAGES; then
        # One name this release lacks fails the whole transaction: retry one
        # by one, so everything that exists still gets installed.
        warn "retrying package by package"
        for p in $APT_PACKAGES; do
            sudo apt-get install -y --no-install-recommends "$p" >/dev/null 2>&1 || warn "not available: $p"
        done
    fi
    ok "packages installed"
}

# ----------------------------------------------------------------------- backup
backup_path() { # <path> <logical-name>
    src=$1
    rel=$2
    if [ -e "$src" ] || [ -L "$src" ]; then
        mkdir -p "$BACKUP/$(dirname -- "$rel")"
        mv "$src" "$BACKUP/$rel" || return 1
        printf '%s\t%s\n' "$src" "$BACKUP/$rel" >> "$MANIFEST"
        item "saved ${src#"$HOME"/}"
    fi
    return 0
}

# A fresh home lacks parents such as ~/.local/share/fonts: create them first,
# or an absent directory reads as an unwritable one.
writable() { mkdir -p "$(dirname -- "$1")" 2>/dev/null; [ -w "$(dirname -- "$1")" ] || [ -w "$1" ]; }

copy_dir() {
    if ! writable "$2"; then warn "skipping $2 (not writable)"; return 0; fi
    backup_path "$2" "$3" || { warn "skipping $2 (backup failed)"; return 0; }
    mkdir -p "$(dirname -- "$2")"
    cp -R "$1" "$2"
    printf '%s\tdir\n' "$2" >> "$INSTALLED"
}

copy_file() {
    if ! writable "$2"; then warn "skipping $2 (not writable)"; return 0; fi
    backup_path "$2" "$3" || { warn "skipping $2 (backup failed)"; return 0; }
    mkdir -p "$(dirname -- "$2")"
    cp "$1" "$2"
    printf '%s\tfile\n' "$2" >> "$INSTALLED"
}

record() { [ -e "$1" ] && printf '%s\tdir\n' "$1" >> "$INSTALLED" || true; }

# ------------------------------------------------------------------- install
install_rice() {
    # Remember what the user chose; the backup below moves the state away.
    prev_theme=$(first_line "$CONF/risograph/theme")
    prev_wall=$(first_line "$CONF/risograph/wallpaper")
    prev_settings=''
    [ -f "$CONF/risograph/settings" ] && prev_settings=$(cat "$CONF/risograph/settings")
    # 1.x kept the tiling switch in a file of its own
    old_autotile=$(first_line "$CONF/risograph/autotile")

    step "Backing up existing configuration"
    for d in sway foot kitty gtk-3.0 gtk-4.0 tmux nvim risograph quickshell/risograph; do
        backup_path "$CONF/$d" ".config/$d"
    done
    backup_path "$DATA/$RICE/assets" "assets"        # 1.x render cache, unused now
    backup_path "$CONF/fontconfig/conf.d/60-risograph.conf" ".config/fontconfig/conf.d/60-risograph.conf"

    step "Installing configuration, themes, tools and fonts"
    copy_dir "$SRC/config/sway" "$CONF/sway" ".config/sway"
    copy_dir "$SRC/config/risograph" "$CONF/risograph" ".config/risograph"
    copy_dir "$SRC/templates" "$CONF/risograph/templates" ".config/risograph/templates"
    copy_dir "$SRC/themes" "$CONF/risograph/themes" ".config/risograph/themes"
    # the shell itself: Quickshell runs it as `qs -c risograph`
    copy_dir "$SRC/shell" "$QSDIR" ".config/quickshell/risograph"
    # 2.0's Python shell is retired: saved with the backup, off the disk
    backup_path "$LIBDIR" ".local/lib/risograph" || true

    for s in "$SRC"/scripts/riso-*; do
        [ -f "$s" ] || continue
        base=$(basename -- "$s")
        copy_file "$s" "$BIN/$base" "bin/$base"
        chmod 755 "$BIN/$base"
    done
    # Tools dropped from the project would otherwise linger on PATH forever
    # (2.0's riso-ink, riso-menu, riso-power, riso-clipboard, riso-shortcuts...).
    # Back them up before removing: the namespace is ours, the files the user's.
    stale=''
    for f in "$BIN"/riso-*; do
        [ -f "$f" ] || continue
        base=$(basename -- "$f")
        [ -f "$SRC/scripts/$base" ] && continue
        backup_path "$f" "bin/$base" && rm -f "$f"
        stale="$stale $base"
    done
    [ -z "$stale" ] || item "removed stale:$stale"

    # Space Grotesk (the display face) ships as the site's latin subsets, with
    # an alias so "Space Grotesk" finds them; see fonts/60-risograph.conf.
    copy_dir "$SRC/fonts" "$FONTDIR" ".local/share/fonts/risograph"
    rm -f "$FONTDIR/60-risograph.conf"
    copy_file "$SRC/fonts/60-risograph.conf" "$CONF/fontconfig/conf.d/60-risograph.conf" \
        ".config/fontconfig/conf.d/60-risograph.conf"
    have fc-cache && fc-cache "$FONTDIR" >/dev/null 2>&1 || true

    # D-Bus starts the shell, supervised, if a notice arrives before sway
    # has run it (a user-level service file outranks a system daemon's).
    copy_service

    # Restore the choices so a reinstall is not a silent reset.
    if [ -n "$prev_theme" ] && [ -f "$CONF/risograph/themes/$prev_theme/theme.conf" ]; then
        printf '%s\n' "$prev_theme" > "$CONF/risograph/theme"
        item "keeping theme $prev_theme"
    fi
    if [ -n "$prev_wall" ]; then
        printf '%s\n' "$prev_wall" > "$CONF/risograph/wallpaper"
        item "keeping wallpaper $prev_wall"
    fi
    if [ -n "$prev_settings" ]; then
        printf '%s\n' "$prev_settings" > "$CONF/risograph/settings"
        item "keeping settings"
    else
        {
            printf '# Risograph shell settings (riso-ctl set KEY VALUE; riso-ctl --help).\n'
            case $old_autotile in off) printf 'AUTOTILE=off\n' ;; esac
        } > "$CONF/risograph/settings"
    fi
    item "$(ls "$BIN"/riso-* 2>/dev/null | wc -l | tr -d ' ') tools -> ${BIN#"$HOME"/}"
    item "$("$BIN/riso-themes" 2>/dev/null | wc -l | tr -d ' ') themes, $(ls "$CONF"/risograph/themes/_wallpapers/*.svg 2>/dev/null | wc -l | tr -d ' ') wallpaper compositions"
}

copy_service() {
    svc="$DATA/dbus-1/services/org.freedesktop.Notifications.service"
    backup_path "$svc" ".local/share/dbus-1/services/org.freedesktop.Notifications.service"
    mkdir -p "$(dirname -- "$svc")"
    printf '[D-BUS Service]\nName=org.freedesktop.Notifications\nExec=%s --shell\n' \
        "$BIN/riso-session" > "$svc"
    printf '%s\tfile\n' "$svc" >> "$INSTALLED"
}

warm_previews() {
    [ -x "$BIN/riso-preview" ] || return 0
    n=$("$BIN/riso-preview" all 2>/dev/null | wc -l | tr -d ' ')
    item "$n wallpaper previews cached"
}

render() {
    step "Rendering theme"
    # Inside a running sway session this also reloads sway, kitty and tmux.
    "$BIN/riso-theme"
    record "$CONF/foot"
    record "$CONF/kitty"
    record "$CONF/gtk-3.0"
    record "$CONF/gtk-4.0"
    record "$CONF/tmux"
    record "$CONF/nvim"
}

install_prompt() {
    begin="# >>> risograph prompt >>>"
    end="# <<< risograph prompt <<<"
    for rc in .bashrc .zshrc; do
        target="$HOME/$rc"
        # zsh: only when it is in use
        if [ "$rc" = .zshrc ] && [ ! -f "$target" ]; then
            case ${SHELL:-} in */zsh) ;; *) continue ;; esac
        fi
        if [ -f "$target" ] && grep -F "$begin" "$target" >/dev/null 2>&1; then
            item "prompt already sourced from $rc"
            continue
        fi
        backup_path "$target" "$rc" || continue
        {
            [ -f "$BACKUP/$rc" ] && cat "$BACKUP/$rc" || true
            printf '\n%s\n' "$begin"
            printf '%s\n' '_riso_p="${XDG_CONFIG_HOME:-$HOME/.config}/risograph/prompt.sh"'
            printf '%s\n' '[ -r "$_riso_p" ] && . "$_riso_p"; unset _riso_p'
            printf '%s\n' "$end"
        } > "$target"
        printf '%s\tfile\n' "$target" >> "$INSTALLED"
        item "prompt sourced from $rc"
    done
}

write_rollback() {
    rb="$BACKUP/rollback.sh"
    cat > "$rb" <<'ROLLBACK'
#!/bin/sh
set -eu
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TAB=$(printf '\t')
if [ -f "$DIR/installed.tsv" ]; then
    while IFS="$TAB" read -r path kind; do
        [ -n "${path:-}" ] || continue
        [ -e "$path" ] || [ -L "$path" ] || continue
        rm -rf "$path"
        printf 'removed %s\n' "$path"
    done < "$DIR/installed.tsv"
fi
if [ -f "$DIR/manifest.tsv" ]; then
    while IFS="$TAB" read -r original saved; do
        [ -n "${original:-}" ] || continue
        [ -e "$saved" ] || [ -L "$saved" ] || continue
        mkdir -p "$(dirname -- "$original")"
        rm -rf "$original"
        mv "$saved" "$original"
        printf 'restored %s\n' "$original"
    done < "$DIR/manifest.tsv"
fi
command -v fc-cache >/dev/null 2>&1 && fc-cache >/dev/null 2>&1 || true
[ -f /usr/share/wayland-sessions/risograph.desktop ] &&
    printf '%s\n' "The login entry stays: sudo rm /usr/share/wayland-sessions/risograph.desktop"
printf '%s\n' "Rollback complete."
ROLLBACK
    chmod 755 "$rb"
}

# ------------------------------------------------------------ live session
# Inside sway, a shell already running is restarted on the new files.
#
# Run from an X11 session (the i3 editions), the shell there must stop first:
# Quickshell reloads its config when the files change, and this one only
# runs on Wayland. 2.0's Python shell and its session loop go too: the
# riso-* tools it calls are replaced. The X11 session stays up, without its
# shell, until you log out and pick the Risograph (Wayland) session.
in_sway() { [ -n "${SWAYSOCK:-}" ]; }

retire_x11_shell() {
    in_sway && return 0
    found=''
    if have qs && qs -c risograph ipc call riso cmd ping >/dev/null 2>&1; then
        qs -c risograph ipc call riso cmd quit >/dev/null 2>&1 || true
        found=" quickshell"
    fi
    for h in riso-ink riso-ink-bar riso-ink-notify riso-display-watch riso-autotile riso-welcome; do
        pgrep -u "$(id -u)" -f "$BIN/$h" >/dev/null 2>&1 && found="$found $h"
    done
    [ -n "$found" ] || return 0
    step "Previous session"
    pkill -u "$(id -u)" -x riso-session 2>/dev/null || true
    for h in riso-ink riso-ink-bar riso-ink-notify riso-display-watch riso-autotile riso-welcome; do
        pkill -u "$(id -u)" -f "$BIN/$h" 2>/dev/null || true
    done
    item "stopped the X11 edition's shell:$found"
    item "log out and pick the Risograph session to start this one"
}

upgrade_session() {
    in_sway || return 0
    if have qs && qs -c risograph ipc call riso cmd ping >/dev/null 2>&1; then
        step "Live session"
        qs -c risograph ipc call riso cmd restart >/dev/null 2>&1 || true
        item "restarted the shell on the new files"
    elif have swaymsg; then
        step "Live session"
        setsid "$BIN/riso-session" --shell >/dev/null 2>&1 </dev/null &
        item "started the shell"
    fi
}

# The login screen's entry: /usr/share/wayland-sessions is root's, so this
# asks for sudo, and only when someone is at the terminal to answer.
SESSION_FILE=/usr/share/wayland-sessions/risograph.desktop
install_session_entry() {
    step "Login session"
    want=$(printf '[Desktop Entry]\nName=Risograph\nComment=Quickshell on sway, drawn on the CPU for VMs\nExec=%s\nType=Application\nDesktopNames=sway\n' "$BIN/riso-start")
    if [ -f "$SESSION_FILE" ] && [ "$(cat "$SESSION_FILE")" = "$want" ]; then
        ok "the login screen offers Risograph"
        return 0
    fi
    if [ ! -t 0 ] || ! have sudo; then
        item "no terminal to ask for sudo: add the login entry later with"
        item "  sudo sh -c 'cat > $SESSION_FILE' < ${BACKUP#"$HOME"/}/risograph.desktop"
        item "or start it from a console: riso-start"
        printf '%s\n' "$want" > "$BACKUP/risograph.desktop"
        return 0
    fi
    printf '  add "Risograph" to the login screen (sudo, %s)? [Y/n] ' "$SESSION_FILE"
    read -r ans || ans=n
    case "$ans" in n|N|no|NO)
        item "skipped: start it from a console with riso-start"
        return 0 ;;
    esac
    printf '%s\n' "$want" > "$BACKUP/risograph.desktop"
    if sudo install -D -m 644 "$BACKUP/risograph.desktop" "$SESSION_FILE"; then
        ok "the login screen offers Risograph"
    else
        warn "could not write $SESSION_FILE: start it from a console with riso-start"
    fi
}

# ------------------------------------------------------------------- validation
session() { [ -n "${WAYLAND_DISPLAY:-}" ] || [ -n "${DISPLAY:-}" ]; }


status=0
pass() { printf '  %s+%s %-16s %sok%s\n'      "$C_GREEN" "$C_RESET" "$1" "$C_DIM" "$C_RESET"; }
fail() { printf '  %sx%s %-16s %s\n'          "$C_RED"   "$C_RESET" "$1" "$2"; status=1; }
skip() { printf '  %s-  %-16s %s%s\n'         "$C_DIM"   "$1" "$2" "$C_RESET"; }

validate() {
    step "Validating"

    bad=''
    for s in "$BIN"/riso-*; do
        [ -f "$s" ] || continue
        case $(head -1 "$s") in
            *python*) python3 -c 'import sys
compile(open(sys.argv[1]).read(), sys.argv[1], "exec")' "$s" 2>/dev/null \
                          || bad="$bad $(basename -- "$s")" ;;
            *)        sh -n "$s" 2>/dev/null \
                          || bad="$bad $(basename -- "$s")" ;;
        esac
    done
    [ -z "$bad" ] && pass "scripts" || fail "scripts" "syntax:$bad"

    if [ -f "$CONF/risograph/prompt.sh" ]; then
        bad=''
        bash -n "$CONF/risograph/prompt.sh" 2>/dev/null || bad="$bad bash"
        if have zsh; then zsh -n "$CONF/risograph/prompt.sh" 2>/dev/null || bad="$bad zsh"; fi
        [ -z "$bad" ] && pass "prompt" || fail "prompt" "syntax error:$bad"
    fi

    # (headless: checking a config needs no seat, no GPU and no screen)
    if have sway; then
        out=$(WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 sway -C -c "$CONF/sway/config" 2>&1) \
            && pass "sway" || fail "sway" "$(printf '%s\n' "$out" | grep -i error | head -n 1)"
    fi

    if have foot; then
        foot --check-config >/dev/null 2>&1 \
            && pass "foot" || fail "foot" "config rejected by foot --check-config"
    fi

    # The lock screen asks PAM through the "login" stack, as swaylock does.
    [ -f /etc/pam.d/login ] && pass "pam" ||
        fail "pam" "no /etc/pam.d/login: the lock screen could not check a password"

    # The shell: Quickshell compiles every file of it, the panels included,
    # without creating a window or starting anything (RISO_CHECK), and quits.
    # Its windows are layer-shell surfaces, which only exist against a
    # running compositor.
    if ! have qs; then
        fail "shell" "Quickshell (qs) is not installed"
    elif ! session; then
        skip "shell" "no compositor here (check later, in sway: riso-ctl check)"
    else
        if [ -n "${WAYLAND_DISPLAY:-}" ]; then platform=wayland; else platform=xcb; fi
        files=$(cd "$QSDIR" && find . -name '*.qml' ! -name shell.qml ! -path './services/*' |
                sed 's|^\./||' | sort | tr '\n' ' ')
        out=$(RISO_CHECK="$files" QT_QPA_PLATFORM=$platform QT_QUICK_BACKEND=software \
              QS_DISABLE_CRASH_HANDLER=1 timeout 30 qs --no-color -p "$QSDIR" 2>&1 || true)
        case $out in
            *RISO-CHECK-OK*) pass "shell" ;;
            *) why=$(printf '%s\n' "$out" | sed -n 's/.*RISO-CHECK-ERROR //p; s/.*caused by //p' | head -n 1)
               fail "shell" "${why:-did not load: run qs -p ${QSDIR#"$HOME"/}}" ;;
        esac
    fi

    if have fc-match; then
        case $(fc-match -f '%{family}' 'Space Grotesk:bold' 2>/dev/null) in
            *"Space Grotesk"*) pass "fonts" ;;
            *) fail "fonts" "Space Grotesk does not resolve (fc-cache?)" ;;
        esac
    fi

    if have tmux; then
        if tmux -L risovalidate -f /dev/null new-session -d -s v \; \
                source-file "$CONF/tmux/tmux.conf" >/dev/null 2>&1; then
            pass "tmux"
        else
            fail "tmux" "config had errors"
        fi
        tmux -L risovalidate kill-server >/dev/null 2>&1 || true
    fi

    if have nvim; then
        out=$(timeout 10 nvim --headless -u "$CONF/nvim/init.lua" +qa 2>&1 || true)
        [ -z "$out" ] && pass "neovim" || fail "neovim" "config had errors"
    fi

    # Previews must actually render, or the background panel shows no sheets.
    if [ -x "$BIN/riso-preview" ]; then
        p=$("$BIN/riso-preview" halftone 2>/dev/null || true)
        [ -s "${p:-/nonexistent}" ] && pass "previews" || fail "previews" "riso-preview halftone failed"
    fi
    [ -s "${XDG_CACHE_HOME:-$HOME/.cache}/risograph/grain-dark.png" ] && pass "paper grain" ||
        skip "paper grain" "not drawn (rsvg-convert?)"

    # Every theme must define the eight tokens and a valid variant.
    bad=''
    for tconf in "$CONF/risograph/themes"/*/theme.conf; do
        [ -f "$tconf" ] || continue
        (
            NAME=; VARIANT=; WALLPAPER=
            PAPER=; CARD=; INK=; MUTED=; RED=; CYAN=; YELLOW=; VIOLET=
            # shellcheck disable=SC1090
            . "$tconf"
            for v in PAPER CARD INK MUTED RED CYAN YELLOW VIOLET WALLPAPER; do
                eval "[ -n \"\$$v\" ]" || exit 1
            done
            case "$VARIANT" in dark|light) ;; *) exit 1 ;; esac
            [ -f "$CONF/risograph/themes/_wallpapers/$WALLPAPER.svg" ] || exit 1
        ) >/dev/null 2>&1 || bad="$bad $(basename -- "$(dirname -- "$tconf")")"
    done
    count=$("$BIN/riso-themes" 2>/dev/null | wc -l | tr -d ' ')
    [ -z "$bad" ] && pass "themes" || fail "themes" "invalid:$bad"
    [ "${count:-0}" -gt 0 ] || fail "themes" "none found"
}

main() {
    printf '%s\n' "RISOGRAPH CYBER 3.0 (Wayland: Quickshell on sway) — installer"
    check_packages
    check_quickshell
    retire_x11_shell
    install_rice
    render
    warm_previews
    install_prompt
    write_rollback
    install_session_entry
    upgrade_session
    validate

    theme=$(first_line "$CONF/risograph/theme"); theme=${theme:-riso-dark}
    wall=$(first_line "$CONF/risograph/wallpaper"); wall=${wall:-halftone}
    step "Done"
    if [ "$status" -eq 0 ]; then ok "everything validated"
    else warn "finished with warnings (see above)"; fi
    printf '  %-9s %s (wallpaper: %s)\n' "theme" "$theme" "$wall"
    printf '  %-9s %s\n' "themes" "$("$BIN/riso-themes" 2>/dev/null | tr '\n' ' ')"
    printf '  %-9s %s\n' "rollback" "${BACKUP#"$HOME"/}/rollback.sh"
    printf '\n  Log out and pick the Risograph session (or, from a console: riso-start).\n'
    printf '  %sSUPER+K%s keys   %sSUPER+SPACE%s apps   %sSUPER+ALT+SPACE%s menu   %sSUPER+SHIFT+CTRL+SPACE%s theme\n\n' \
        "$C_CYAN" "$C_RESET" "$C_CYAN" "$C_RESET" "$C_CYAN" "$C_RESET" "$C_CYAN" "$C_RESET"
}

main "$@"
