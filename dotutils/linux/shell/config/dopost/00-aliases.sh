#!/usr/bin/env bash
# shellcheck shell=bash

if [[ "${CURROS:-}" == "Darwin" ]]; then
    command -v gmake >/dev/null 2>&1 && alias make='gmake'
    command -v gtimeout >/dev/null 2>&1 && alias timeout='gtimeout'
    if command -v gls >/dev/null 2>&1; then
        alias ls='gls --color=auto'
        alias l='gls -CF --color=auto'
        alias ll='gls -alF --color=auto'
        alias la='gls -A --color=auto'
    fi
    alias open='open'
else
    alias ls='ls --color=auto'
    alias l='ls -CF'
    alias ll='ls -alF'
    alias la='ls -A'
    command -v xdg-open >/dev/null 2>&1 && alias open='xdg-open'
    alias docker=podman
fi

if command -v nvim >/dev/null 2>&1; then
    alias v=nvim
    alias vi=nvim
    alias vim=nvim
fi

if command -v eza >/dev/null 2>&1; then
    alias lexa='eza -lh --group-directories-first --git --time-style=long-iso'
elif command -v exa >/dev/null 2>&1; then
    alias lexa='exa -lh --group-directories-first --git --time-style=long-iso'
fi

alias grep='grep --color=auto'
alias fgrep='fgrep --color=auto'
alias egrep='egrep --color=auto'

command -v spd-say >/dev/null 2>&1 && alias say=spd-say
command -v todo.sh >/dev/null 2>&1 && alias t=todo.sh
command -v kubectl >/dev/null 2>&1 && alias kubectx='kubectl config use-context '

alias watch='watch ' # enable alias commands
function mmm() {
    awk '
    BEGIN{max=-1e10;min=1e10;sum=0;n=0}
    {sum+=$1;n+=1;if($1>max)max=$1;if($1<min)min=$1}
    END{print "Max:", max, "Min:", min, "Mean:", (n>2)?(sum-min-max)/(n-2):sum/n}
    ' "$@"
}
