#!/bin/sh
# Risograph installer: sway + the Risograph shell, for a Kali (or Debian)
# VM used for CTF work and videos.
#
#   ./install.sh                 everything, asking before sudo steps
#   ./install.sh --yes           no questions
#   ./install.sh --no-packages   do not run apt (install the list yourself)
#   ./install.sh --no-session    no login-screen entry (start with `riso start`)
#   ./install.sh --no-prompt     leave ~/.bashrc and ~/.zshrc alone
#   ./install.sh --no-tmux       leave the tmux config alone
#
# Every file it replaces is copied first to
# ~/.local/state/risograph/backup-<time>/, with a rollback.sh there that
# puts things back. Running it again upgrades in place.
set -eu

REPO=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
YES=0 PACKAGES=1 SESSION=1 PROMPT=1 TMUX=1
for arg in "$@"; do
    case $arg in
        -y|--yes) YES=1 ;;
        --no-packages) PACKAGES=0 ;;
        --no-session) SESSION=0 ;;
        --no-prompt) PROMPT=0 ;;
        --no-tmux) TMUX=0 ;;
        -h|--help) awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"; exit 0 ;;
        *) echo "install.sh: unknown option $arg (--help)" >&2; exit 2 ;;
    esac
done

# ------------------------------------------------------------------ output
if [ -t 1 ]; then
    B=$(printf '\033[1m') D=$(printf '\033[2m') R=$(printf '\033[31m') C=$(printf '\033[36m')
    Y=$(printf '\033[33m') X=$(printf '\033[0m')
else
    B= D= R= C= Y= X=
fi
step() { printf '\n%s▌ %s%s\n' "$B" "$*" "$X"; }
info() { printf '  %s%s%s\n' "$D" "$*" "$X"; }
ok()   { printf '  %s+%s %s\n' "$C" "$X" "$*"; }
warn() { printf '  %s!%s %s\n' "$Y" "$X" "$*"; }
die()  { printf '%sinstall.sh:%s %s\n' "$R" "$X" "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
ask() {
    [ "$YES" = 1 ] && return 0
    [ -t 0 ] || return 1
    printf '  %s?%s %s [Y/n] ' "$Y" "$X" "$1"
    read -r _a || return 1
    case $_a in ''|y|Y|yes|Yes) return 0 ;; *) return 1 ;; esac
}

[ "$(id -u)" != 0 ] || die "run it as your user, not root: it installs into your home and asks sudo when it must"
: "${HOME:?HOME is not set}"
for f in bin/riso bin/riso-htb bin/extractPorts shell/shell.qml sway/config themes/dark.theme templates/foot.ini; do
    [ -f "$REPO/$f" ] || die "incomplete checkout: $f is missing"
done

CONF=${XDG_CONFIG_HOME:-$HOME/.config}
DATA=${XDG_DATA_HOME:-$HOME/.local/share}
STATE=${XDG_STATE_HOME:-$HOME/.local/state}
RDATA=$DATA/risograph
STAMP=$(date +%Y%m%d-%H%M%S)
BACKUP=$STATE/risograph/backup-$STAMP
UPGRADE=0
[ -f "$RDATA/VERSION" ] && UPGRADE=1

printf '%sRisograph%s %s\n' "$B" "$X" "$(sed -n 's/^VERSION=//p' "$REPO/bin/riso")"
[ "$UPGRADE" = 1 ] && info "an earlier install is there: upgrading it"

# ---------------------------------------------------------------- packages
# qt6-wayland: Qt's Wayland plugin, which the shell draws through. Debian
# packages it apart and quickshell does not depend on it. swaybg paints the
# wallpaper if the shell ever cannot start.
REQUIRED="sway swaybg quickshell qt6-wayland foot grim slurp wl-clipboard jq libnotify-bin xwayland fontconfig python3"
OPTIONAL="wf-recorder swaylock xdg-desktop-portal-wlr tmux"

missing_packages() {
    for p in "$@"; do
        dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q "install ok installed" || printf '%s ' "$p"
    done
}
# The version apt would install, or nothing when no source has the package.
candidate() {
    LC_ALL=C apt-cache policy "$1" 2>/dev/null | sed -n 's/^ *Candidate: //p' | grep -v '^(none)$' | head -n 1
}
# Quickshell is newer than most stable releases: Debian 13 and Parrot 7
# carry it in their backports (Parrot turns those on by itself).
quickshell_source_help() {
    cat >&2 <<'MSG'
  Debian 13: add trixie-backports, for example as
      /etc/apt/sources.list.d/backports.sources:
          Types: deb
          URIs: http://deb.debian.org/debian
          Suites: trixie-backports
          Components: main
          Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
  Parrot 7: echo-backports is on by default (Suites: echo echo-backports
      in /etc/apt/sources.list.d/parrot.sources)
  Kali: kali-rolling has it.
  Then run sudo apt-get update and ./install.sh again.
MSG
}

