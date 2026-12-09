# Risograph prompt for bash and zsh. Sourced from ~/.bashrc and ~/.zshrc by
# the installer, after the shell's own prompt, so this one wins:
#
#   kali@kali ~/ctf/inkblot   HARD  inkblot 10.10.11.42
#   $ nmap -sC -sV $RHOST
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
_riso_fresh=1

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

# The difficulty stamp's ANSI colour, in _riso_c: the site's EASY cyan,
# MEDIUM yellow, HARD red and INSANE violet, from the terminal's palette.
# Anything else gets no stamp.
_riso_level_colour() {
    case $_riso_level in
        easy) _riso_c=6 ;; medium) _riso_c=3 ;; hard) _riso_c=1 ;; insane) _riso_c=5 ;;
        *) _riso_c= ;;
    esac
}

# `clear` leaves the prompt at the very top, with no blank line above it.
clear() { command clear "$@"; _riso_fresh=1; }

# Tab completion for riso.
_riso_words="target case notes shot rec theme wall set get settings term open copy lock dnd vol bright display restart doctor help version"

if [ -n "${ZSH_VERSION:-}" ]; then
    _riso_title() { print -rn -- $'\e]2;'"${1//[[:cntrl:]]/ }"$'\a'; }

    _riso_precmd() {
        local st=$?
        _riso_load
        [ "${RISO_PROMPT:-on}" = off ] && return 0
        if [ "$_riso_fresh" = 1 ]; then _riso_fresh=0; else print; fi
        local who='%B%F{6}%n@%m%f%b' sign='%B%F{3}$%f%b' box=
        if (( EUID == 0 )); then who='%B%F{1}%n@%m%f%b'; sign='%B%F{1}#%f%b'; fi
        if [ -n "$_riso_ip" ]; then
            _riso_level_colour
            [ -n "$_riso_c" ] && box="  %K{$_riso_c}%F{0}%B ${(U)_riso_level} %b%f%k"
            box="$box ${_riso_name:+%B$_riso_name%b }%B%F{1}$_riso_ip%f%b"
        fi
        # A failed command leaves its status at the end of the line.
        (( st != 0 )) && box="$box  %F{1}✗ $st%f"
        PROMPT="$who %B%~%b$box"$'\n'"$sign "
        RPROMPT=
        local here=${(%):-%~}
        _riso_title "${_riso_name:+$_riso_name · }$here"
    }
    _riso_preexec() {
        [ "${RISO_PROMPT:-on}" = off ] && return 0
        _riso_title "${_riso_name:+$_riso_name · }$1"
    }
    autoload -Uz add-zsh-hook
    add-zsh-hook precmd _riso_precmd
    add-zsh-hook preexec _riso_preexec
    # Kali's own two-line prompt adds a blank line too: one is enough.
    NEWLINE_BEFORE_PROMPT=no

    _riso_complete() {
        if (( CURRENT == 2 )); then
            compadd -- ${=_riso_words}
        else
            case $words[2] in
                target|t) compadd -- own hosts timer env clear easy medium hard insane htb thm pg ctf user root undo ;;
                shot) compadd -- region window screen all ;;
                rec) compadd -- start stop toggle status screen region ;;
                theme) compadd -- dark light toggle list ;;
                wall) compadd -- list next prev ${(f)"$(riso wall names 2>/dev/null | cut -f1)"} ;;
                set|get) compadd -- ${(f)"$(riso settings 2>/dev/null | awk '{print $1}')"} on off toggle ;;
                open) compadd -- browser burp files ;;
                copy) compadd -- lhost rhost ;;
                vol) compadd -- up down mute mic ;;
                dnd) compadd -- on off toggle ;;
                display) compadd -- list auto ;;
            esac
        fi
    }
    (( $+functions[compdef] )) && compdef _riso_complete riso
else
    _riso_title() { printf '\033]2;%s\007' "${1//[[:cntrl:]]/ }"; }

    # First hook: the command's exit status, before other hooks change $?.
    _riso_status() { _riso_st=$?; }
    # Last hook: the prompt and the title, after any hook that sets a title.
    _riso_prompt() {
        local status_=${_riso_st:-0}
        _riso_load
        if [ "${RISO_PROMPT:-on}" != off ]; then
            if [ "$_riso_fresh" = 1 ]; then _riso_fresh=0; else echo; fi
            local b='\[\e[1m\]' x='\[\e[0m\]'
            local who="$b\[\e[36m\]\u@\h$x" sign="$b\[\e[33m\]\\\$$x" box=
            if [ "${EUID:-1}" = 0 ]; then who="$b\[\e[31m\]\u@\h$x"; sign="$b\[\e[31m\]#$x"; fi
            if [ -n "$_riso_ip" ]; then
                _riso_level_colour
                [ -n "$_riso_c" ] && box="  $b\[\e[30;4${_riso_c}m\] ${_riso_level^^} $x"
                box="$box ${_riso_name:+$b$_riso_name$x }$b\[\e[31m\]$_riso_ip$x"
            fi
            [ "$status_" != 0 ] && box="$box  \[\e[31m\]✗ $status_$x"
            PS1="$who $b\w$x$box\n$sign "
            local here=${PWD/#$HOME/\~}
            _riso_title "${_riso_name:+$_riso_name · }$here"
        fi
        return $status_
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
        case ${PROMPT_COMMAND:-} in
            *_riso_prompt*) ;;
            ''|echo|"PROMPT_COMMAND=echo") PROMPT_COMMAND="_riso_status;_riso_prompt" ;;
            *) PROMPT_COMMAND="_riso_status;$PROMPT_COMMAND;_riso_prompt" ;;
        esac
    fi

    complete -W "$_riso_words" riso 2>/dev/null
fi
