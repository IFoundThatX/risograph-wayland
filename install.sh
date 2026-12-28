#!/bin/sh
# Risograph installer: sway + the Risograph shell, for a Parrot, Kali or
# Debian VM used for CTF work and videos. --help lists its options.
#
# Every file it replaces is copied first to
# ~/.local/state/risograph/backup-<time>/, with a rollback.sh there that
# puts things back. Running it again upgrades in place, and adds to the
# same backup.
set -eu

REPO=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

# ------------------------------------------------------------------ output
# As riso prints: a stamp, parts and rows that begin in one column, and words
# too many for the terminal go on under their own start. A path stays whole.
# The rollback prints with the same lines: they are copied into it as they are.
COLS=0
if [ -t 1 ]; then
    B=$(printf '\033[1m') D=$(printf '\033[2m') R=$(printf '\033[31m') C=$(printf '\033[36m')
    Y=$(printf '\033[33m') X=$(printf '\033[0m') INK=$(printf '\033[1;38;2;0;0;0;48;2;243;198;63m')
    { COLS=$(stty size <&3 2>/dev/null); } 3<&1; COLS=${COLS#* }
else
    B= D= R= C= Y= X= INK=
fi
case ${LC_ALL:-${LC_CTYPE:-${LANG:-}}} in
    *[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*) TICK='✓' DOT='·' ;;
    *) TICK='+' DOT='-' ;;
esac
folded() { # text column
    case $1 in *" "*) ;; *) printf '%s' "$1"; return ;; esac
    if [ "${COLS:-0}" -le "$2" ] || [ $((${#1} + $2)) -le "$COLS" ]; then printf '%s' "$1"; return; fi
    printf '%s\n' "$1" | fold -s -w $((COLS - $2)) | sed "s/ *\$//; 2,\$s/^/$(printf '%*s' "$2" "")/"
}
title() { printf '\n  %s RISOGRAPH %s  %s%s%s\n' "$INK" "$X" "$D" "$*" "$X"; }
step() { printf '\n   %s%s%s\n' "$R$B" "$*" "$X"; }
info() { printf '   %s%s %s%s\n' "$D" "$DOT" "$(folded "$*" 5)" "$X"; }
ok()   { printf '   %s%s%s %s\n' "$C$B" "$TICK" "$X" "$(folded "$*" 5)"; }
warn() { printf '   %s!%s %s\n' "$Y$B" "$X" "$(folded "$*" 5)"; }
row()  { printf '   %s%-8s%s%s\n' "$D" "$1" "$X" "$(folded "$2" 11)"; }

# ----------------------------------------------------------------- options
use() { # option meaning
    if [ "${COLS:-0}" = 0 ] || [ "$COLS" -ge 72 ]; then printf '   %-33s%s%s%s\n' "$1" "$D" "$(folded "$2" 36)" "$X"
    else printf '   %s\n     %s%s%s\n' "$1" "$D" "$(folded "$2" 5)" "$X"; fi
}
usage() {
    title "$VERSION, the installer"
    printf '\n'
    use "./install.sh" "everything, asking before sudo steps"
    use "./install.sh --yes" "no questions"
    use "./install.sh --no-packages" "leave apt alone (install the list yourself)"
    use "./install.sh --no-session" "no login-screen entry (riso start starts it)"
    use "./install.sh --no-prompt" "leave ~/.bashrc and ~/.zshrc alone"
    use "./install.sh --no-tmux" "leave the tmux config alone"
    # Sentences, in lines no longer than reads well.
    if [ "${COLS:-0}" = 0 ] || [ "$COLS" -gt 75 ]; then COLS=75; fi
    printf '\n   %s\n\n' "$(folded "Every file it replaces is copied first to ~/.local/state/risograph/backup-<time>/, and rollback.sh there puts things back. Run it again to upgrade: it keeps your settings and adds to the same backup." 3)"
}
VERSION=$(sed -n 's/^VERSION=//p' "$REPO/bin/riso" 2>/dev/null) || VERSION=
YES=0 PACKAGES=1 SESSION=1 PROMPT=1 TMUX=1
for arg in "$@"; do
    case $arg in
        -y|--yes) YES=1 ;;
        --no-packages) PACKAGES=0 ;;
        --no-session) SESSION=0 ;;
        --no-prompt) PROMPT=0 ;;
        --no-tmux) TMUX=0 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "install.sh: unknown option $arg (--help)" >&2; exit 2 ;;
    esac
done

# ----------------------------------------------------------------- helpers
die()  { printf '%sinstall.sh:%s %s\n' "$R" "$X" "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
ask() {
    [ "$YES" = 1 ] && return 0
    if [ ! -t 0 ]; then
        warn "$1 No terminal to answer on, so no: run it in a terminal, or with --yes"
        return 1
    fi
    printf '   %s?%s %s [Y/n] ' "$Y$B" "$X" "$(folded "$1" 5)"
    read -r _a || return 1
    case $_a in ''|y|Y|yes|Yes) return 0 ;; *) return 1 ;; esac
}
# /home/you/x → ~/x, as riso prints paths: this can end up on screen, in a
# recording.
tilde() {
    case $1 in
        "$HOME") printf '~' ;;
        "$HOME"/*) printf '~/%s' "${1#"$HOME"/}" ;;
        *) printf '%s' "$1" ;;
    esac
}
# The same for the lines of another program's output.
tilde_lines() {
    awk -v h="$HOME" '{ while ((i = index($0, h)) > 0) $0 = substr($0, 1, i - 1) "~" substr($0, i + length(h)); print }'
}

[ "$(id -u)" != 0 ] || die "run it as your user, not root: it installs into your home and asks sudo when it must"
: "${HOME:?HOME is not set}"
for f in bin/riso bin/riso-htb bin/riso-spiral bin/extractPorts shell/shell.qml sway/config themes/dark.theme templates/foot.ini; do
    [ -f "$REPO/$f" ] || die "incomplete checkout: $f is missing"
done

CONF=${XDG_CONFIG_HOME:-$HOME/.config}
DATA=${XDG_DATA_HOME:-$HOME/.local/share}
STATE=${XDG_STATE_HOME:-$HOME/.local/state}
RDATA=$DATA/risograph
STAMP=$(date +%Y%m%d-%H%M%S)
UPGRADE=0
[ -f "$RDATA/VERSION" ] && UPGRADE=1

if [ "$UPGRADE" = 0 ]; then title "$VERSION, a new install"; else title "$VERSION, over the one that is there"; fi

# ---------------------------------------------------------------- packages
# What Risograph cannot run without: sway, the shell, and its terminal.
# qt6-wayland is Qt's Wayland plugin, which the shell draws through: Debian
# packages it apart and quickshell does not depend on it.
CORE="sway quickshell qt6-wayland foot"
# What one part each needs. swaybg paints the wallpaper if the shell ever
# cannot start; swaylock opens a lock that a crashed shell left behind;
# grim, slurp and wl-clipboard take screenshots; python3 lays the windows
# in a spiral and runs riso htb.
PARTS="swaybg swaylock grim slurp wl-clipboard jq libnotify-bin xwayland fontconfig python3"
REQUIRED="$CORE $PARTS"
OPTIONAL="wf-recorder xdg-desktop-portal-wlr tmux"

missing_packages() {
    for p in "$@"; do
        dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q "install ok installed" || printf '%s ' "$p"
    done
}
# The version apt would install, or nothing when no source has the package.
candidate() {
    LC_ALL=C apt-cache policy "$1" 2>/dev/null | sed -n 's/^ *Candidate: //p' | grep -v '^(none)$' | head -n 1
}
# An installed quickshell older than Risograph needs (its version in qv).
quickshell_old() {
    [ -z "$(missing_packages quickshell)" ] || return 1
    qv=$(dpkg-query -W -f='${Version}' quickshell 2>/dev/null) && dpkg --compare-versions "$qv" lt 0.3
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

step "PACKAGES"
if [ "$PACKAGES" = 0 ]; then
    info "skipped (--no-packages); the desktop needs: $REQUIRED"
    info "and uses, when there: $OPTIONAL"
elif ! have apt-get || ! have dpkg-query; then
    warn "no apt here: install these with your package manager: $REQUIRED ($OPTIONAL optional)"
else
    need=$(missing_packages $REQUIRED)
    # An older quickshell is upgraded, as if it were missing.
    case " $need " in *" quickshell "*) ;; *) if quickshell_old; then need="${need}quickshell "; fi ;; esac
    want=$(missing_packages $OPTIONAL)
    if [ -z "$need$want" ]; then
        ok "all there"
    else
        info "to install: $need$want"
        if ask "Install them with sudo apt-get?"; then
            sudo -v || die "sudo failed: install the packages yourself, then rerun with --no-packages"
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
            # An optional package these sources lack is left out: apt would
            # refuse the whole list for it.
            opt=
            for p in $want; do
                if [ -n "$(candidate "$p")" ]; then opt="$opt $p"
                else info "$p is not in your apt sources: left out"; fi
            done
            # shellcheck disable=SC2086
            set -- $need $opt
            if [ $# -gt 0 ]; then
                sudo apt-get install -y --no-install-recommends "$@" ||
                    die "apt-get failed; fix it or rerun with --no-packages"
                ok "installed"
            fi
        else
            _m=$(missing_packages $CORE)
            [ -z "$_m" ] || warn "skipped: Risograph will not run without $_m"
            _m=$(missing_packages $PARTS)
            [ -z "$_m" ] || warn "skipped: parts of it will not work without $_m"
        fi
    fi
fi

if have dpkg-query && quickshell_old; then
    warn "quickshell $qv is installed; Risograph needs 0.3 or later (backports)"
fi

# ----------------------------------------------------------------- backups
# One backup per install, so that one rollback undoes it all: an upgrade
# adds to the newest backup its rollback.sh has not marked "undone".
BACKUP=
for _d in "$STATE"/risograph/backup-*; do
    [ -d "$_d" ] && [ ! -e "$_d/undone" ] && BACKUP=$_d
done
NEW_BACKUP=0
[ -n "$BACKUP" ] || { BACKUP=$STATE/risograph/backup-$STAMP; NEW_BACKUP=1; }
mkdir -p "$BACKUP"
touch "$BACKUP/created" "$BACKUP/saved" "$BACKUP/blocks"

# riso also sets the GNOME interface keys that GTK apps read: a first
# install notes them now, before anything changes, for the rollback (a
# run that stopped half-way already has them).
if [ "$NEW_BACKUP" = 1 ] && [ "$UPGRADE" = 0 ] && have gsettings; then
    for k in color-scheme gtk-theme font-name cursor-theme; do
        if v=$(gsettings get org.gnome.desktop.interface "$k" 2>/dev/null); then printf '%s %s\n' "$k" "$v"; fi
    done > "$BACKUP/gsettings"
fi

# Earlier installs noted config.d/00-yours.conf as a file to delete: note it
# as made instead, so the rollback keeps it once you have written in it.
_y=$CONF/sway/config.d/00-yours.conf
for _d in "$STATE"/risograph/backup-*; do
    { [ -f "$_d/created" ] && [ ! -e "$_d/undone" ] && grep -qxF "$_y" "$_d/created"; } || continue
    mkdir -p "$_d/made/$(dirname -- "${_y#"$HOME"/}")"
    printf '%s\n' "# Your own sway settings: any *.conf here is read after Risograph's." \
        "# For example: output Virtual-1 mode 1920x1080" > "$_d/made/${_y#"$HOME"/}"
    y=$_y awk '$0 == ENVIRON["y"] { $0 = "ifsame:" $0 } { print }' "$_d/created" > "$_d/created.new" &&
        mv -f "$_d/created.new" "$_d/created"
done

# The way back, written before anything changes (and again on each
# upgrade): it reads the lists as they are when it runs, so an install
# stopped half-way can be undone too.
cat > "$BACKUP/rollback.sh" <<EOF
#!/bin/sh
# Undo Risograph: put back the files its install replaced, take out the
# blocks it added to your shell and tmux files, and remove what it added.
# install.sh writes it, and writes it again on each upgrade.
set -u
S="$STATE/risograph"
RC="$CONF/risograph"
RISO="$RDATA/bin/riso"
H="$HOME"

EOF
sed -n '/^COLS=0$/,/^row() /p' "$REPO/install.sh" >> "$BACKUP/rollback.sh"
cat >> "$BACKUP/rollback.sh" <<'EOF'
t() { case $1 in "$H"/*) printf '~/%s' "${1#"$H"/}" ;; *) printf '%s' "$1" ;; esac; }

undo() { # backup folder
    K=$1
    # Files Risograph replaced: the copies go back, a link as a link. Through
    # a new file and a rename: a copy onto the path would write through
    # Risograph's link into its own folder, which goes below.
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        grep -qxF "$f" "$K/blocks" 2>/dev/null && continue    # only its block goes, below
        c=$K/files/${f#"$H"/}
        [ -e "$c" ] || [ -L "$c" ] || continue
        if cp -P -p "$c" "$f.risograph-undo" && mv -f "$f.risograph-undo" "$f"; then
            ok "restored $(t "$f")"
        else
            rm -f "$f.risograph-undo"
            warn "could not restore $(t "$f"): its copy is $(t "$c")"
        fi
    done < "$K/saved"
    # Files Risograph added a block to: the block goes and your later edits
    # stay (the copy from before the install is still in files/). In a file
    # that is a link, the block is in the file it links to.
    if [ -f "$K/blocks" ]; then
        while IFS= read -r f; do
            [ -f "$f" ] || continue
            # Only what stands between both marks: with the end one gone, the
            # lines after the first may be yours.
            LC_ALL=C sed -i --follow-symlinks '/^# >>> risograph >>>$/{
                :more
                $!{
                    N
                    /\n# <<< risograph <<<$/d
                    /\n# >>> risograph >>>$/{
                        h
                        s/\n# >>> risograph >>>$//p
                        g
                        s/.*\n//
                    }
                    b more
                }
            }' "$f" || continue
            if grep -q '^# >>> risograph >>>$' "$f"; then
                warn "left the block in $(t "$f"): its end mark is gone"
            else
                ok "cleaned $(t "$f")"
            fi
            # A file whose last line had no newline got one before the block:
            # with nothing else changed, it goes too.
            c=$K/files/${f#"$H"/}
            if [ -f "$c" ] && { cat "$c"; echo; } | cmp -s - "$f"; then cat "$c" > "$f"; fi
        done < "$K/blocks"
    fi
    # Newest first: a file goes before the folder it was made in.
    sed -n '1!G;h;$p' "$K/created" | while IFS= read -r f; do
        case $f in
            '') ;;
            sudo:*) sudo rm -f "${f#sudo:}" && ok "removed ${f#sudo:}" ;;
            # a folder you may have put things in: only if it is empty
            rmdir:*) rmdir "${f#rmdir:}" 2>/dev/null && ok "removed $(t "${f#rmdir:}")" ;;
            # a file made for you to edit: only as it was made
            ifsame:*)
                f=${f#ifsame:}
                if cmp -s "$f" "$K/made/${f#"$H"/}"; then rm -f "$f" && ok "removed $(t "$f")"
                elif [ -e "$f" ]; then info "kept $(t "$f"): you changed it"; fi ;;
            *)
                # a file made to hold a block: only if nothing else went in
                if [ -s "$f" ] && grep -qxF "$f" "$K/blocks" 2>/dev/null; then
                    info "kept $(t "$f"): it has lines of yours"
                elif [ -e "$f" ] || [ -L "$f" ]; then
                    rm -rf "$f" && ok "removed $(t "$f")"
                fi ;;
        esac
    done
    # The GTK theme, font, cursor and colour scheme from before.
    if [ -s "$K/gsettings" ] && command -v gsettings >/dev/null 2>&1; then
        while read -r k v; do
            gsettings set org.gnome.desktop.interface "$k" "$v" 2>/dev/null
        done < "$K/gsettings"
        ok "put back the GTK theme, font and cursor"
    fi
    date > "$K/undone"
}

live() { # the backups not undone yet, oldest first
    for d in "$S"/backup-*; do
        [ -d "$d" ] && [ ! -e "$d/undone" ] && printf '%s\n' "$d"
    done
}
if [ -z "$(live)" ]; then
    echo "Risograph was already undone."
    exit 0
fi
title "taking it out"
step "FILES"
# The box riso target hosts put there goes while riso is still here to take
# it out, and only it.
if [ -x "$RISO" ] && grep -qxF '# >>> risograph target >>>' /etc/hosts 2>/dev/null; then
    info "taking the box out of /etc/hosts"
    "$RISO" target hosts remove >/dev/null    # it says so when it cannot
fi
# Newest first. An install.sh before this one made a backup on each run
# that changed something; the oldest holds the originals.
live | sed -n '1!G;h;$p' | while IFS= read -r d; do undo "$d"; done
fc-cache -f >/dev/null 2>&1
step "DONE"
row then "log out and pick your old session"
row kept "your case folders, and the box you were on in $(t "$S")"
left=$(ls -Ap "$RC" 2>/dev/null | tr '\n' ' ')
if [ -n "$left" ]; then
    row kept "$(t "$RC"), which still holds ${left% }"
    if [ -e "$RC/htb-token" ]; then
        row "" "htb-token is your Hack The Box API token: delete it when you are done with it"
    fi
fi
EOF
chmod 755 "$BACKUP/rollback.sh"
# An older backup may still hold an older rollback.sh, and an older install
# printed its path: this one undoes every backup from wherever it runs.
for _d in "$STATE"/risograph/backup-*; do
    if [ -d "$_d" ] && [ ! -e "$_d/undone" ] && [ "$_d" != "$BACKUP" ]; then
        cp "$BACKUP/rollback.sh" "$_d/rollback.sh" && chmod 755 "$_d/rollback.sh"
    fi
done

# Stopped half-way (an error, Ctrl-C): say how to finish or undo it.
FINISHED=0
stopped() {
    [ "$FINISHED" = 1 ] && return 0
    printf '%sinstall.sh stopped before the end:%s run it again to finish, or undo it with %s/rollback.sh\n' \
        "$Y" "$X" "$(tilde "$BACKUP")" >&2
}
trap stopped EXIT
trap 'exit 130' INT TERM HUP

ours() { # file: written by Risograph, or a link to its files?
    case $(readlink "$1" 2>/dev/null) in "$RDATA"/*) return 0 ;; esac
    [ -f "$1" ] && head -n 3 "$1" | grep -q "Risograph\|riso theme"
}
# On a list of a backup not undone yet, from this run or an earlier one:
# created (Risograph made it), saved (its original is kept) or blocks.
noted() { # list path
    for _s in "$STATE"/risograph/backup-*/"$1"; do
        [ -f "$_s" ] && [ ! -e "${_s%/*}/undone" ] && grep -qxF "$2" "$_s" && return 0
    done
    return 1
}
created() { # path: did not exist before Risograph
    noted created "$1" || printf '%s\n' "$1" >> "$BACKUP/created"
}
backup_copy() { # file path-in-backup: a link is copied as a link
    { mkdir -p "$BACKUP/$(dirname -- "$2")" && cp -P -p "$1" "$BACKUP/$2"; } ||
        die "could not back up $(tilde "$1")"
}
keep_original() { # file
    backup_copy "$1" "files/${1#"$HOME"/}"
    printf '%s\n' "$1" >> "$BACKUP/saved"
}
# A file about to be replaced. The run that first replaces it keeps the
# original; a file of ours needs no copy. One of yours put in Risograph's
# place since then gets a copy too, beside the original.
save() { # file
    [ -e "$1" ] || [ -L "$1" ] || { created "$1"; return 0; }
    ours "$1" && return 0
    if noted saved "$1" || noted created "$1"; then
        backup_copy "$1" "files/${1#"$HOME"/}.$STAMP"
        warn "a copy of your $(tilde "$1") is in $(tilde "$BACKUP/files")"
    else
        keep_original "$1"
    fi
}
# A file changed in place (a block added, a key set): its original is kept
# once, by the run that first changes it.
save_once() { # file
    [ -e "$1" ] || [ -L "$1" ] || { created "$1"; return 0; }
    noted saved "$1" || noted created "$1" || keep_original "$1"
}
# A file made here for you to edit: the rollback removes it only while it
# is as it was made.
made() { # file
    backup_copy "$1" "made/${1#"$HOME"/}"
    created "ifsame:$1"
}

# A block between markers, added once; the rollback takes it out again.
add_block() { # file line...
    _f=$1; shift
    if grep -q ">>> risograph >>>" "$_f" 2>/dev/null; then return 0; fi
    save_once "$_f"
    mkdir -p "$(dirname -- "$_f")"
    {
        # A last line without its newline gets one, so the block starts a
        # line of its own.
        if [ -s "$_f" ] && [ -n "$(tail -c 1 "$_f")" ]; then printf '\n'; fi
        printf '# >>> risograph >>>\n'
        for _l in "$@"; do printf '%s\n' "$_l"; done
        printf '# <<< risograph <<<\n'
    } >> "$_f"
    noted blocks "$_f" || printf '%s\n' "$_f" >> "$BACKUP/blocks"
}

# riso pushes a new theme or screen mode to the sway it runs in. From inside
# Risograph (an upgrade) that is what we want; another sway session would
# be reloaded with Risograph's config, so there riso runs as if outside sway.
riso_here() {
    _sp=$(cat "${XDG_RUNTIME_DIR:-/tmp/risograph-$(id -u)}/risograph/session.pid" 2>/dev/null) || return 1
    [ -n "$_sp" ] && kill -0 "$_sp" 2>/dev/null
}
run_riso() {
    if riso_here; then "$RDATA/bin/riso" "$@"
    else (unset SWAYSOCK I3SOCK; exec "$RDATA/bin/riso" "$@"); fi
}

# ------------------------------------------------------------------- files
step "FILES"
copy_tree() { # src dst: replace dst with a copy of src
    { rm -rf "$2.new" && cp -R "$1" "$2.new" && rm -rf "$2" && mv "$2.new" "$2"; } ||
        die "could not install $(tilde "$2")"
}
# The installed sway files name the default folders; with XDG_DATA_HOME or
# XDG_CONFIG_HOME set, they name the ones this install uses.
sed_text() { printf '%s' "$1" | sed 's/[\\|&]/\\&/g'; }   # as a sed replacement
at_home() { # file
    sed -e "s|~/\.local/share/risograph|$(sed_text "$(tilde "$RDATA")")|g" \
        -e "s|~/\.config/sway|$(sed_text "$(tilde "$CONF/sway")")|g" "$1"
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
at_home "$REPO/sway/base.conf" > "$RDATA/sway/base.conf"
cp "$REPO/sway/keys.conf" "$RDATA/sway/"
cp "$REPO/prompt/prompt.sh" "$RDATA/prompt.sh"
cp "$REPO/config/tmux.conf" "$RDATA/tmux.conf"
# Through a new file and a rename: a riso that is running (the session's)
# reads its script as it goes, and keeps the old one whole.
for b in riso riso-htb riso-spiral extractPorts; do
    { cp "$REPO/bin/$b" "$RDATA/bin/$b.new" && chmod 755 "$RDATA/bin/$b.new" &&
        mv -f "$RDATA/bin/$b.new" "$RDATA/bin/$b"; } || die "could not install $(tilde "$RDATA/bin/$b")"
done
sed -n 's/^VERSION=/VERSION=/p' "$REPO/bin/riso" > "$RDATA/VERSION"
ok "$(tilde "$RDATA")"

# riso; extractPorts for the nmap scans; and flags for user.txt and root.txt,
# which is riso under another name. An alias or a function of the same name in
# the shell's rc file still wins. A file or a link of yours there is kept for
# the rollback.
for b in riso extractPorts flags; do
    f=$HOME/.local/bin/$b; to=$b; yours=
    [ "$b" != flags ] || to=riso
    save "$f"
    ! noted saved "$f" || yours=" (yours is kept for the rollback)"
    ln -sfn "$RDATA/bin/$to" "$f"
    ok "~/.local/bin/$b$yours"
done

FONTS=$DATA/fonts/risograph
mkdir_noted "$DATA/fonts"
[ -d "$FONTS" ] || created "$FONTS"
mkdir -p "$FONTS"
cp "$REPO"/fonts/*.ttf "$REPO"/fonts/*.txt "$FONTS/"
fc-cache -f "$FONTS" >/dev/null 2>&1 || warn "fc-cache failed: run fc-cache -f"
ok "fonts: Space Grotesk, Inter, JetBrains Mono, Lucide icons"

# sway: our config, your additions in config.d. Through a new file and a
# rename, which replaces a link there (to your dotfiles, say) and not the
# file it points at.
mkdir_noted "$CONF/sway"
save "$CONF/sway/config"
[ -d "$CONF/sway/risograph" ] || created "$CONF/sway/risograph"
[ -d "$CONF/sway/config.d" ] || created "rmdir:$CONF/sway/config.d"
mkdir -p "$CONF/sway/risograph" "$CONF/sway/config.d"
at_home "$REPO/sway/config" > "$CONF/sway/config.new"
mv -f "$CONF/sway/config.new" "$CONF/sway/config"
if [ -z "$(ls -A "$CONF/sway/config.d" 2>/dev/null)" ]; then
    printf '%s\n' "# Your own sway settings: any *.conf here is read after Risograph's." \
        "# For example: output Virtual-1 mode 1920x1080" > "$CONF/sway/config.d/00-yours.conf"
    made "$CONF/sway/config.d/00-yours.conf"
fi
ok "$(tilde "$CONF/sway") (your own settings: config.d/)"

# Settings: kept across upgrades
mkdir_noted "$CONF/risograph" "$CONF/risograph/wallpapers"
if [ ! -e "$CONF/risograph/settings" ]; then
    created "$CONF/risograph/settings"
    printf '%s\n' "# Risograph settings: riso set KEY VALUE, riso settings lists them all." > "$CONF/risograph/settings"
fi
ok "$(tilde "$CONF/risograph") (settings, wallpapers/ for your own)"

# Themed files: rendered by riso, backed up first
mkdir_noted "$CONF/foot" "$CONF/gtk-3.0" "$CONF/gtk-4.0"
save "$CONF/foot/foot.ini"
save_once "$CONF/gtk-3.0/settings.ini"
save_once "$CONF/gtk-4.0/settings.ini"
run_riso render || die "riso render failed"
ok "theme: sway colours, foot, GTK ($("$RDATA/bin/riso" get THEME))"

# The screen's best mode, unless one was chosen before (riso display): a
# VM's screen would open at the hypervisor's default, 1280x800 on QEMU.
run_riso display init 2>&1 | while IFS= read -r l; do ok "screen $l"; done

# Inside Risograph (an upgrade) the new keys count by now, and three of them
# ask riso-spiral. It starts here, not only at the next login.
if riso_here; then run_riso session --spiral-now; fi

if [ "$PROMPT" = 1 ]; then
    # Where this install put the prompt, from $HOME when it is in your home.
    case $RDATA in "$HOME"/*) prompt='$HOME/'"${RDATA#"$HOME"/}/prompt.sh" ;; *) prompt=$RDATA/prompt.sh ;; esac
    # Not every login sets SHELL (su, a container).
    sh_=${SHELL:-$(getent passwd "$(id -u)" 2>/dev/null | cut -d: -f7)}
    for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
        case $rc in
            *zshrc) [ -e "$rc" ] || [ "${sh_##*/}" = zsh ] || continue ;;
            *bashrc) [ -e "$rc" ] || [ "${sh_##*/}" = bash ] || continue ;;
        esac
        add_block "$rc" "[ -r \"$prompt\" ] && . \"$prompt\""
        ok "prompt: $(tilde "$rc") (RHOST, LHOST, TARGET, CASE)"
    done
else
    info "prompt skipped (--no-prompt)"
fi

if [ "$TMUX" = 1 ]; then
    if [ -e "$HOME/.tmux.conf" ]; then tconf=$HOME/.tmux.conf; else tconf=$CONF/tmux/tmux.conf; mkdir_noted "$CONF/tmux"; fi
    add_block "$tconf" "source-file -q $(tilde "$RDATA")/tmux.conf"
    ok "tmux: $(tilde "$tconf")"
fi

# ----------------------------------------------------------------- session
step "LOGIN SCREEN"
SESSION_FILE=/usr/share/wayland-sessions/risograph.desktop
WRAPPER=/usr/local/bin/risograph-session
SESSION_OK=0
if [ -f "$SESSION_FILE" ] && [ -x "$WRAPPER" ] && grep -q 'riso" start' "$WRAPPER"; then
    ok "the Risograph session is there"
    SESSION_OK=1
elif [ "$SESSION" = 0 ]; then
    info "skipped (--no-session): from a text console, log in and run: riso start"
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
    # The wrapper first, as the entry runs it: the login screen never shows
    # one that cannot start. Each goes on the undo list once it is in.
    if sudo install -D -m 755 "$tmp/risograph-session" "$WRAPPER" && created "sudo:$WRAPPER" &&
        sudo install -D -m 644 "$tmp/risograph.desktop" "$SESSION_FILE" && created "sudo:$SESSION_FILE"; then
        ok "$SESSION_FILE"
        SESSION_OK=1
    else
        warn "not added: from a text console, log in and run: riso start"
    fi
    rm -rf "$tmp"