step "Packages"
if [ "$PACKAGES" = 0 ]; then
    info "skipped (--no-packages); the desktop needs: $REQUIRED"
    info "and uses, when there: $OPTIONAL"
elif ! have apt-get || ! have dpkg-query; then
    warn "no apt here: install these with your package manager: $REQUIRED ($OPTIONAL optional)"
else
    need=$(missing_packages $REQUIRED $OPTIONAL)
    if [ -z "$need" ]; then
        ok "all there"
    else
        info "to install: $need"
        if ask "Install them with sudo apt-get?"; then
            sudo apt-get update -qq || die "apt-get update failed; fix it or rerun with --no-packages"
            case " $need " in *" quickshell "*)
                qv=$(candidate quickshell)
                if [ -z "$qv" ]; then
                    printf '%sinstall.sh:%s quickshell is not in your apt sources.\n' "$R" "$X" >&2
                    quickshell_source_help; exit 1
                elif dpkg --compare-versions "$qv" lt 0.3; then
                    printf '%sinstall.sh:%s apt has quickshell %s; Risograph needs 0.3 or later.\n' "$R" "$X" "$qv" >&2
                    quickshell_source_help; exit 1
                fi
                info "quickshell $qv" ;;
            esac
            # shellcheck disable=SC2086
            sudo apt-get install -y --no-install-recommends $need ||
                die "apt-get failed; fix it or rerun with --no-packages"
            ok "installed"
        else
            warn "skipped: the desktop will not start without $(missing_packages $REQUIRED)"
        fi
    fi
fi

if have dpkg-query; then
    qv=$(dpkg-query -W -f='${Version}' quickshell 2>/dev/null || true)
    if [ -n "$qv" ] && dpkg --compare-versions "$qv" lt 0.3; then
        warn "quickshell $qv is installed; Risograph needs 0.3 or later (backports)"
    fi
fi

# ----------------------------------------------------------------- backups
# A file of ours from an earlier install is not backed up again.
mkdir -p "$BACKUP"
: > "$BACKUP/created"
: > "$BACKUP/saved"

