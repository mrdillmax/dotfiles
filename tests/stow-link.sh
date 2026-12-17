#!/usr/bin/env bash
# stow linking: install_module_files links plain module files with stow —
# the classic Stow layout, package root = the module directory — conflicts
# are backed up and cleared, STATE_FILE keeps the link_path rows, --dry-run
# changes nothing, repo-only files stay in the repo, and templates plus
# placeholder paths stay on the render/copy/link_path path.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# --- a fake repo with one demo module ---------------------------------------
# The classic Stow layout: the module directory itself is the package, so the
# fixture files sit directly under modules/demo (no home/ level).
mkdir -p "$work/repo/modules/demo/.config/demo/weird.in" \
    "$work/repo/modules/demo/.config/firefox/@FIREFOX_PROFILE_DIR@" \
    "$work/repo/modules/demo/.config/obsidian-notes/@OBSIDIAN_VAULT@" \
    "$work/repo/modules/demo/plugin"
mkdir -p "$work/repo/modules/empty"
{
    printf 'DESCRIPTION="demo"\n'
    printf 'PACKAGES=()\nSERVICES=()\nREQUIRES=()\n'
} >"$work/repo/modules/demo/module.conf"
printf 'DESCRIPTION="empty"\n' >"$work/repo/modules/empty/module.conf"
printf 'repo plain\n' >"$work/repo/modules/demo/.config/demo/plain.conf"
mkdir -p "$work/repo/modules/demo/.config/demo/newdir"
printf 'repo nested\n' >"$work/repo/modules/demo/.config/demo/newdir/nested.conf"
printf 'repo user\n' >"$work/repo/modules/demo/.config/demo/user.conf"
printf 'repo linked\n' >"$work/repo/modules/demo/.config/demo/linked.conf"
printf 'repo rendered\n@UI_FONT@\n' >"$work/repo/modules/demo/.config/demo/tmpl.conf.in"
printf 'inner\n' >"$work/repo/modules/demo/.config/demo/weird.in/inner.conf"
printf 'profile chrome\n' >"$work/repo/modules/demo/.config/firefox/@FIREFOX_PROFILE_DIR@/user.js"
printf 'vault note\n' >"$work/repo/modules/demo/.config/obsidian-notes/@OBSIDIAN_VAULT@/note.conf"
# Repo-only files: module metadata, a uwsm-style env fragment and the plugin
# variant tree — none of them may ever reach $HOME.
printf 'repo-only fragment\n' >"$work/repo/modules/demo/fragment.common"
printf -- '-- plugin\n' >"$work/repo/modules/demo/plugin/init.lua"

# --- temporary HOME and state ------------------------------------------------
export REAL_HOME="$work/home"
export HOME="$REAL_HOME" # stow reads ~/.stow-global-ignore from here
export STATE_DIR="$work/state"
export STATE_FILE="$STATE_DIR/managed.tsv"
export BACKUP_DIR="$work/backup"
export DOTFILES_DIR="$work/repo"
export VERBOSE=0 ASSUME_YES=1 UI_FONT="TestFont" DRY_RUN=0
export CURSOR_THEME="" CURSOR_SIZE="" CONTROL_CENTER_BIND="" UI_SIZE=""
export MONO_FONT="" MONO_SIZE="" ICON_THEME="" GTK_THEME="" QT_UI_FONT5=""
export QT_UI_FONT6="" QT_MONO_FONT5="" QT_MONO_FONT6="" TERMINAL_APP=""
export TERMINAL_SERVICE=""
mkdir -p "$REAL_HOME/.config/demo" "$REAL_HOME/Obsidian/DemoVault" "$STATE_DIR" "$BACKUP_DIR"
printf 'target\tbackup\n' >"$BACKUP_DIR/manifest.tsv"
# Conflicts stow would abort on: a plain user file and a foreign symlink.
printf 'user content\n' >"$REAL_HOME/.config/demo/user.conf"
printf 'external content\n' >"$work/external"
ln -s "$work/external" "$REAL_HOME/.config/demo/linked.conf"
# A directory named *.in: stow prunes it with its subtree, so the file inside
# must not be treated as stow-managed (the prepass would clear its target).
mkdir -p "$REAL_HOME/.config/demo/weird.in"
printf 'keep me\n' >"$REAL_HOME/.config/demo/weird.in/inner.conf"
repo_before="$(find "$work/repo/modules/demo" -type f | sort)"

