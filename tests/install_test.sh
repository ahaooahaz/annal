#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
DOTUTILS="$ROOT_DIR/mk/dotutils.sh"
TMP_ROOT=$(mktemp -d)
trap 'rm -rf -- "$TMP_ROOT"' EXIT

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

assert_eq() {
    local expected=$1 actual=$2 message=$3
    if [[ "$expected" != "$actual" ]]; then
        fail "$message (expected: '$expected', actual: '$actual')"
    fi
}

assert_link_to() {
    local expected_source=$1 target=$2 message=$3
    [[ -L "$target" ]] || fail "$message (not a symlink: $target)"
    local actual
    actual=$(readlink "$target")
    [[ "$actual" == "$expected_source" || "$target" -ef "$expected_source" ]] ||
        fail "$message (expected link to '$expected_source', got '$actual')"
}

# 1. Atomic source validation before modifying existing targets.
t1="$TMP_ROOT/t1"
mkdir -p "$t1/src" "$t1/dst"
printf 'good' >"$t1/src/a"
printf 'keep' >"$t1/dst/a"
if bash "$DOTUTILS" links install "$t1/src/a" "$t1/dst/a" "$t1/src/missing" "$t1/dst/b" 2>/dev/null; then
    fail "missing source should fail install"
fi
[[ -f "$t1/dst/a" && ! -L "$t1/dst/a" ]] || fail "existing target should not be modified when another source is missing"
assert_eq "keep" "$(cat "$t1/dst/a")" "existing target contents should remain intact"

# 2. Install, idempotency, repeated same-second backups, uninstall, and safe prune.
t2="$TMP_ROOT/t2"
mkdir -p "$t2/src" "$t2/dst" "$t2/protected"
printf 'src-v1' >"$t2/src/cfg"
printf 'orig-1' >"$t2/dst/cfg"
printf 'unrelated' >"$t2/dst/unrelated"
printf 'protected-data' >"$t2/protected/keep"
ln -s "$t2/protected" "$t2/dst/cfg.backup.manual"

bash "$DOTUTILS" links install "$t2/src/cfg" "$t2/dst/cfg" >/dev/null
assert_link_to "$t2/src/cfg" "$t2/dst/cfg" "install should link target to source"
out=$(bash "$DOTUTILS" links install "$t2/src/cfg" "$t2/dst/cfg")
[[ "$out" == *"Already linked:"* ]] || fail "re-install should detect already linked target"

# Replace link with another file and reinstall within same second to test collision suffix.
rm -f "$t2/dst/cfg"
printf 'orig-2' >"$t2/dst/cfg"
bash "$DOTUTILS" links install "$t2/src/cfg" "$t2/dst/cfg" >/dev/null
backups=("$t2/dst/cfg.backup."*)
((${#backups[@]} >= 3)) || fail "expected at least 3 backups (manual + orig-1 + orig-2)"

# Uninstall should move managed link, leave unrelated file alone.
bash "$DOTUTILS" links uninstall "$t2/src/cfg" "$t2/dst/cfg" >/dev/null
[[ ! -e "$t2/dst/cfg" && ! -L "$t2/dst/cfg" ]] || fail "uninstall should move managed link"
[[ -f "$t2/dst/unrelated" ]] || fail "uninstall must not touch unrelated files"

# Prune should remove backups (including symlink backup) without following symlink target.
bash "$DOTUTILS" links prune "$t2/src/cfg" "$t2/dst/cfg" >/dev/null
shopt -s nullglob
remaining=("$t2/dst/cfg.backup."*)
shopt -u nullglob
assert_eq "0" "${#remaining[@]}" "prune should remove all backups"
[[ -f "$t2/protected/keep" ]] || fail "prune must not follow backup symlink into referenced directory"

# 3. init-files creates missing files without overwriting existing ones.
t3="$TMP_ROOT/t3"
mkdir -p "$t3"
printf 'user-owned' >"$t3/existing"
bash "$DOTUTILS" init-files "$t3/existing" "$t3/nested/newfile"
assert_eq "user-owned" "$(cat "$t3/existing")" "init-files must not overwrite existing file"
[[ -f "$t3/nested/newfile" ]] || fail "init-files should create missing file"

# 4. upgrade: real local bare git remotes, nested repos, symlink alias deduplication, and failure aggregation.
t4="$TMP_ROOT/t4"
mkdir -p "$t4/remotes" "$t4/work"
export GIT_CONFIG_GLOBAL=/dev/null
git -c init.defaultBranch=main init --bare "$t4/remotes/root.git" >/dev/null 2>&1
git -c init.defaultBranch=main init --bare "$t4/remotes/ok.git" >/dev/null 2>&1
git -c init.defaultBranch=main init --bare "$t4/remotes/bad.git" >/dev/null 2>&1

seed_repo() {
    local remote=$1 work=$2
    git clone "$remote" "$work" >/dev/null 2>&1
    git -C "$work" config user.email "test@example.com"
    git -C "$work" config user.name "Test"
    printf 'v1\n' >"$work/file"
    git -C "$work" add file
    git -C "$work" commit -m "init" >/dev/null 2>&1
    git -C "$work" push origin HEAD >/dev/null 2>&1
}

seed_repo "$t4/remotes/root.git" "$t4/seed-root"
seed_repo "$t4/remotes/ok.git" "$t4/seed-ok"
seed_repo "$t4/remotes/bad.git" "$t4/seed-bad"

git clone "$t4/remotes/root.git" "$t4/work/root" >/dev/null 2>&1
mkdir -p "$t4/work/root/linux" "$t4/work/root/darwin"
git clone "$t4/remotes/ok.git" "$t4/work/root/linux/ok" >/dev/null 2>&1
git clone "$t4/remotes/bad.git" "$t4/work/root/linux/bad" >/dev/null 2>&1
ln -s "../linux/ok" "$t4/work/root/darwin/ok"

# Advance upstream remotes.
for name in root ok bad; do
    printf 'v2\n' >>"$t4/seed-$name/file"
    git -C "$t4/seed-$name" commit -am "v2" >/dev/null 2>&1
    git -C "$t4/seed-$name" push origin HEAD >/dev/null 2>&1
done

# Create local divergence in 'bad'.
git -C "$t4/work/root/linux/bad" config user.email "test@example.com"
git -C "$t4/work/root/linux/bad" config user.name "Test"
printf 'diverged\n' >"$t4/work/root/linux/bad/local"
git -C "$t4/work/root/linux/bad" add local
git -C "$t4/work/root/linux/bad" commit -m "local diverge" >/dev/null 2>&1

set +e
upgrade_out=$(bash "$DOTUTILS" upgrade "$t4/work/root" 2>&1)
upgrade_rc=$?
set -e
[[ "$upgrade_rc" -ne 0 ]] || fail "upgrade should return non-zero when one repo fails"
grep -q 'v2' "$t4/work/root/file" || fail "root repo should still upgrade"
grep -q 'v2' "$t4/work/root/linux/ok/file" || fail "ok nested repo should still upgrade despite bad repo"
ok_count=$(printf '%s\n' "$upgrade_out" | grep -c "Upgrading: $t4/work/root/linux/ok" || true)
assert_eq "1" "$ok_count" "symlinked darwin alias must not trigger duplicate upgrade"

# 5. Root Makefile lifecycle in isolated HOME/XDG dirs (including pinmark prune).
t5="$TMP_ROOT/t5"
mkdir -p "$t5/home" "$t5/xdg_config" "$t5/xdg_data"
HOME="$t5/home" XDG_CONFIG_HOME="$t5/xdg_config" XDG_DATA_HOME="$t5/xdg_data" \
    make -C "$ROOT_DIR" PLATFORM=linux TARGETS="git shell starship pinmark" install >/dev/null
assert_link_to "$ROOT_DIR/dotutils/linux/git/config/.gitconfig" "$t5/home/.gitconfig" "git install"
[[ -f "$t5/home/.gitconfig.d/user.personal" && -f "$t5/home/.gitconfig.d/user.work" ]] ||
    fail "git EXTRA_FILES should be initialized"
assert_link_to "$ROOT_DIR/dotutils/linux/shell/config/rc.sh" "$t5/home/.bashrc" "shell .bashrc"
assert_link_to "$ROOT_DIR/dotutils/linux/starship/config/starship.toml" "$t5/xdg_config/starship.toml" "starship install"

HOME="$t5/home" XDG_CONFIG_HOME="$t5/xdg_config" XDG_DATA_HOME="$t5/xdg_data" \
    make -C "$ROOT_DIR" PLATFORM=linux TARGETS="git shell starship pinmark" uninstall >/dev/null
[[ ! -L "$t5/home/.gitconfig" && -f "$t5/home/.gitconfig.d/user.personal" ]] ||
    fail "uninstall should remove managed link while keeping EXTRA_FILES"

HOME="$t5/home" XDG_CONFIG_HOME="$t5/xdg_config" XDG_DATA_HOME="$t5/xdg_data" \
    make -C "$ROOT_DIR" PLATFORM=linux TARGETS="git shell starship pinmark" prune >/dev/null

# 6. Shell functions: environment_add & clean startup under bash/zsh.
t6="$TMP_ROOT/t6"
mkdir -p "$t6/home" "$t6/d1" "$t6/d2" "$t6/d3"
bash -c '
    set -euo pipefail
    source "'"$ROOT_DIR"'/dotutils/linux/shell/config/dopre/00-functions.sh"
    TEST_PATH="'"$t6"'/d1"
    environment_add TEST_PATH 10 "'"$t6"'/d2"
    environment_add TEST_PATH -5 "'"$t6"'/d3"
    [[ "$TEST_PATH" == "'"$t6"'/d2:'"$t6"'/d1:'"$t6"'/d3" ]]
    environment_add TEST_PATH 20 "'"$t6"'/d3"
    [[ "$TEST_PATH" == "'"$t6"'/d3:'"$t6"'/d2:'"$t6"'/d1" ]]
    isnum -42
    ! isnum abc
'

HOME="$t6/home" SHELL_ROOT_DIR="$ROOT_DIR/dotutils/linux/shell/config" \
    bash -c 'source "$SHELL_ROOT_DIR/setup.sh"'

if command -v zsh >/dev/null 2>&1; then
    HOME="$t6/home" SHELL_ROOT_DIR="$ROOT_DIR/dotutils/linux/shell/config" \
        zsh -c 'source "$SHELL_ROOT_DIR/setup.sh"'
fi

# 7. Root doctor check should succeed on repository links and core tools.
make -C "$ROOT_DIR" doctor >/dev/null

printf 'All Annal tests passed!\n'