else
    info "skipped: from a text console, log in and run: riso start"
fi

# ------------------------------------------------------------------- check
step "CHECK"
if have sway; then
    # sway -C still opens a backend: a headless one needs no seat or screen.
    rt=$(mktemp -d)
    if out=$(env XDG_RUNTIME_DIR="$rt" WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 \
            WLR_RENDERER=pixman sway -C -c "$CONF/sway/config" 2>&1); then
        ok "sway accepts the config"
    else
        warn "sway -C complains:"
        printf '%s\n' "$out" | grep -i "error" | tilde_lines | sed 's/^/      /' | tail -n 8
    fi
    rm -rf "$rt"
fi
if have foot; then
    if foot --check-config >/dev/null 2>&1; then ok "foot accepts foot.ini"
    else warn "foot --check-config complains (an old foot?): $(foot --check-config 2>&1 | head -n 2 | tilde_lines)"; fi
fi
run_riso doctor || true

printf '   %sDONE%s\n' "$R$B" "$X"      # the doctor leaves the blank line
FINISHED=1
if [ "$SESSION_OK" = 1 ]; then
    row login "pick Risograph on the login screen, or riso start on a console"
else
    row login "log out, then log in on a text console and run riso start"
fi
row then "SUPER T sets the box, SUPER F1 shows the keys, riso help the rest"
row undo "$(tilde "$BACKUP")/rollback.sh"
case :$PATH: in
    *":$HOME/.local/bin:"*) ;;
    *) row here "riso is ~/.local/bin/riso until you log in again" ;;
esac
