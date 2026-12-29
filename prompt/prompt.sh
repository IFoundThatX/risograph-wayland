# Risograph prompt for bash and zsh. Sourced from ~/.bashrc and ~/.zshrc by
# the installer, after the shell's own prompt, so this one wins. One line:
#
#    inkblot  ~/ctf/inkblot $ nmap -sC -sV $RHOST
#
# the box as a stamp in its difficulty's colour (when one is set), the
# folder (its last three parts when deep), and $, or a red # as root. A
# failed command leaves ✗ and its status before the $; over SSH, user@host
# comes first. No blank line between prompts.
#
# It stays one line in a small terminal, too. Where there is no room for the
# whole way it shows the folder's own name, and then that name without the box.
# In the box's own folder the box alone is enough; the smallest ones show the $.
#
# Before every prompt it reads the target (`riso target`) and the VPN
# address the desktop keeps up to date, and exports them for commands:
#   RHOST   the box's address          TARGET  its name
#   LHOST   your tun0/wg0 address      CASE    its folder (~/ctf/<name>)
# Reading two small files with shell builtins costs no process per prompt.
# The terminal title follows the folder, or the command while one runs, so
# sway's title bars say what is happening on screen.
#
# Turn it off with RISO_PROMPT=off before this file is sourced; the
# variables are still exported then.

case $- in *i*) ;; *) return 0 2>/dev/null || exit 0 ;; esac

_riso_target=${XDG_STATE_HOME:-$HOME/.local/state}/risograph/target
_riso_lhost=${XDG_RUNTIME_DIR:-/tmp}/risograph/lhost

# Fill RHOST, TARGET, CASE, LHOST and the prompt's own fields.
_riso_load() {
    local line
    RHOST= TARGET= CASE= LHOST= _riso_level=
    if [ -r "$_riso_target" ]; then
        while IFS= read -r line || [ -n "$line" ]; do
            case $line in
                IP=*) RHOST=${line#IP=} ;;
                NAME=*) TARGET=${line#NAME=} ;;
                CASE=*) CASE=${line#CASE=} ;;
                LEVEL=*) _riso_level=${line#LEVEL=} ;;
            esac
        done < "$_riso_target"
    fi
    if [ -r "$_riso_lhost" ]; then
        while IFS= read -r line || [ -n "$line" ]; do
            case $line in LHOST=*) LHOST=${line#LHOST=} ;; esac
        done < "$_riso_lhost"
    fi
    # Empty means unset, so ${RHOST:?} still complains in a script.
    local v
    for v in RHOST TARGET CASE LHOST; do
        if eval "[ -n \"\$$v\" ]"; then export "$v"; else unset "$v"; fi
    done
    # What the prompt shows: riso only writes plain names and addresses, but
    # a hand-edited file must not smuggle $(...) or % escapes into a prompt
    # that bash (promptvars) or zsh (promptsubst) expands again.
    _riso_name=${TARGET//[^A-Za-z0-9._-]/}
    _riso_ip=${RHOST//[^A-Za-z0-9.:-]/}
}

# The box stamp's colours, in _riso_s: the site's EASY cyan, HARD red and
# INSANE violet from the terminal's palette, paper grey for a box with no
# difficulty. They are drawn in reverse video, as riso's stamps are, with the
# name in the terminal's own ground. MEDIUM is black on the bar's yellow, said
# outright: a light palette's yellow is a brown, for text to read on paper.
_riso_level_colour() {
    case $_riso_level in
        easy) _riso_s='36;7' ;; hard) _riso_s='31;7' ;; insane) _riso_s='35;7' ;;
        medium) _riso_s='38;2;0;0;0;48;2;243;198;63' ;;
        *) _riso_s='37;7' ;;
    esac
}

# How wide a letter of this terminal is, in pixels: four fifths of its size in
# points. riso writes that size into foot.ini, and a terminal keeps the one it
# was opened with.
_riso_cell=10
if [ -r "${XDG_CONFIG_HOME:-$HOME/.config}/foot/foot.ini" ]; then
    while IFS= read -r _riso_c; do
        case $_riso_c in
            font=*:size=[1-9]*)
                _riso_c=${_riso_c#*:size=}
                case $_riso_c in [1-9]*) _riso_cell=$(((${_riso_c%%[!0-9]*} * 8 + 5) / 10)) ;; esac
                break ;;
        esac
    done < "${XDG_CONFIG_HOME:-$HOME/.config}/foot/foot.ini"
    unset _riso_c
