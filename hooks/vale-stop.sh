#!/bin/sh
#
# Stop: lint the prose files the assistant changed from the shell this turn,
# and hold the turn open once if any of them has alerts.
#
# The edit hook sees a file only when it is written with the editing tools.
# A file rewritten by a script, sed, or a heredoc gets past it. This closes
# that gap: `mark` runs when a prompt is submitted and stamps the turn, and
# `check` runs when the assistant stops and looks at what changed since.
#
# Only what the edit hook has not already reported is checked: it records
# each file it is given, and those are skipped here.
#
# Silent by design, like the edit hook: no Vale, no git, nothing changed, a
# clean run, or a turn already continued by a stop hook all exit 0 with no
# output.
#
# POSIX sh and POSIX tools only.
set -u

command -v vale >/dev/null 2>&1 || exit 0
command -v git >/dev/null 2>&1 || exit 0

payload=$(cat)

field() {
	printf '%s\n' "$payload" |
		sed -n 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1
}

# The session names the turn's files. An id is letters, digits, dashes and
# underscores; anything else is not one this hook will put in a path.
sid=$(field session_id)
case "$sid" in
'' | *[!A-Za-z0-9_-]*) exit 0 ;;
esac
tmp=${TMPDIR:-/tmp}
stamp=$tmp/vale-turn.$sid
seen=$tmp/vale-seen.$sid

if [ "${1:-check}" = mark ]; then
	: >"$stamp" 2>/dev/null
	: >"$seen" 2>/dev/null
	exit 0
fi

# Without a stamp there is no turn to measure from: the session began before
# the plugin was installed, or the temporary directory was cleared.
[ -f "$stamp" ] || exit 0

# One reminder a turn. The assistant may leave an alert for a good reason,
# and a second block would only repeat the first.
case "$payload" in
*'"stop_hook_active":true'* | *'"stop_hook_active": true'*) exit 0 ;;
esac

cwd=$(field cwd | sed 's/\\\\/\//g; s/\\\//\//g')
[ -n "$cwd" ] && [ -d "$cwd" ] && cd "$cwd" 2>/dev/null
top=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
cd "$top" || exit 0

edit=$(cd "$(dirname "$0")" 2>/dev/null && pwd)/vale-edit.sh
[ -f "$edit" ] || exit 0

# Modified and untracked files, newer than the stamp, that the edit hook was
# not given. The edit hook decides which of them Vale lints.
changed=$(git ls-files -m -o --exclude-standard 2>/dev/null | while IFS= read -r f; do
	[ -f "$f" ] || continue
	[ -n "$(find "$f" -prune -newer "$stamp" 2>/dev/null)" ] || continue
	[ -f "$seen" ] && grep -Fxq -- "$top/$f" "$seen" && continue
	printf '%s\n' "$f"
done)
[ -n "$changed" ] || exit 0

# A step that rewrites many files is a build, not an edit.
[ "$(printf '%s\n' "$changed" | grep -c .)" -le 20 ] || exit 0

report=$(printf '%s\n' "$changed" | while IFS= read -r f; do
	out=$(printf '{"file_path":"%s"}' "$top/$f" | VALE_HOOK_PLAIN=1 sh "$edit" 2>/dev/null)
	[ -n "$out" ] && printf '%s\n%s\n\n' "$f" "$out"
done)
[ -n "$report" ] || exit 0

printf '%s' "These files changed during this turn without the editing tools, so they were not checked as they were written:

$report

If you changed a file listed here, fix it now. If you did not, leave it and say so." | awk '
	BEGIN { printf "{\"decision\":\"block\",\"reason\":\"" }
	{
		gsub(/\\/, "\\\\")
		gsub(/"/, "\\\"")
		gsub(/\t/, "\\t")
		gsub(/\r/, "")
		printf "%s%s", (NR > 1 ? "\\n" : ""), $0
	}
	END { print "\"}" }
'
