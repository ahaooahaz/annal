#!/usr/bin/env bash
# shellcheck shell=bash

include -f "${HOME}/.inti_shrc"

if [[ "${CURRSHELL-}" == "zsh" ]]; then
    hash -d config="$XDG_CONFIG_HOME"
    hash -d cache="$XDG_CACHE_HOME"
    hash -d data="$XDG_DATA_HOME"
fi
# fzf
export FZF_DEFAULT_OPTS="
--color=dark
--color=fg:#707a8c,bg:-1,hl:#3e9831,fg+:#cbccc6,bg+:#434c5e,hl+:#5fff87
--color=info:#af87ff,prompt:#5fff87,pointer:#ff87d7,marker:#ff87d7,spinner:#ff87d7
--height 60%
--layout reverse
--sort
--preview '
preview_path={}
# fzf quotes placeholders, so expand the abbreviated home path explicitly.
case \"\$preview_path\" in
    \"~\") preview_path=\"\$HOME\" ;;
    \"~/\"*) preview_path=\"\$HOME/\${preview_path#??}\" ;;
esac
if [ -d \"\$preview_path\" ]; then
    tree -N -C -- \"\$preview_path\" | head -500
elif file --mime -- \"\$preview_path\" | grep -q image; then
    mcat -- \"\$preview_path\" --ascii
else
    bat --style=numbers --color=always -- \"\$preview_path\" 2>/dev/null \
    || highlight -O ansi -l -- \"\$preview_path\" 2>/dev/null \
    || cat -- \"\$preview_path\" | head -500
fi
'
--preview-window right:50%:wrap
--bind '?:toggle-preview'
--border
--cycle
"
if [[ -n ${FZF_DEFAULT_COMMAND-} ]]; then
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
fi
export FZF_CTRL_T_OPTS="$FZF_DEFAULT_OPTS"
export FZF_CTRL_R_OPTS="
--layout=reverse
--sort
--exact
--preview 'echo {}'
--preview-window down:3:wrap
--bind '?:toggle-preview'
--border
--cycle
--bind=tab:down
--bind=btab:up
"
# bat
export BAT_THEME='OneHalfDark'
# man
# mcat
if [[ -n ${KITTY_WINDOW_ID-} || ${TERM-} == *kitty* ]]; then
    export MCAT_ENCODER=kitty
fi