fi

# The columns the prompt may count on, in _riso_w: all there are, so that it says
# where you are as fully as the terminal has room for. Only in the box's own
# folder (_riso_own), where its stamp says so already, they are those that the
# next window leaves. One that is wider than high gives half of itself to it, and
# a prompt drawn for all of it would wrap there: the shell draws it again below.
# A line is 2.2 times as high as a letter is wide; beside the text a window has
# 36 px, above and below it 60, and the gap between two takes 16.
_riso_room() {
    local x=$((${COLUMNS:-80} * _riso_cell + 36))
    _riso_w=${COLUMNS:-80} _riso_own=
    [ -n "$_riso_ip" ] && [ "$PWD" = "${CASE:-}" ] || return 0
    _riso_own=1
    [ $x -le $((${LINES:-24} * _riso_cell * 11 / 5 + 60)) ] || _riso_w=$(((x - 88) / 2 / _riso_cell))
}

# What the prompt has room for, with four columns left to type in: the box
# (_riso_b) and the whole way (_riso_d=way), or else the folder's own name (name).
# A folder is never left out for the box: before that the box goes, and last the
# name loses its end (cut, to _riso_n letters). The box without a folder beside
# it is the box's own folder.
_riso_fit() { # [columns the rest takes] [the way] [the folder's name]
    local n=$((_riso_w - 4 - $1)) s=0
    _riso_b=${_riso_ip:+${_riso_name:-$_riso_ip}} _riso_d=way
    [ -z "$_riso_b" ] || s=$((${#_riso_b} + 3))
    [ $((s + ${#2} + 1)) -gt $n ] || return 0
    if [ -n "$_riso_own" ]; then
        _riso_d=
        [ $s -le $n ] || _riso_b=
        return 0
    fi
    _riso_d=name
    [ $((s + ${#3} + 1)) -gt $n ] || return 0
    _riso_b= _riso_d=way
    [ $((${#2} + 1)) -gt $n ] || return 0
    _riso_d=name
    [ $((${#3} + 1)) -gt $n ] || return 0
    _riso_d=cut _riso_n=$((n - 1))
    [ $_riso_n -gt 4 ] || _riso_d=
}

# The terminal's title: the box, then the command or the folder. No longer than
# sway's title bar has room for, or sway cuts it through a letter: one is 8 px
# wide there, the dots take as much as 8 of them, and the bar keeps the
# terminal's own margins. And no longer than 64 letters, as many as half of a
# 1280 screen has room for. A command loses its end, a folder the first ones on
# its way. The box's own folder is to stay whole in the half that the next window
# leaves (_riso_w), too, or the box alone; where that has no room for either, it
# is as long as it can be now.
_riso_title() { # text [folder, if that is what it is]
    local t=${1//[[:cntrl:]]/ } n
    _riso_letters "${COLUMNS:-80}"
    n=$_riso_n
    if [ -n "${2:-}" ]; then
        _riso_letters $_riso_w
        if _riso_way $_riso_n "$t"; then t=$_riso_t
        elif [ -n "$_riso_name" ] && [ ${#_riso_name} -le $_riso_n ]; then t=$_riso_name
        elif _riso_way $n "$t"; then t=$_riso_t
        else t=${_riso_name:-$t}; fi
    else
        t=${_riso_name:+$_riso_name · }$t
    fi
    [ ${#t} -le $n ] || t=${t:0:$((n - 1))}…
    printf '\033]2;%s\007' "$t"
}

# How many letters a title may have over so many columns, in _riso_n.
_riso_letters() { # columns
    _riso_n=$(($1 * _riso_cell / 8 - 8))
    [ $_riso_n -gt 4 ] || _riso_n=4
    [ $_riso_n -le 64 ] || _riso_n=64
}

# The title of a folder in that many letters, in _riso_t: the box and the whole
# way, or the last folders of it after a … where they have more than 8 letters.
_riso_way() { # letters way
    local b=${_riso_name:+$_riso_name · }
    local r=$(($1 - ${#b}))
    _riso_t=$b$2
    [ ${#2} -gt $r ] || return 0
    [ $r -gt 8 ] || return 1
    _riso_t=${2:$((${#2} + 1 - r))}
    case $_riso_t in */*) _riso_t=/${_riso_t#*/} ;; esac
    _riso_t=$b…$_riso_t
}

# The boxes there are: the folders in the CASES setting.
_riso_boxes() {
    local in
    in=$(riso get CASES 2>/dev/null) || return 0
    command ls -1Lp "${in/#\~/$HOME}/" 2>/dev/null | sed -n 's|/$||p'
}

# The two files flags is for, when they are here.
_riso_flag_files() { # [the one that is typed already]
    local f
    for f in root.txt user.txt; do
        [ "$f" = "${1:-}" ] || [ ! -e "$f" ] || printf '%s\n' "$f"
    done
}

# Tab completion for riso and for flags (which is `riso flags`), shared by
# both shells: given the words typed after `riso` before the cursor, print
# what can come next, one per line (a wallpaper's name may hold a space).
_riso_subwords() {
    case $#:${1:-} in
        0:*) printf '%s\n' target case notes flags htb shot rec theme wall set get settings \
                 term open copy lock dnd vol bright display restart doctor help version ;;
        1:target|1:t) printf '%s\n' own hosts timer env back clear ;;
        *:target|*:t)
            # riso target IP [NAME] [PLATFORM] [LEVEL], or a subcommand's word.
            case $#:$2 in
                2:own|2:pwn|2:owned) printf '%s\n' user root undo ;;
                2:hosts) printf '%s\n' remove ;;
                2:timer) printf '%s\n' reset ;;
                2:back) awk -F'|' '{ print ($3 != "" ? $3 : $2) }' "${_riso_target%/*}/boxes" 2>/dev/null ;;
                *:own|*:pwn|*:owned|*:hosts|*:timer|*:env|*:back|*:clear|*:reset|*:help) ;;
                *) printf '%s\n' htb thm pg ctf easy medium hard insane ;;
            esac ;;
        1:flags|1:flag) printf '%s\n' user root; _riso_boxes; _riso_flag_files ;;
        2:flags|2:flag) case $2 in user|root) _riso_boxes ;; *.txt) _riso_flag_files "$2" ;; *) printf '%s\n' user root ;; esac ;;
        1:htb|1:hackthebox) printf '%s\n' --window --forget ;;
        1:shot) printf '%s\n' region window screen all ;;
        1:rec) printf '%s\n' start stop toggle status ;;
        2:rec) case $2 in start|toggle) printf '%s\n' screen region ;; esac ;;
        1:theme) printf '%s\n' dark light toggle list ;;
        1:wall|1:wallpaper) printf '%s\n' list next prev; riso wall names 2>/dev/null | cut -f1 ;;
        1:set|1:get) riso settings 2>/dev/null | awk '/^   [A-Z]/ { print $1 }' ;;
        2:set)
            # riso takes a key in any case.
            case $(printf '%s' "$2" | tr a-z A-Z) in
                THEME) printf '%s\n' dark light ;;
                TERM_THEME) printf '%s\n' dark match ;;
                RENDERER) printf '%s\n' software gl ;;
                CURSOR) printf '%s\n' auto software ;;
                WALLPAPER_*) riso wall names 2>/dev/null | cut -f1 ;;
                TITLEBARS|SHADOWS|MOTION|DESK_CARD|DND|IDLE_LOCK|REC_AUDIO) printf '%s\n' on off toggle ;;
            esac ;;
        1:term) printf '%s\n' --home ;;
        1:open) printf '%s\n' browser burp files ;;
        1:copy) printf '%s\n' lhost rhost ;;
        1:dnd) printf '%s\n' on off toggle ;;
        1:vol|1:volume) printf '%s\n' up down mute mic ;;
        1:bright|1:brightness) printf '%s\n' up down ;;
        1:display) printf '%s\n' list auto ;;
        1:help) printf '%s\n' target ;;
    esac
}

