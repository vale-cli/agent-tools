#!/bin/sh
#
# List the words a project uses that its STE dictionary does not approve,
# most frequent first.
#
#   names.sh [-n 40] path...
#
# In Simplified Technical English a word outside the dictionary is allowed
# when it is a technical noun or a technical verb: the name of a part, a
# tool, a unit, an action of the field. The dictionary leaves those to each
# project, and Vale reads them from the project's vocabulary. This counts
# what STEDictionary.Approved reports in the files given, so the words used
# most can be looked at first: each one goes in the vocabulary, or the text
# changes.
#
# A word with an alternative in the dictionary is marked with it. That is a
# word to replace, not one to add, unless the project uses it as a name.
#
# Needs vale and jq, and a config in which STEDictionary runs. Writes
# nothing.
set -u

n=40
while getopts n: opt; do
	case "$opt" in
	n) n=$OPTARG ;;
	*) echo "usage: names.sh [-n 40] path..." >&2; exit 2 ;;
	esac
done
shift $((OPTIND - 1))
[ $# -gt 0 ] || { echo "names.sh: give at least one path to read" >&2; exit 2; }

for tool in vale jq; do
	command -v "$tool" >/dev/null 2>&1 || { echo "names.sh: $tool is not on PATH" >&2; exit 2; }
done

out=$(vale --no-exit --output=JSON --filter='.Name == "STEDictionary.Approved"' "$@" 2>&1)
# Vale reports its own errors, such as a missing file, as one JSON object
# with a Code.
if ! printf '%s' "$out" | jq -e 'has("Code") | not' >/dev/null 2>&1; then
	echo "names.sh: vale did not run:" >&2
	printf '%s\n' "$out" | head -n 8 >&2
	exit 2
fi

printf '%s' "$out" | jq -r '
	[.[][] | {word: (.Match | ascii_downcase), use: (.Message | capture("gives: (?<a>.*)\\.$").a? // "")}]
	| group_by(.word)
	| map({word: .[0].word, n: length, use: .[0].use})
	| sort_by(-.n, .word)
	| .[] | [.n, .word, .use] | @tsv' |
	head -n "$n" |
	awk -F'\t' '
		BEGIN { printf "%5s  %-24s %s\n", "uses", "word", "the dictionary gives" }
		{ printf "%5d  %-24s %s\n", $1, $2, $3; total++ }
		END { if (!total) print "    (every word is approved or in the vocabulary)" }'
