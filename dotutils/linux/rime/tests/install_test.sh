#!/usr/bin/env bash
set -euo pipefail

MODULE_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
REPO_ROOT=$(cd -- "$MODULE_DIR/../../.." && pwd -P)
TMP_ROOT=$(mktemp -d)
trap 'rm -rf -- "$TMP_ROOT"' EXIT

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

assert_link_to() {
    local expected_source=$1 target=$2 message=$3
    [[ -L "$target" ]] || fail "$message (not a symlink: $target)"
    local actual
    actual=$(readlink "$target")
    [[ "$actual" == "$expected_source" || "$target" -ef "$expected_source" ]] ||
        fail "$message (expected link to '$expected_source', got '$actual')"
}

# Build an isolated copy of the repository skeleton + rime module so real plugins/ is untouched.
SANDBOX="$TMP_ROOT/repo"
mkdir -p "$SANDBOX/dotutils/linux"
ln -s "$REPO_ROOT/mk" "$SANDBOX/mk"
cp -R "$MODULE_DIR/config" "$SANDBOX/dotutils/linux/rime_config"
mkdir -p "$SANDBOX/dotutils/linux/rime/plugins/rime-ice/lua"
mv "$SANDBOX/dotutils/linux/rime_config" "$SANDBOX/dotutils/linux/rime/config"
cp "$MODULE_DIR/Makefile" "$SANDBOX/dotutils/linux/rime/Makefile"

# Seed a fake local git repository for rime-ice so clone_plugins sees a valid repo offline.
git -c init.defaultBranch=main init "$SANDBOX/dotutils/linux/rime/plugins/rime-ice" >/dev/null 2>&1

# Seed the files needed from the fanyi plugin so the real install rules can be tested offline.
FANYI_SANDBOX="$SANDBOX/dotutils/linux/rime/plugins/rime-fanyi"
mkdir -p "$FANYI_SANDBOX/lua" "$FANYI_SANDBOX/dict"
git -c init.defaultBranch=main init "$FANYI_SANDBOX" >/dev/null 2>&1
printf 'return { func = function() end }\n' >"$FANYI_SANDBOX/lua/fanyi.lua"
printf 'return { func = function() end }\n' >"$FANYI_SANDBOX/lua/fanyi_commit.lua"
printf 'return {}\n' >"$FANYI_SANDBOX/lua/fanyi_core.lua"
printf '开发\ttranslation\n' >"$FANYI_SANDBOX/dict/cn2en.tsv"
printf '开发\t翻訳\n' >"$FANYI_SANDBOX/dict/cn2ja.tsv"
printf '开发\tdevelop\n' >"$FANYI_SANDBOX/dict/cn_overrides.tsv"
printf 'patch:\n' >"$FANYI_SANDBOX/fanyi.custom.yaml"

RIME_SANDBOX="$SANDBOX/dotutils/linux/rime"

# 1. Linux install / uninstall / prune.
H_LINUX="$TMP_ROOT/home_linux"
XDG_CFG="$H_LINUX/.config"
XDG_DAT="$H_LINUX/.local/share"
mkdir -p "$XDG_DAT/fcitx5/themes" "$XDG_CFG/fcitx5/conf"
printf 'old-classicui' >"$XDG_CFG/fcitx5/conf/classicui.conf"
printf 'old-ibus' >"$XDG_CFG/ibus_placeholder"

HOME="$H_LINUX" XDG_CONFIG_HOME="$XDG_CFG" XDG_DATA_HOME="$XDG_DAT" \
    make -C "$RIME_SANDBOX" PLATFORM=linux install >/dev/null

