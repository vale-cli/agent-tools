#!/bin/sh
#
# Tests for the stop hook, and for what the edit hook does for it.
#
#   sh hooks/test.sh
#
# Each case runs in a throwaway git repository with one error-level rule.
# Needs vale and git on PATH; without them it reports that and passes.
set -u

command -v vale >/dev/null 2>&1 && command -v git >/dev/null 2>&1 || {
	echo "skipped: needs vale and git"
	exit 0
}

here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/vale-hooks.XXXXXX") || exit 1
TMPDIR=$work/tmp
export TMPDIR
mkdir -p "$TMPDIR" "$work/repo/styles/T"
trap 'rm -rf "$work"' EXIT

cd "$work/repo" || exit 1
git init -q .
cat >.vale.ini <<'INI'
StylesPath = styles
MinAlertLevel = suggestion

[*.md]
BasedOnStyles = T
INI
cat >styles/T/No.yml <<'YML'
extends: existence
message: "Don't write '%s'."
level: error
tokens:
  - foo
YML
repo=$(git rev-parse --show-toplevel)

sid=test-session
stamp=$TMPDIR/vale-turn.$sid
payload() { printf '{"session_id":"%s","cwd":"%s","stop_hook_active":%s}' "$sid" "$repo" "${1:-false}"; }
mark() { payload | sh "$here/vale-stop.sh" mark; }
check() { payload "${1:-false}" | sh "$here/vale-stop.sh" check; }
# The turn began a while ago, so anything written now is newer than it.
began() { mark && touch -t 202001010000 "$stamp"; }

fails=0
ok() { echo "ok    $1"; }
bad() {
	echo "FAIL  $1"
	fails=$((fails + 1))
}
silent() { [ -z "$2" ] && ok "$1" || bad "$1: expected no output, got: $2"; }
has() { case "$3" in *"$2"*) ok "$1" ;; *) bad "$1: expected '$2' in: $3" ;; esac }

began
echo "A page with foo in it." >a.md
out=$(check)
has "a file changed from the shell is reported" '"decision":"block"' "$out"
has "the report names the file" 'a.md' "$out"
has "the report holds the alert" "T.No [error]" "$out"

silent "a turn a stop hook already continued is left alone" "$(check true)"

began
echo "A page with foo in it." >a.md
printf '{"session_id":"%s","tool_input":{"file_path":"%s/a.md"}}' "$sid" "$repo" |
	sh "$here/vale-edit.sh" >/dev/null
silent "a file the edit hook was given is not reported again" "$(check)"

began
echo "A clean page." >a.md
silent "a clean file says nothing" "$(check)"

mark
echo "A page with foo in it." >a.md
touch -t 201901010000 a.md
silent "a file last changed before the turn is left alone" "$(check)"

began
echo "A page with foo in it." >a.md
rm -f "$stamp"
silent "a session with no stamp is left alone" "$(check)"

began
echo "ignored.md" >.gitignore
echo "A page with foo in it." >ignored.md
echo "A clean page." >a.md
silent "a file git ignores is left alone" "$(check)"
rm -f .gitignore ignored.md

began
i=0
while [ $i -lt 21 ]; do
	echo "A page with foo in it." >"n$i.md"
	i=$((i + 1))
done
silent "more than 20 changed files is a build, not an edit" "$(check)"

out=$(printf '{"tool_input":{"file_path":"%s/n0.md"}}' "$repo" | VALE_HOOK_PLAIN=1 sh "$here/vale-edit.sh")
has "the edit hook can report as plain text" "Vale reports 1 alert(s)" "$out"
case "$out" in *hookSpecificOutput*) bad "plain text has no envelope" ;; *) ok "plain text has no envelope" ;; esac

out=$(printf '{"tool_input":{"file_path":"%s/n0.md"}}' "$repo" | sh "$here/vale-edit.sh")
has "the edit hook still answers in its envelope" '"hookEventName":"PostToolUse"' "$out"

[ "$fails" -eq 0 ] && echo "all passed" || echo "$fails failed"
exit "$fails"