ours() { # file: written by Risograph?
    [ -f "$1" ] && head -n 3 "$1" | grep -q "Risograph\|riso theme"
}
# Saved by an earlier install: that copy is the original, keep it alone.
# A backup its rollback already used (marked "undone") no longer counts.
saved_before() {
    for _s in "$STATE"/risograph/backup-*/saved; do
        [ -f "$_s" ] && [ "$_s" != "$BACKUP/saved" ] && [ ! -e "${_s%/*}/undone" ] &&
            grep -qxF "$1" "$_s" && return 0
    done
    return 1
}
created_before() {
    for _s in "$STATE"/risograph/backup-*/created; do
        [ -f "$_s" ] && [ "$_s" != "$BACKUP/created" ] && [ ! -e "${_s%/*}/undone" ] &&
            grep -qxF "$1" "$_s" && return 0
    done
    return 1
}
created() { # path: did not exist before Risograph
    created_before "$1" || printf '%s\n' "$1" >> "$BACKUP/created"
}
save() { # file: keep a copy before it changes
    [ -e "$1" ] || { created "$1"; return 0; }
    ours "$1" && return 0
    saved_before "$1" && return 0
    created_before "$1" && return 0
    rel=${1#"$HOME"/}
    mkdir -p "$BACKUP/files/$(dirname -- "$rel")"
    cp -p "$1" "$BACKUP/files/$rel"
    printf '%s\n' "$1" >> "$BACKUP/saved"
}
# Files changed in place (a block added): saved once, the first time.
save_once() {
    [ -e "$1" ] || { created "$1"; return 0; }
    grep -q ">>> risograph >>>" "$1" 2>/dev/null && return 0
    saved_before "$1" && return 0
    created_before "$1" && return 0
    rel=${1#"$HOME"/}
    mkdir -p "$BACKUP/files/$(dirname -- "$rel")"
    cp -p "$1" "$BACKUP/files/$rel"
    printf '%s\n' "$1" >> "$BACKUP/saved"
}

# A block between markers, added once; the rollback takes it out again.
add_block() { # file line...
    _f=$1; shift
    if grep -q ">>> risograph >>>" "$_f" 2>/dev/null; then return 0; fi
    save_once "$_f"
    mkdir -p "$(dirname -- "$_f")"
    {
        # A last line without its newline gets one, so the block starts a
        # line of its own (and taking the block out leaves the file as it was).
        if [ -s "$_f" ] && [ -n "$(tail -c 1 "$_f")" ]; then printf '\n'; fi
        printf '# >>> risograph >>>\n'
        for _l in "$@"; do printf '%s\n' "$_l"; done
        printf '# <<< risograph <<<\n'
    } >> "$_f"
    printf '%s\n' "$_f" >> "$BACKUP/blocks"
}

# ------------------------------------------------------------------- files
step "Files"
copy_tree() { # src dst: replace dst with a copy of src
    rm -rf "$2.new" && cp -R "$1" "$2.new" && rm -rf "$2" && mv "$2.new" "$2"
}
# Folders made here go on the undo list too, emptied first, removed only if
# nothing else of yours is in them.
mkdir_noted() {
    for _d in "$@"; do
        [ -d "$_d" ] || { created "rmdir:$_d"; mkdir -p "$_d"; }
    done
}
mkdir_noted "$HOME/.local" "$DATA"
[ -d "$RDATA" ] || created "$RDATA"
mkdir_noted "$HOME/.local/bin"
mkdir -p "$RDATA" "$RDATA/bin" "$RDATA/sway"
copy_tree "$REPO/shell" "$RDATA/shell"
copy_tree "$REPO/themes" "$RDATA/themes"
copy_tree "$REPO/templates" "$RDATA/templates"
copy_tree "$REPO/wallpapers" "$RDATA/wallpapers"
cp "$REPO/sway/base.conf" "$REPO/sway/keys.conf" "$RDATA/sway/"
cp "$REPO/prompt/prompt.sh" "$RDATA/prompt.sh"
cp "$REPO/config/tmux.conf" "$RDATA/tmux.conf"
cp "$REPO/bin/riso" "$RDATA/bin/riso.new" && chmod 755 "$RDATA/bin/riso.new" && mv "$RDATA/bin/riso.new" "$RDATA/bin/riso"
cp "$REPO/bin/riso-htb" "$RDATA/bin/riso-htb.new" && chmod 755 "$RDATA/bin/riso-htb.new" && mv "$RDATA/bin/riso-htb.new" "$RDATA/bin/riso-htb"
cp "$REPO/bin/extractPorts" "$RDATA/bin/extractPorts.new" && chmod 755 "$RDATA/bin/extractPorts.new" && mv "$RDATA/bin/extractPorts.new" "$RDATA/bin/extractPorts"
sed -n 's/^VERSION=/VERSION=/p' "$REPO/bin/riso" > "$RDATA/VERSION"
ok "$RDATA"

# riso, and extractPorts for the nmap scans (a function of the same name in
# the shell's rc file still wins over it).
for b in riso extractPorts; do
    if [ -e "$HOME/.local/bin/$b" ] && [ ! -L "$HOME/.local/bin/$b" ]; then save "$HOME/.local/bin/$b"; fi
    [ -e "$HOME/.local/bin/$b" ] || created "$HOME/.local/bin/$b"
    ln -sfn "$RDATA/bin/$b" "$HOME/.local/bin/$b"
    ok "~/.local/bin/$b"
done

FONTS=$DATA/fonts/risograph
mkdir_noted "$DATA/fonts"
[ -d "$FONTS" ] || created "$FONTS"
mkdir -p "$FONTS"
cp "$REPO"/fonts/*.ttf "$REPO"/fonts/*.txt "$FONTS/"
fc-cache -f "$FONTS" >/dev/null 2>&1 || warn "fc-cache failed: run fc-cache -f"
ok "fonts: Space Grotesk, Inter, JetBrains Mono, Lucide icons"

# sway: our config, your additions in config.d
mkdir_noted "$CONF/sway"
save "$CONF/sway/config"
[ -d "$CONF/sway/risograph" ] || created "$CONF/sway/risograph"
[ -d "$CONF/sway/config.d" ] || created "rmdir:$CONF/sway/config.d"
mkdir -p "$CONF/sway/risograph" "$CONF/sway/config.d"
cp "$REPO/sway/config" "$CONF/sway/config"
[ -e "$CONF/sway/risograph/outputs.conf" ] || printf '# riso display: screen modes kept across logins\n' > "$CONF/sway/risograph/outputs.conf"
if [ -z "$(ls -A "$CONF/sway/config.d" 2>/dev/null)" ]; then
    created "$CONF/sway/config.d/00-yours.conf"
    printf '%s\n' "# Your own sway settings: any *.conf here is read after Risograph's." \
        "# For example: output Virtual-1 mode 1920x1080" > "$CONF/sway/config.d/00-yours.conf"
fi
ok "~/.config/sway (your own settings: config.d/)"

# Settings: kept across upgrades
mkdir_noted "$CONF/risograph" "$CONF/risograph/wallpapers"
if [ ! -e "$CONF/risograph/settings" ]; then
    created "$CONF/risograph/settings"
    printf '%s\n' "# Risograph settings: riso set KEY VALUE, riso settings lists them all." > "$CONF/risograph/settings"
fi
ok "~/.config/risograph (settings, wallpapers/ for your own)"

# A wallpaper picked from a set this version replaced: the choice goes, so
# the theme shows its own (the desk would fall back to it anyway).
wall_names=$("$RDATA/bin/riso" wall names | cut -f1)
for wall_key in WALLPAPER_DARK WALLPAPER_LIGHT; do
    [ -n "$wall_names" ] || break
    grep -q "^$wall_key=" "$CONF/risograph/settings" || continue
    wall_name=$("$RDATA/bin/riso" get "$wall_key")
    printf '%s\n' "$wall_names" | grep -qxF -- "$wall_name" && continue
    { grep -v "^$wall_key=" "$CONF/risograph/settings" || true; } > "$CONF/risograph/settings.new" &&
        mv -f "$CONF/risograph/settings.new" "$CONF/risograph/settings"
    case $wall_key in *DARK) wall_theme=dark ;; *) wall_theme=light ;; esac
    ok "wallpaper $wall_name is gone: the $wall_theme theme shows $("$RDATA/bin/riso" get "$wall_key")"
done

# Themed files: rendered by riso, backed up first
mkdir_noted "$CONF/foot" "$CONF/gtk-3.0" "$CONF/gtk-4.0"
save "$CONF/foot/foot.ini"
save_once "$CONF/gtk-3.0/settings.ini"
save_once "$CONF/gtk-4.0/settings.ini"
"$RDATA/bin/riso" render || die "riso render failed"
ok "theme: sway colours, foot, GTK ($("$RDATA/bin/riso" get THEME))"

# The screen's best mode, unless one was chosen before (riso display): a
# VM's screen would open at the hypervisor's default, 1280x800 on QEMU.
"$RDATA/bin/riso" display init 2>&1 | while IFS= read -r l; do ok "screen $l"; done

if [ "$PROMPT" = 1 ]; then
    for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
        case $rc in
            *zshrc) [ -e "$rc" ] || [ "${SHELL##*/}" = zsh ] || continue ;;
            *bashrc) [ -e "$rc" ] || [ "${SHELL##*/}" = bash ] || continue ;;
        esac
        add_block "$rc" '[ -r "$HOME/.local/share/risograph/prompt.sh" ] && . "$HOME/.local/share/risograph/prompt.sh"'
        ok "prompt: ${rc#"$HOME"/} (RHOST, LHOST, TARGET, CASE)"
    done