# shellcheck source=/dev/null
source "$ROOT/lib/common.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/install.sh"
# install_module_files reads module.conf through install.sh's loader.
# shellcheck disable=SC2034 # the lib functions read these after sourcing
load_module_conf() {
    DESCRIPTION=""
    PACKAGES=()
    SERVICES=()
    REQUIRES=()
    SYMLINKS=()
    # shellcheck source=/dev/null
    source "$1"
}
# The demo module ships a Firefox placeholder file; the profile lookup probes
# the live system, so pin it.
firefox_profile_dir() { printf 'test-profile\n'; }

# stow is a hard runtime dependency but is not installed in every test
# environment. The real tool runs when it is on PATH; otherwise a minimal
# stand-in covers the behaviour the installer depends on (see the stub header).
if command -v stow >/dev/null 2>&1; then
    STOW_MODE="real"
else
    STOW_MODE="stub"
    mkdir -p "$work/bin"
    cat >"$work/bin/stow" <<'STUB'
#!/usr/bin/env perl
# Minimal stand-in for GNU stow for the test suite. The installer invokes
#   stow --no-folding --ignore RE... -d DIR -t TARGET PKG
# with DIR the modules/ directory and PKG the module name (classic Stow
# layout: the package directory is modules/PKG). It depends on the 2.4.1
# behaviour verified in task 074: links are relative, --ignore is end-anchored
# (stow wraps it as qr{($regex)\z}), an ignored directory node prunes its
# whole subtree, and any conflict aborts every operation (rc=1, target
# untouched). The real stow is used when it is on PATH; this stub only
# replaces it where it cannot be installed.
use strict;
use warnings;
use Cwd qw(abs_path);
use File::Path qw(make_path);
use File::Spec;
use File::Find;
use Getopt::Long qw(GetOptionsFromArray);

my ($dir, $target, @ignores, $no_folding);
GetOptionsFromArray(\@ARGV,
    'ignore=s' => \@ignores,
    'dir=s'    => \$dir,
    'target=s' => \$target,
    'no-folding' => \$no_folding,
) or exit 2;
my ($pkg) = @ARGV;
defined $dir && defined $target && defined $pkg && $no_folding or exit 2;

my $pkgdir = File::Spec->catdir($dir, $pkg);
-d $pkgdir or do { print STDERR "stub stow: no package $pkgdir\n"; exit 1 };

# Plan phase: collect the linkable files and every conflict, changing nothing.
my (@plan, @conflicts);
find({
    no_chdir => 1,
    wanted   => sub {
        return unless -f $_;
        my $rel = File::Spec->abs2rel($_, $pkgdir);
        # A file is skipped when it or an ancestor directory node matches an
        # ignore regex (stow tests every node it walks, end-anchored).
        my $prefix = '';
        for my $part (File::Spec->splitdir($rel)) {
            $prefix = $prefix eq '' ? $part : "$prefix/$part";
            for my $re (@ignores) {
                return if $prefix =~ /($re)\z/;
            }
        }
        my $src = File::Spec->catfile($pkgdir, $rel);
        my $dst = File::Spec->catfile($target, $rel);
        if (-l $dst) {
            # stow only owns its own relative links; an absolute one is a
            # conflict even when it points at the same file (verified).
            my $raw = readlink $dst;
            if (substr($raw, 0, 1) ne '/' && abs_path($dst) eq abs_path($src)) {
                return;    # already points at this file
            }
            push @conflicts, "existing target is not owned by stow: $rel";
        }
        elsif (-e $dst) {
            push @conflicts, "cannot stow $rel over existing target $rel";
        }
        else {
            push @plan, [$src, $dst];
        }
    },
}, $pkgdir);

if (@conflicts) {
    print STDERR "WARNING! stowing $pkg would cause conflicts:\n";
    print STDERR "  * $_\n" for @conflicts;
    print STDERR "All operations aborted.\n";
    exit 1;
}

# Execute phase.
for my $pair (@plan) {
    my ($src, $dst) = @$pair;
    my (undef, $dst_dir) = File::Spec->splitpath($dst);
    # make_path dies when a component exists as a file (the conflict the
    # prepass cannot clear); real stow would have aborted in its plan phase.
    eval { make_path($dst_dir) };
    if ($@ || !-d $dst_dir) {
        print STDERR "stub stow: cannot create $dst_dir\nAll operations aborted.\n";
        exit 1;
    }
    symlink(File::Spec->abs2rel($src, $dst_dir), $dst) or do {
        print STDERR "stub stow: cannot link $dst\n";
        exit 1;
    };
}
exit 0;
STUB
    chmod +x "$work/bin/stow"
    PATH="$work/bin:$PATH"
    export PATH
fi
printf 'note: exercising the %s stow\n' "$STOW_MODE"

# --- the ignore predicate ----------------------------------------------------
if stow_ignored "a.in" &&
    stow_ignored "dir.in/b" &&
    stow_ignored "x/@FIREFOX_PROFILE_DIR@/user.js" &&
    ! stow_ignored "plain.conf" &&
    ! stow_ignored "x/y.inbackup" &&
    ! stow_ignored "x/@FIREFOX_PROFILE_DIR@y/z"; then
    pass "stow_ignored mirrors the stow ignore tails, subtree pruning included"
else
    fail "stow_ignored diverges from the stow --ignore semantics"
fi

# --- first run: links, backups, state, templates ------------------------------
out="$(install_module_files demo 2>&1)"
rc=$?

if [[ "$(find "$work/repo/modules/demo" -type f | sort)" == "$repo_before" ]]; then
    pass "the install writes nothing into the repo (--no-folding holds)"
else
    fail "the repo tree changed: $(diff <(echo "$repo_before") <(find "$work/repo/modules/demo" -type f | sort) | tr '\n' ' ')"
fi

# Repo-only files stay in the repo: no links in $HOME, no STATE_FILE rows.
if [[ ! -e $REAL_HOME/module.conf && ! -e $REAL_HOME/fragment.common &&
    ! -e $REAL_HOME/plugin ]] &&
    ! grep -q 'module\.conf\|fragment\.common\|/plugin/' "$STATE_FILE"; then
    pass "repo-only files (module.conf, .common, plugin/) are never linked"
else
    leaked=""
    for p in "$REAL_HOME/module.conf" "$REAL_HOME/fragment.common" "$REAL_HOME/plugin"; do
        [[ -e $p ]] && leaked+=" $p"
    done
    fail "repo-only leak:$leaked / state rows: $(grep -c 'module\.conf\|fragment\.common\|/plugin/' "$STATE_FILE" 2>/dev/null)"
fi

# --no-folding reproduces the per-file model: a target directory that does
# not exist yet is created as a real directory, never folded into a symlink
# to the repo (a rendered copy_file would then write into the repo).
if [[ -d $REAL_HOME/.config/demo/newdir && ! -L $REAL_HOME/.config/demo/newdir ]] &&
    [[ -L $REAL_HOME/.config/demo/newdir/nested.conf ]]; then
    pass "a new target directory is created real, not folded into a symlink"
else
    fail "newdir: $(ls -ld "$REAL_HOME/.config/demo/newdir" 2>&1)"
fi

resolved=""
if [[ -L $REAL_HOME/.config/demo/plain.conf ]]; then
    resolved="$(readlink -f "$REAL_HOME/.config/demo/plain.conf")"
fi
if [[ -L $REAL_HOME/.config/demo/plain.conf ]] &&
    [[ "$(readlink "$REAL_HOME/.config/demo/plain.conf")" != /* ]] &&
    [[ $resolved == "$work/repo/modules/demo/.config/demo/plain.conf" ]]; then
    pass "a plain module file is stow-linked with a relative symlink"
else
    fail "plain.conf: $(ls -l "$REAL_HOME/.config/demo/plain.conf" 2>&1) / rc=$rc"
fi

resolved=""
if [[ -L $REAL_HOME/.config/demo/user.conf ]]; then
    resolved="$(readlink -f "$REAL_HOME/.config/demo/user.conf")"
fi
if [[ -L $REAL_HOME/.config/demo/user.conf ]] &&
    [[ $resolved == "$work/repo/modules/demo/.config/demo/user.conf" ]]; then
    pass "a conflicting user file is replaced by the link"
else
    fail "user.conf conflict not cleared: $(ls -l "$REAL_HOME/.config/demo/user.conf" 2>&1)"
fi

original="$(awk -F'\t' -v p="$REAL_HOME/.config/demo/user.conf" \
    '$2 == p {print $5}' "$STATE_FILE" | tail -1)"
if [[ -f $original ]] && [[ "$(cat "$original")" == "user content" ]]; then
    pass "the conflicting file is backed up and the state points at the backup"
else
    fail "backup/original for user.conf: ${original:-none}"
fi

resolved=""
if [[ -L $REAL_HOME/.config/demo/linked.conf ]]; then
    resolved="$(readlink -f "$REAL_HOME/.config/demo/linked.conf")"
fi
if [[ -L $REAL_HOME/.config/demo/linked.conf ]] &&
    [[ $resolved == "$work/repo/modules/demo/.config/demo/linked.conf" ]]; then
    pass "a foreign symlink is replaced by the link"
else
    fail "linked.conf: $(ls -l "$REAL_HOME/.config/demo/linked.conf" 2>&1)"
fi

row="$(awk -F'\t' -v p="$REAL_HOME/.config/demo/plain.conf" \
    '$2 == p {print $1"|"$3"|"$4"|"$5}' "$STATE_FILE" | tail -1)"
if [[ $row == "link|$work/repo/modules/demo/.config/demo/plain.conf|-|-" ]]; then
    pass "the link row keeps the STATE_FILE v2 shape link_path wrote"
else
    fail "state row for plain.conf: ${row:-none}"
fi

if [[ -f $REAL_HOME/.config/demo/tmpl.conf && ! -L $REAL_HOME/.config/demo/tmpl.conf ]] &&
    grep -q TestFont "$REAL_HOME/.config/demo/tmpl.conf" &&
    grep -q 'repo rendered' "$REAL_HOME/.config/demo/tmpl.conf"; then
    pass "a .in template is rendered into a real file, not linked"
else
    fail "tmpl.conf: $(ls -l "$REAL_HOME/.config/demo/tmpl.conf" 2>&1)"
fi

if [[ -L $REAL_HOME/.config/firefox/test-profile/user.js ]] &&
    [[ ! -e $REAL_HOME/.config/firefox/@FIREFOX_PROFILE_DIR@ ]]; then
    pass "the placeholder path is resolved and linked, the literal path is absent"
else
    fail "firefox placeholder: $(ls -l "$REAL_HOME/.config/firefox/" 2>&1)"
fi

if [[ -f $REAL_HOME/.config/obsidian-notes/DemoVault/note.conf &&
    ! -L $REAL_HOME/.config/obsidian-notes/DemoVault/note.conf ]] &&
    [[ ! -e $REAL_HOME/.config/obsidian-notes/@OBSIDIAN_VAULT@ ]]; then
    pass "the Obsidian vault placeholder is resolved"
else
    fail "obsidian placeholder: $(find "$REAL_HOME/.config/obsidian-notes" 2>&1 | tr '\n' ' ')"
fi

resolved=""
if [[ -L $REAL_HOME/.config/demo/weird.in/inner.conf ]]; then
    resolved="$(readlink -f "$REAL_HOME/.config/demo/weird.in/inner.conf")"
fi
if [[ -L $REAL_HOME/.config/demo/weird.in/inner.conf ]] &&
    [[ $resolved == "$work/repo/modules/demo/.config/demo/weird.in/inner.conf" ]]; then
    pass "a file under an ignored directory is linked, not dropped by stow"
else
    fail "weird.in/inner.conf: $(ls -l "$REAL_HOME/.config/demo/weird.in/inner.conf" 2>&1)"
fi

# --- re-run: idempotent, no new state rows -------------------------------------
rows_before="$(wc -l <"$STATE_FILE")"
out="$(install_module_files demo 2>&1)"
rc=$?
rows_after="$(wc -l <"$STATE_FILE")"
if ((rc == 0)) && grep -q 'already linked' <<<"$out" &&
    [[ $rows_before == "$rows_after" ]]; then
    pass "a re-run reports the links and appends no state rows"
else
    fail "re-run: rc=$rc rows $rows_before -> $rows_after"
fi

# --- migration: an absolute link from the link_path era is recreated relative ---
rm -f "$REAL_HOME/.config/demo/plain.conf"
ln -s "$work/repo/modules/demo/.config/demo/plain.conf" \
    "$REAL_HOME/.config/demo/plain.conf"
out="$(install_module_files demo 2>&1)"
rc=$?
resolved=""
if [[ -L $REAL_HOME/.config/demo/plain.conf ]]; then
    resolved="$(readlink -f "$REAL_HOME/.config/demo/plain.conf")"
fi
if ((rc == 0)) && [[ -L $REAL_HOME/.config/demo/plain.conf ]] &&
    [[ "$(readlink "$REAL_HOME/.config/demo/plain.conf")" != /* ]] &&
    [[ $resolved == "$work/repo/modules/demo/.config/demo/plain.conf" ]]; then
    pass "an absolute self-link is replaced by a relative one, not aborted"
else
    fail "migration case: rc=$rc $(readlink "$REAL_HOME/.config/demo/plain.conf" 2>&1)"
fi

# --- dry-run: nothing changes ---------------------------------------------------
rm -f "$REAL_HOME/.config/demo/user.conf"
printf 'user content\n' >"$REAL_HOME/.config/demo/user.conf"
manifest_before="$(wc -l <"$BACKUP_DIR/manifest.tsv")"
rows_before="$(wc -l <"$STATE_FILE")"
out="$(DRY_RUN=1 install_module_files demo 2>&1)"
rc=$?
if ((rc == 0)) && [[ ! -L $REAL_HOME/.config/demo/user.conf ]] &&
    [[ "$(cat "$REAL_HOME/.config/demo/user.conf")" == "user content" ]] &&
    [[ "$(wc -l <"$BACKUP_DIR/manifest.tsv")" == "$manifest_before" ]] &&
    [[ "$(wc -l <"$STATE_FILE")" == "$rows_before" ]] &&
    grep -q '\[dry-run\] symlink' <<<"$out" &&
    grep -q '\[dry-run\] backup' <<<"$out"; then
    pass "dry-run plans the links and backups without touching anything"
else
    fail "dry-run leaked changes: $(cat "$REAL_HOME/.config/demo/user.conf" 2>&1)"
fi

# --- a real run without stow dies before the prepass touches anything -----------
# The check must precede the conflict clearing: a missing stow may not leave
# $HOME with conflicts removed and nothing linked. An explicit PATH with only
# bash makes the lookup fail regardless of the host's stow install.
mkdir -p "$work/nostow"
ln -s "$(command -v bash)" "$work/nostow/bash"
out="$( ( PATH="$work/nostow" install_module_files demo ) 2>&1 )"
rc=$?
if ((rc != 0)) && grep -q 'stow is required' <<<"$out" &&
    [[ ! -L $REAL_HOME/.config/demo/user.conf ]] &&
    [[ "$(cat "$REAL_HOME/.config/demo/user.conf")" == "user content" ]]; then
    pass "a missing stow aborts before the prepass clears any conflict"
else
    fail "missing-stow case: rc=$rc out=$out user=$(cat "$REAL_HOME/.config/demo/user.conf" 2>&1)"
fi

# --- a conflict the prepass cannot clear aborts the install -----------------------
mkdir -p "$work/repo/modules/demo/.config/demo/deep"
printf 'deep\n' >"$work/repo/modules/demo/.config/demo/deep/deep.conf"
printf 'not a directory\n' >"$REAL_HOME/.config/demo/deep"
out="$( ( install_module_files demo ) 2>&1 )"
rc=$?
if ((rc != 0)) && grep -q 'stow failed' <<<"$out" &&
    [[ "$(cat "$REAL_HOME/.config/demo/deep")" == "not a directory" ]] &&
    [[ ! -e $REAL_HOME/.config/demo/deep/deep.conf ]]; then
    pass "an unclearable conflict aborts with a clear message, target intact"
else
    fail "abort case: rc=$rc out=$out"
fi

# --- a package whose files are all ignored is a no-op --------------------------
# The empty module ships only module.conf: stow must leave the target alone
# instead of failing or linking nothing visible (verified with real stow).
out="$(install_module_files empty 2>&1)"
rc=$?
if ((rc == 0)); then
    pass "a module whose files are all ignored installs nothing"
else
    fail "empty module: rc=$rc out=$out"
fi

# --- task 105: the Features page disables the plugin variant ---------------------
# workspaces-plugin.conf ENABLED=0 keeps the plugin symlink away across
# installs; an absent file or ENABLED=1 links it as before, and dry-run
# plans without creating.
mkdir -p "$work/repo/modules/split-monitor-workspaces/plugin"
printf 'DESCRIPTION="test"\n' >"$work/repo/modules/split-monitor-workspaces/module.conf"
printf -- '-- test plugin\n' >"$work/repo/modules/split-monitor-workspaces/plugin/init.lua"
plugin_link="$REAL_HOME/.config/hypr/plugins/split-monitor-workspaces"

rm -f "$plugin_link" "$STATE_DIR/workspaces-plugin.conf"
out="$(install_module_files split-monitor-workspaces 2>&1)"
rc=$?
if ((rc == 0)) && [[ -L $plugin_link ]] &&
    [[ $(readlink -f "$plugin_link") == "$work/repo/modules/split-monitor-workspaces/plugin" ]]; then
    pass "without a state file the plugin symlink is created"
else
    fail "plugin default: rc=$rc link=$(ls -l "$plugin_link" 2>&1) out=$out"
fi

printf 'ENABLED=0\n' >"$STATE_DIR/workspaces-plugin.conf"
rm -f "$plugin_link"
out="$(install_module_files split-monitor-workspaces 2>&1)"
rc=$?
if ((rc == 0)) && [[ ! -L $plugin_link && ! -e $plugin_link ]] &&
    grep -q 'disabled in state' <<<"$out"; then
    pass "ENABLED=0 in the state file skips the plugin symlink"
else
    fail "plugin disabled: rc=$rc link=$(ls -ld "$plugin_link" 2>&1) out=$out"
fi

# The state file wins both ways: ENABLED=1 brings the link back.
printf 'ENABLED=1\n' >"$STATE_DIR/workspaces-plugin.conf"
out="$(install_module_files split-monitor-workspaces 2>&1)"
rc=$?
if ((rc == 0)) && [[ -L $plugin_link ]] &&
    [[ $(readlink -f "$plugin_link") == "$work/repo/modules/split-monitor-workspaces/plugin" ]]; then
    pass "ENABLED=1 in the state file creates the plugin symlink"
else
    fail "plugin re-enabled: rc=$rc link=$(ls -l "$plugin_link" 2>&1) out=$out"
fi

# A stale symlink does not survive the recorded state: ENABLED=0 with a link
# present removes it (backed up), so the state wins over the link.
printf 'ENABLED=0\n' >"$STATE_DIR/workspaces-plugin.conf"
out="$(install_module_files split-monitor-workspaces 2>&1)"
rc=$?
if ((rc == 0)) && [[ ! -L $plugin_link && ! -e $plugin_link ]] &&
    grep -q 'removed split-monitor-workspaces plugin symlink' <<<"$out"; then
    pass "ENABLED=0 removes a stale plugin symlink"
else
    fail "stale plugin link: rc=$rc link=$(ls -ld "$plugin_link" 2>&1) out=$out"
fi

# Dry-run never removes: the stale link survives a planned disabled run.
printf 'ENABLED=1\n' >"$STATE_DIR/workspaces-plugin.conf"
install_module_files split-monitor-workspaces >/dev/null 2>&1
printf 'ENABLED=0\n' >"$STATE_DIR/workspaces-plugin.conf"
out="$(DRY_RUN=1 install_module_files split-monitor-workspaces 2>&1)"
rc=$?
if ((rc == 0)) && [[ -L $plugin_link ]] && grep -q '\[dry-run\]' <<<"$out"; then
    pass "dry-run keeps a stale plugin symlink"
else
    fail "dry-run stale link: rc=$rc link=$(ls -ld "$plugin_link" 2>&1) out=$out"
fi

rm -f "$plugin_link" "$STATE_DIR/workspaces-plugin.conf"
out="$(DRY_RUN=1 install_module_files split-monitor-workspaces 2>&1)"
rc=$?
if ((rc == 0)) && [[ ! -e $plugin_link ]] && [[ ! -L $plugin_link ]] &&
    grep -q '\[dry-run\] symlink' <<<"$out"; then
    pass "dry-run plans the plugin symlink without creating it"
else
    fail "plugin dry-run: rc=$rc out=$out link=$(ls -ld "$plugin_link" 2>&1)"
fi

printf '\n%s (%s stow): %d passed, %d failed\n' \
    "$(basename "$0")" "$STOW_MODE" "$PASS" "$FAIL"
((FAIL == 0))