assert_link_to "$RIME_SANDBOX/config/default.custom.yaml" "$RIME_SANDBOX/plugins/rime-ice/default.custom.yaml" "rime-ice yaml link"
assert_link_to "$RIME_SANDBOX/config/mylua/vim_ascii.lua" "$RIME_SANDBOX/plugins/rime-ice/lua/vim_ascii.lua" "rime-ice lua link"
assert_link_to "$FANYI_SANDBOX/lua/fanyi.lua" "$RIME_SANDBOX/plugins/rime-ice/lua/fanyi.lua" "fanyi lua link"
assert_link_to "$FANYI_SANDBOX/lua/fanyi_commit.lua" "$RIME_SANDBOX/plugins/rime-ice/lua/fanyi_commit.lua" "fanyi commit lua link"
assert_link_to "$FANYI_SANDBOX/lua/fanyi_core.lua" "$RIME_SANDBOX/plugins/rime-ice/lua/fanyi_core.lua" "fanyi core lua link"
assert_link_to "$FANYI_SANDBOX/dict/cn2en.tsv" "$RIME_SANDBOX/plugins/rime-ice/cn2en.tsv" "fanyi English dictionary link"
assert_link_to "$FANYI_SANDBOX/dict/cn2ja.tsv" "$RIME_SANDBOX/plugins/rime-ice/cn2ja.tsv" "fanyi Japanese dictionary link"
assert_link_to "$FANYI_SANDBOX/dict/cn_overrides.tsv" "$RIME_SANDBOX/plugins/rime-ice/cn_overrides.tsv" "fanyi overrides link"
assert_link_to "$FANYI_SANDBOX/fanyi.custom.yaml" "$RIME_SANDBOX/plugins/rime-ice/fanyi.custom.yaml" "fanyi custom config link"
assert_link_to "$RIME_SANDBOX/plugins/rime-ice" "$XDG_CFG/ibus/rime" "ibus/rime link"
assert_link_to "$RIME_SANDBOX/plugins/rime-ice" "$XDG_DAT/fcitx5/rime" "fcitx5/rime link"
assert_link_to "$RIME_SANDBOX/config/fcitx5/themes/squirrel" "$XDG_DAT/fcitx5/themes/squirrel" "squirrel theme link"
assert_link_to "$RIME_SANDBOX/config/fcitx5/themes/squirrel-dark" "$XDG_DAT/fcitx5/themes/squirrel-dark" "squirrel-dark theme link"
assert_link_to "$RIME_SANDBOX/config/fcitx5/conf/classicui.conf" "$XDG_CFG/fcitx5/conf/classicui.conf" "classicui.conf link"
assert_link_to "$RIME_SANDBOX/config/fcitx5/conf/rime.conf" "$XDG_CFG/fcitx5/conf/rime.conf" "rime.conf link"
[[ ! -e "$H_LINUX/Library/Rime" ]] || fail "Linux install must not create macOS Library/Rime"

# Verify backup of classicui.conf was created.
backups=("$XDG_CFG/fcitx5/conf/classicui.conf.backup."*)
((${#backups[@]} == 1)) || fail "expected 1 backup of classicui.conf"

HOME="$H_LINUX" XDG_CONFIG_HOME="$XDG_CFG" XDG_DATA_HOME="$XDG_DAT" \
    make -C "$RIME_SANDBOX" PLATFORM=linux uninstall >/dev/null
[[ ! -L "$XDG_DAT/fcitx5/rime" && ! -L "$XDG_CFG/ibus/rime" ]] || fail "uninstall should move input method links"

HOME="$H_LINUX" XDG_CONFIG_HOME="$XDG_CFG" XDG_DATA_HOME="$XDG_DAT" \
    make -C "$RIME_SANDBOX" PLATFORM=linux prune >/dev/null
shopt -s nullglob
leftover=("$XDG_CFG/fcitx5/conf/classicui.conf.backup."* "$XDG_DAT/fcitx5/rime.backup."*)
shopt -u nullglob
((${#leftover[@]} == 0)) || fail "prune should remove all backups"

# 2. Darwin install / uninstall / prune.
H_DARWIN="$TMP_ROOT/home_darwin"
mkdir -p "$H_DARWIN"
HOME="$H_DARWIN" XDG_CONFIG_HOME="$H_DARWIN/.config" XDG_DATA_HOME="$H_DARWIN/.local/share" \
    make -C "$RIME_SANDBOX" PLATFORM=darwin install >/dev/null
assert_link_to "$RIME_SANDBOX/plugins/rime-ice" "$H_DARWIN/Library/Rime" "darwin Library/Rime link"
assert_link_to "$FANYI_SANDBOX/lua/fanyi.lua" "$RIME_SANDBOX/plugins/rime-ice/lua/fanyi.lua" "darwin fanyi lua link"
assert_link_to "$FANYI_SANDBOX/dict/cn2en.tsv" "$RIME_SANDBOX/plugins/rime-ice/cn2en.tsv" "darwin fanyi dictionary link"
[[ ! -e "$H_DARWIN/.local/share/fcitx5" ]] || fail "darwin install must not create fcitx5 dirs"

HOME="$H_DARWIN" XDG_CONFIG_HOME="$H_DARWIN/.config" XDG_DATA_HOME="$H_DARWIN/.local/share" \
    make -C "$RIME_SANDBOX" PLATFORM=darwin uninstall >/dev/null
HOME="$H_DARWIN" XDG_CONFIG_HOME="$H_DARWIN/.config" XDG_DATA_HOME="$H_DARWIN/.local/share" \
    make -C "$RIME_SANDBOX" PLATFORM=darwin prune >/dev/null

printf 'All Rime install tests passed!\n'