else
    info "prompt skipped (--no-prompt)"
fi

if [ "$TMUX" = 1 ]; then
    if [ -e "$HOME/.tmux.conf" ]; then tconf=$HOME/.tmux.conf; else tconf=$CONF/tmux/tmux.conf; mkdir_noted "$CONF/tmux"; fi
    add_block "$tconf" 'source-file -q ~/.local/share/risograph/tmux.conf'
    ok "tmux: ${tconf#"$HOME"/}"
fi

# ----------------------------------------------------------------- session
step "Login screen"
SESSION_FILE=/usr/share/wayland-sessions/risograph.desktop
WRAPPER=/usr/local/bin/risograph-session
if [ "$SESSION" = 0 ]; then
    info "skipped (--no-session): from a text console, log in and run: riso start"
elif [ -f "$SESSION_FILE" ] && [ -x "$WRAPPER" ] && grep -q 'riso" start' "$WRAPPER"; then
    ok "the Risograph session is there"
elif ask "Add a \"Risograph\" session to the login screen (sudo)?"; then
    tmp=$(mktemp -d)
    cat > "$tmp/risograph.desktop" <<'EOF'
[Desktop Entry]
Name=Risograph
Comment=sway with the Risograph shell, for CTF work and videos
Exec=/usr/local/bin/risograph-session
Type=Application
DesktopNames=sway
EOF
    cat > "$tmp/risograph-session" <<'EOF'
#!/bin/sh
# The login screen's "Risograph" session (installed by Risograph's
# install.sh). Starts the desktop of whoever logs in, or plain sway for a
# user without it.
if [ -x "$HOME/.local/bin/riso" ]; then exec "$HOME/.local/bin/riso" start; fi
exec sway
EOF
    if sudo install -D -m 644 "$tmp/risograph.desktop" "$SESSION_FILE" &&
        sudo install -D -m 755 "$tmp/risograph-session" "$WRAPPER"; then
        ok "$SESSION_FILE"
        created "sudo:$SESSION_FILE"
        created "sudo:$WRAPPER"
    else
        warn "not added: start the desktop from a console with: riso start"
    fi
    rm -rf "$tmp"
else
    info "skipped: from a text console, log in and run: riso start"
fi

# ----------------------------------------------------------------- rollback
cat > "$BACKUP/rollback.sh" <<EOF
#!/bin/sh
# Undo the Risograph install of $STAMP: put the saved files back, remove
# the ones it created and the blocks it added to your shell and tmux files.
set -u
B="$BACKUP"
HOME_DIR="$HOME"
EOF
cat >> "$BACKUP/rollback.sh" <<'EOF'
if [ -e "$B/undone" ]; then
    echo "This install was already undone."
    exit 0
fi
# Files Risograph replaced: the copies go back.
while IFS= read -r f; do
    [ -n "$f" ] || continue
    grep -qxF "$f" "$B/blocks" 2>/dev/null && continue    # only its block goes, below
    rel=${f#"$HOME_DIR"/}
    [ -e "$B/files/$rel" ] && cp -p "$B/files/$rel" "$f" && echo "restored $f"
done < "$B/saved"
# Files Risograph added a block to: the block goes and your later edits
# stay (the copy from before the install is still in files/).
if [ -f "$B/blocks" ]; then
    while IFS= read -r f; do
        [ -f "$f" ] || continue
        sed -i '/^# >>> risograph >>>$/,/^# <<< risograph <<<$/d' "$f" && echo "cleaned $f"
    done < "$B/blocks"
fi
# Newest first: a file goes before the folder it was made in.
sed -n '1!G;h;$p' "$B/created" | while IFS= read -r f; do
    case $f in
        '') ;;
        sudo:*) sudo rm -f "${f#sudo:}" && echo "removed ${f#sudo:}" ;;
        # a folder you may have put things in: only if it is empty
        rmdir:*) rmdir "${f#rmdir:}" 2>/dev/null && echo "removed ${f#rmdir:}" ;;
        *) rm -rf "$f" && echo "removed $f" ;;
    esac
done
fc-cache -f >/dev/null 2>&1
date > "$B/undone"
echo "Risograph is out. Log out and pick your old session."
echo "Kept: your case folders, and the box you were on (~/.local/state/risograph)."
EOF
chmod 755 "$BACKUP/rollback.sh"
if [ "$UPGRADE" = 1 ] && [ ! -s "$BACKUP/saved" ] && [ ! -s "$BACKUP/created" ] && [ ! -f "$BACKUP/blocks" ]; then
    # Nothing new to undo: drop the empty backup.
    rm -rf "$BACKUP"
    BACKUP=
fi

# ------------------------------------------------------------------- check
step "Check"
if have sway; then
    # sway -C still opens a backend: a headless one needs no seat or screen.
    rt=$(mktemp -d)
    if out=$(env XDG_RUNTIME_DIR="$rt" WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 \
            WLR_RENDERER=pixman sway -C -c "$CONF/sway/config" 2>&1); then
        ok "sway accepts the config"
    else
        warn "sway -C complains:"
        printf '%s\n' "$out" | grep -i "error" | sed 's/^/      /' | tail -n 8
    fi
    rm -rf "$rt"
fi
if have foot; then
    if foot --check-config >/dev/null 2>&1; then ok "foot accepts foot.ini"
    else warn "foot --check-config complains (an old foot?): $(foot --check-config 2>&1 | head -n 2)"; fi
fi
"$RDATA/bin/riso" doctor || true

step "Done"
if [ -z "$BACKUP" ]; then
    for _d in "$STATE"/risograph/backup-*; do
        [ -d "$_d" ] && [ ! -e "$_d/undone" ] && { BACKUP=$_d; break; }
    done
fi
if [ -n "$BACKUP" ]; then info "undo: $BACKUP/rollback.sh"; fi
printf '  Log out and pick %sRisograph%s on the login screen (or run %sriso start%s on a console).\n' "$B" "$X" "$B" "$X"
printf '  Then: %sSUPER T%s sets the box, %sSUPER F1%s shows every key, %sriso help%s the rest.\n' "$B" "$X" "$B" "$X" "$B" "$X"
