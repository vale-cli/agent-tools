#!/bin/sh
#
# Tests for voice.sh.
#
#   sh skills/voice/scripts/test.sh
#
# Builds a small corpus in two formats and a contrast beside it, in a
# throwaway directory. Needs vale and jq on PATH; without them it reports
# that and passes.
set -u

command -v vale >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || {
	echo "skipped: needs vale and jq"
	exit 0
}

here=$(cd "$(dirname "$0")" && pwd)
voice() { sh "$here/voice.sh" "$@"; }
work=$(mktemp -d "${TMPDIR:-/tmp}/vale-voice-test.XXXXXX") || exit 1
trap 'rm -rf "$work"' EXIT
cd "$work" || exit 1
mkdir -p corpus contrast styles/Other

# Long, explained sentences, addressed to the reader, in short paragraphs.
long() {
	printf '%s\n\n%s\n\n%s\n' \
		"When we run the command with this configuration, you will see that the output includes every file (and its location) in the directory." \
		"The problem is that the configuration, which we wrote in the previous section, does not yet include the extension that you installed." \
		"In the following example, we are going to update the configuration so that you can see how $1 changes the output."
}
long "the first option" >corpus/one.md
long "a different setting" >corpus/two.md
long "the last of the options" >corpus/three.rst
long "one more option" >corpus/four.adoc

# Clipped statements, opened with a conjunction, in one long paragraph.
short() {
	echo "The run is fast. So the cache helps. It skips old files. And $1 stays the same. The rule fires once. This was the test, not the goal. Nothing else moves. The page is clean. It reads well. The fix is small."
}
short "the output" >contrast/a.md
short "the report" >contrast/b.md
short "the page" >contrast/c.md

fails=0
ok() { echo "ok    $1"; }
bad() {
	echo "FAIL  $1"
	fails=$((fails + 1))
}
has() { case "$3" in *"$2"*) ok "$1" ;; *) bad "$1: expected '$2' in: $3" ;; esac }
lacks() { case "$3" in *"$2"*) bad "$1: did not expect '$2' in: $3" ;; *) ok "$1" ;; esac }
row() { printf '%s\n' "$1" | grep "^$2 "; }

out=$(voice mine corpus contrast)
has "a habit only the contrast has is a ban" "ban: the corpus never does this" "$(row "$out" Clipped)"
has "an opener only the contrast has is a ban" "ban:" "$(row "$out" StartsSo)"
has "a habit only the corpus has is required" "require:" "$(row "$out" You)"
has "full forms required ban contractions" "require:" "$(row "$out" Uncontracted)"
has "a habit whose opposite is required is a ban" "ban: the corpus does the opposite" "$(row "$out" Contracted)"
has "a habit with no opposite keeps its verdict" " -" "$(row "$out" Latin)"
has "every candidate has a row" "Latin" "$out"

out=$(voice profile corpus)
has "the profile reads Markdown" "one.md" "$out"
has "the profile reads reStructuredText" "three.rst" "$out"
has "the profile reads AsciiDoc" "four.adoc" "$out"
has "the profile gives a range" "Words per sentence:" "$out"
has "each file is held out against the others" "of 4 files are inside the ranges of the others" "$out"
lacks "like files are not far out" "is out on: ease, sentence" "$out"

cp contrast/a.md corpus/odd.md
out=$(voice profile corpus)
has "a file unlike the rest is named" "odd.md is out on:" "$out"
has "a failed hold-out says what to do" "Add files to the corpus" "$out"
rm corpus/odd.md

voice rules corpus styles/House >/dev/null
for f in Ease SentenceLength ParagraphLength LongWords; do
	[ -f "styles/House/$f.yml" ] && ok "rules writes $f" || bad "rules writes $f"
done

printf 'StylesPath = styles\nMinAlertLevel = suggestion\n\n[*]\nBasedOnStyles = House, Other\n' >.vale.ini
printf 'extends: existence\nmessage: "No %%s."\nlevel: error\ntokens:\n  - The problem is that\n' >styles/Other/Phrase.yml

out=$(vale --no-exit --output=line corpus)
lacks "the written rules leave the corpus alone" "House." "$out"
out=$(vale --no-exit --output=line contrast)
has "the written rules report the contrast" "House.SentenceLength" "$out"
has "a message says which way the draft is off" "the voice runs from" "$out"

out=$(voice conflicts corpus House)
has "a project rule that reports the corpus is listed" "Other.Phrase = NO" "$out"
has "the line says how often" "4 in the corpus" "$out"
lacks "the voice's own style is not a conflict" "House." "$out"

rm styles/Other/Phrase.yml
has "no conflicts says so" "No rule in the project" "$(voice conflicts corpus House)"

out=$(voice profile contrast/a.md 2>&1)
has "a file where a directory belongs is refused" "is not a directory" "$out"
mkdir few && cp corpus/one.md corpus/two.md few
out=$(voice profile few 2>&1)
has "two files are too few for a profile" "at least three files" "$out"

# habits.json describes every rule, and each pair points both ways.
names=$(ls "$here/../styles/Voice" | sed -n 's/\.yml$//p' | jq -R . | jq -sc 'sort')
has "every rule has an entry in habits.json" "$names" "$(jq -c 'keys' "$here/../habits.json")"
has "each opposite names its own opposite back" "[]" \
	"$(jq -c '. as $h | to_entries | map(select(.value.opposite and $h[.value.opposite].opposite != .key) | .key)' "$here/../habits.json")"

[ "$fails" -eq 0 ] && echo "all passed" || echo "$fails failed"
exit "$fails"