if [ -n "${ZSH_VERSION:-}" ]; then
    # bash weighs what "..." would replace in bytes, not characters (an
    # accent counts twice): the same here, so both cut at the same depth.
    _riso_bytes() { setopt localoptions nomultibyte; _riso_n=${#1}; }
    _riso_precmd() {
        local st=$?
        _riso_load
        [ "${RISO_PROMPT:-on}" = off ] && return 0
        local p= n=2 way
        # The folder as bash's \w shows it with PROMPT_DIRTRIM=3: deeper than
        # three parts after ~/ (or /), the last three, when what goes is
        # longer than the "..." that replaces it. The text itself comes from
        # %~ and %3~, so a folder's name is never read as prompt escapes.
        local here=${(%):-%~} rest cut
        rest=${here#'~/'}
        cut=${rest%/*/*/*}
        _riso_bytes "$cut"
        if [ "$cut" != "$rest" ] && (( _riso_n > 3 )); then
            case $here in '~/'*) way='~/.../%3~' ;; *) way='.../%3~' ;; esac
        else
            way='%~'
        fi
        if [ -n "${SSH_TTY:-}" ]; then
            p='%F{8}%n@%m%f '
            rest=${(%):-%n@%m}
            n=$((n + ${#rest} + 1))
        fi
        (( st == 0 )) || n=$((n + ${#st} + 2))
        _riso_room
        _riso_fit $n "${(%)way}" "${(%):-%1~}"
        if [ -n "$_riso_b" ]; then
            _riso_level_colour
            p="$p%{"$'\e[1;'"${_riso_s}m%} $_riso_b %{"$'\e[0m'"%} "
        fi
        case $_riso_d in way) p="$p%B$way%b " ;; name) p="$p%B%1~%b " ;; cut) p="$p%B%$_riso_n>…>%1~%>>%b " ;; esac
        (( st == 0 )) || p="$p%F{1}✗$st%f "
        if (( EUID == 0 )); then p="$p%B%F{1}#%f%b "; else p="$p%B%F{3}\$%f%b "; fi
        PROMPT=$p
        RPROMPT=
        _riso_title "$here" folder
    }
    _riso_preexec() {
        [ "${RISO_PROMPT:-on}" = off ] && return 0
        _riso_title "$1"
    }
    autoload -Uz add-zsh-hook
    add-zsh-hook precmd _riso_precmd
    add-zsh-hook preexec _riso_preexec
    # Kali's own prompt prints a blank line before each one: not here.
    NEWLINE_BEFORE_PROMPT=no

    _riso_complete() {
        compadd -- ${(f)"$(_riso_subwords "${(@)words[2,CURRENT-1]}")"}
    }
    # A file or a folder, too: when no box or word goes on like that.
    _riso_flags_complete() {
        compadd -- ${(f)"$(_riso_subwords flags "${(@)words[2,CURRENT-1]}")"} || _files
    }
    if (( $+functions[compdef] )); then
        compdef _riso_complete riso
        compdef _riso_flags_complete flags
    fi
else
    # First hook: the command's exit status, before other hooks change $?.
    # It also notes the number the next history entry will take, for PS0.
    _riso_status() { _riso_st=$?; _riso_hc=${HISTCMD:-}; }
    # Last hook: the prompt and the title, after any hook that sets a title.
    _riso_prompt() {
        local status_=${_riso_st:-0}
        _riso_load
        if [ "${RISO_PROMPT:-on}" != off ]; then
            local b='\[\e[1m\]' x='\[\e[0m\]' p= n=2 here=$PWD way='\w' name='\W' host='\u@\h '
            case $PWD in "$HOME") here='~' ;; "$HOME"/*) here="~${PWD#"$HOME"}" ;; esac
            if [ -n "${SSH_TTY:-}" ]; then
                p="\[\e[90m\]\u@\h$x "
                host=${host@P}
                n=$((n + ${#host}))
            fi
            [ "$status_" = 0 ] || n=$((n + ${#status_} + 2))
            _riso_room
            name=${name@P}
            _riso_fit $n "${way@P}" "$name"
            if [ -n "$_riso_b" ]; then
                _riso_level_colour
                p="$p$b\[\e[${_riso_s}m\] $_riso_b $x "
            fi
            # What bash would expand in a name that is cut has no place in it.
            case $_riso_d in
                way) p="$p$b\w$x " ;; name) p="$p$b\W$x " ;;
                cut) name=${name:0:$((_riso_n - 1))}; p="$p$b${name//[\\\`\$\"]/?}…$x " ;;
            esac
            [ "$status_" = 0 ] || p="$p\[\e[31m\]✗$status_$x "
            if [ "${EUID:-1}" = 0 ]; then p="$p$b\[\e[31m\]#$x "
            else p="$p$b\[\e[33m\]\\\$$x "; fi
            PS1=$p
            _riso_title "$here" folder
        fi
        return $status_
    }
    # While a command runs, the title is that command, as zsh's preexec
    # makes it: bash 4.4+ expands PS0 (this, in a subshell) after it reads a
    # line and before it runs it. The line comes back from the history, so a
    # line that did not go in (a leading space under ignorespace, a repeat
    # under ignoredups) keeps the title it has: the last entry could be
    # another command, even one from an earlier session, on a recording.
    _riso_cmd_title() {
        [ "${RISO_PROMPT:-on}" = off ] && return 0
        [ "${HISTCMD:-}" != "${_riso_hc:-}" ] || return 0
        local c
        c=$(HISTTIMEFORMAT= builtin history 1)
        c=${c#*[0-9][ *] }
        [ -n "$c" ] && _riso_title "$c"
    }
    # Kali's blank line between prompts ("PROMPT_COMMAND=echo") rewrites
    # PROMPT_COMMAND on its first run and would drop these hooks; the hook
    # prints that line itself, so it goes. Bash 5.1+ may keep an array.
    if [[ "$(declare -p PROMPT_COMMAND 2>/dev/null)" == "declare -a"* ]]; then
        _riso_pc=()
        for _riso_c in "${PROMPT_COMMAND[@]}"; do
            case $_riso_c in echo|"PROMPT_COMMAND=echo"|_riso_status|_riso_prompt) ;; *) _riso_pc+=("$_riso_c") ;; esac
        done
        PROMPT_COMMAND=(_riso_status "${_riso_pc[@]}" _riso_prompt)
        unset _riso_pc _riso_c
    else
        # Joined by newlines: one that ends in ; or & (history -a; ) would
        # make "; ;" a syntax error on every prompt.
        case ${PROMPT_COMMAND:-} in
            *_riso_prompt*) ;;
            ''|echo|"PROMPT_COMMAND=echo") PROMPT_COMMAND="_riso_status;_riso_prompt" ;;
            *) PROMPT_COMMAND=$'_riso_status\n'"$PROMPT_COMMAND"$'\n_riso_prompt' ;;
        esac
    fi

    if [ "${RISO_PROMPT:-on}" != off ]; then
        # \w keeps the last three folders of a deep path (unless you chose).
        : "${PROMPT_DIRTRIM:=3}"
        # PS0's $(...) needs promptvars, or it would print as it stands.
        if shopt -q promptvars; then
            case ${PS0:-} in *_riso_cmd_title*) ;; *) PS0='$(_riso_cmd_title)'${PS0:-} ;; esac
        fi
    fi

    # Matched here, not by compgen -W, which would run a $(...) in a
    # wallpaper's name. %q escapes a space as the command line needs it.
    _riso_complete() {
        local cur=${COMP_WORDS[COMP_CWORD]} w at=1
        COMPREPLY=()
        [ "${1##*/}" != flags ] || { COMP_WORDS[0]=flags; at=0; }
        while IFS= read -r w; do
            [ -n "$w" ] || continue
            printf -v w %q "$w"
            [[ $w == "$cur"* ]] && COMPREPLY+=("$w")
        done <<< "$(_riso_subwords "${COMP_WORDS[@]:at:COMP_CWORD-at}")"
    }
    complete -F _riso_complete riso 2>/dev/null
    # A file or a folder, too: when no box or word goes on like that.
    complete -o default -F _riso_complete flags 2>/dev/null
fi

# foot starts the shell before its window has a place: for some milliseconds
# the terminal is 80 by 24, then as large as the 700 by 500 px foot opens with,
# where 476 px of lines fit, each 2.2 to 2.5 times as high as a letter is wide.
# The first prompt waits here for the true size, a third of a second at most.
if [ -n "${SWAYSOCK:-}" ] && [ "${RISO_PROMPT:-on}" != off ]; then
    _riso_n=0
    while _riso_c=$(stty size 2>/dev/null) && [ $_riso_n -lt 15 ]; do
        if [ "$_riso_c" != "24 80" ]; then
            [ "${_riso_c#* }" = $((668 / _riso_cell)) ] || break
            [ $((${_riso_c% *} * _riso_cell * 11 / 5)) -le 476 ] || break
            [ $(((${_riso_c% *} + 1) * _riso_cell * 5 / 2)) -gt 476 ] || break
        fi
        sleep 0.02
        _riso_n=$((_riso_n + 1))
    done
    unset _riso_n _riso_c
fi
