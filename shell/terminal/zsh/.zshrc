# Aevum's settings of zsh in Aevum Terminal. The user's ~/.zshrc is read near the end and
# overrides anything here. See .zshenv for how this file is found.
if [[ -n $aevum_user_dir ]]; then export ZDOTDIR=$aevum_user_dir; else unset ZDOTDIR; fi
unset aevum_user_dir

# ~/.local/bin, as in Arch's ~/.bashrc.
typeset -U path
path=(~/.local/bin $path)

HISTFILE=${ZDOTDIR:-$HOME}/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt inc_append_history hist_ignore_dups hist_ignore_space
# As in bash: comments on the command line, and an unmatched * or ? is passed on as it is.
setopt interactive_comments no_nomatch

# Tab completion (zsh-completions adds to the functions zsh finds by itself).
autoload -Uz compinit
[[ -d ${XDG_CACHE_HOME:-$HOME/.cache}/aevum ]] || mkdir -p ${XDG_CACHE_HOME:-$HOME/.cache}/aevum
compinit -i -d ${XDG_CACHE_HOME:-$HOME/.cache}/aevum/zcompdump
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{[:lower:]}={[:upper:]}'
zstyle ':completion:*' list-colors ''

alias ls='ls --color=auto'
alias grep='grep --color=auto'

# Keys. Emacs editing as in bash, also when EDITOR is vi; words end at / and such, as in bash.
bindkey -e
autoload -Uz select-word-style up-line-or-beginning-search down-line-or-beginning-search history-search-end
select-word-style bash
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
zle -N history-beginning-search-backward-end history-search-end
zle -N history-beginning-search-forward-end history-search-end
# Up and Down: the history, filtered by what is already typed. Arrows, Home and End come in
# two forms, depending on the terminal's cursor key mode.
bindkey '^[[A' up-line-or-beginning-search   '^[OA' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search '^[OB' down-line-or-beginning-search
bindkey '^[[H' beginning-of-line             '^[OH' beginning-of-line
bindkey '^[[F' end-of-line                   '^[OF' end-of-line
bindkey '^[[3~' delete-char                  '^[[3;5~' kill-word
bindkey '^[[5~' history-beginning-search-backward-end
bindkey '^[[6~' history-beginning-search-forward-end
bindkey '^[[1;5C' forward-word               '^[[1;5D' backward-word
bindkey '^[[Z' reverse-menu-complete

# The prompt: Starship with our starship.toml (next to this file). Not through `starship init`
# and with nothing exported, so the programs and shells started from here keep the user's own
# Starship settings. A ~/.zshrc that sets PROMPT or runs `starship init` replaces all of it;
# one that sets STARSHIP_CONFIG keeps our prompt with their file.
autoload -Uz add-zsh-hook
setopt prompt_subst
typeset -g aevum_starship_config=${${(%):-%x}:A:h}/starship.toml
typeset -g aevum_code=0 aevum_ms=
aevum_starship() {
    STARSHIP_CONFIG=${STARSHIP_CONFIG:-$aevum_starship_config} STARSHIP_SHELL=zsh STARSHIP_LOG=error \
        starship prompt --status=$aevum_code --cmd-duration=$aevum_ms --terminal-width=$COLUMNS
}
if (( $+commands[starship] )); then
    PROMPT='$(aevum_starship)'
else    # not installed (session/install-dev.sh): the folder only
    PROMPT=$'%B%F{blue}%~%f%b\n%(?.%F{green}.%F{red})❯%f '
fi
aevum_prompt=$PROMPT

# What runs and how it ended, for the tab and the status line of the window: one line in the
# file it named. Not for the shells started from this one.
zmodload zsh/datetime
typeset -g aevum_status=$AEVUM_TERM_STATUS aevum_command= aevum_start=
unset AEVUM_TERM_STATUS
aevum_report() {
    [[ -n $aevum_status ]] && print -r -- "zsh"$'\t'"$1"$'\t'"$2"$'\t'"$3"$'\t'"$aevum_command" >|$aevum_status
}

aevum_precmd() {
    local code=$?
    aevum_code=$code aevum_ms=
    if [[ -n $aevum_start ]]; then
        aevum_report done $code $(( EPOCHREALTIME - aevum_start ))
        local -i ms=$(( (EPOCHREALTIME - aevum_start) * 1000 ))
        aevum_ms=$ms
        aevum_start=
    fi
    # An empty line between commands, only with our prompt.
    if [[ $PROMPT == $aevum_prompt ]]; then
        [[ -n $aevum_shown ]] && print
        aevum_shown=1
    fi
    print -Pn '\e]0;%~\a'    # the title of the tab: the folder
}
aevum_preexec() {
    aevum_command=${${1//[[:cntrl:]]/ }[1,80]}
    aevum_start=$EPOCHREALTIME
    aevum_report run 0 0
    print -rn -- $'\e]0;'${${1//[[:cntrl:]]/ }[1,80]}$'\a'    # or the running command
}
add-zsh-hook precmd aevum_precmd
add-zsh-hook preexec aevum_preexec

# Suggestions from the history while typing; Right or End takes them.
if [[ -r /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
    source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
    ZSH_AUTOSUGGEST_CLEAR_WIDGETS+=(history-beginning-search-backward-end history-beginning-search-forward-end)
fi

[[ -r ${ZDOTDIR:-$HOME}/.zshrc ]] && source ${ZDOTDIR:-$HOME}/.zshrc

# Colours of the command while typing. Last, as it asks for; not again if the user's file has it.
if (( ! $+functions[_zsh_highlight] )) && [[ -r /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
    source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi
