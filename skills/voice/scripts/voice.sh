#!/bin/sh
#
# Measure a voice from a corpus of the writer's own files.
#
#   voice.sh mine <corpus> <contrast>     which habits set the corpus apart
#   voice.sh profile <corpus>             the range of each measure, and a
#                                         hold-one-out check of those ranges
#   voice.sh rules <corpus> <style-dir>   write the ranges as metric rules
#   voice.sh conflicts <corpus> [Style]   project rules that report the corpus
#
# A corpus is a directory of files in any format Vale reads. Every count
# comes from Vale, so markup is handled the way a lint run handles it.
#
# A range is the mean of a measure across the corpus, plus and minus two
# standard deviations. The lowest and highest file would be too tight: a
# handful of files never shows a voice's whole range. -k <n> sets how many
# standard deviations, in tenths: -k 15 is one and a half. A range is never
# narrower than a tenth of its mean on each side.
#
# POSIX sh and POSIX tools, plus vale and jq. The corpus is only read.
set -u

usage() {
	sed -n '3,9p' "$0" | sed 's/^# \{0,1\}//' >&2
	exit 2
}

pad=20
while getopts k: opt; do
	case "$opt" in
	k) pad=$OPTARG ;;
	*) usage ;;
	esac
done
shift $((OPTIND - 1))
case "$pad" in
'' | *[!0-9]*) echo "voice.sh: -k takes a whole number of tenths" >&2; exit 2 ;;
esac

cmd=${1:-}
[ -n "$cmd" ] || usage
shift

command -v vale >/dev/null 2>&1 || { echo "voice.sh: vale is not on PATH" >&2; exit 2; }
command -v jq >/dev/null 2>&1 || { echo "voice.sh: jq is not on PATH" >&2; exit 2; }

here=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/vale-voice.XXXXXX") || exit 2
trap 'rm -rf "$work"' EXIT INT TERM

need_dir() {
	[ -d "$1" ] || { echo "voice.sh: $1 is not a directory" >&2; exit 2; }
}

# One object per file: the counts, and the four measures made from them.
# `vale ls-metrics` prints a bare object for one file and an object keyed by
# file for several; both become the same list here.
measures() {
	vale ls-metrics "$1" 2>/dev/null | jq -c '
		def r: (. * 10 | round) / 10;
		(if has("words") then {"(file)": .} else . end)
		| to_entries
		| map(select(.value.words > 0 and .value.sentences > 0 and .value.paragraphs > 0))
		| map({
			file: .key,
			words: .value.words,
			ease: (.value.flesch_reading_ease | r),
			sentence: (.value.words / .value.sentences | r),
			paragraph: (.value.sentences / .value.paragraphs | r),
			long: (100 * .value.long_words / .value.words | r)
		})'
}

# The range of each measure across a list of files: the mean, plus and minus
# $pad tenths of a sample standard deviation. The spread is never less than
# a tenth of the mean, so files that happen to agree do not make a law.
RANGES='
	def r: (. * 10 | round) / 10;
	def ranges($pad):
		. as $files
		| reduce ("ease", "sentence", "paragraph", "long") as $m ({};
			($files | map(.[$m])) as $v
			| ($v | add / length) as $mean
			| (($v | map(. - $mean | . * .) | add) / (($v | length) - 1) | sqrt) as $sd
			| ([$sd * $pad / 10, $mean / 10] | max) as $half
			| .[$m] = {
				min: ($mean - $half | r),
				max: ($mean + $half | r)
			});
'

# How often each candidate rule reports a directory, per 1,000 words.
rates() {
	printf 'StylesPath = %s/styles\nMinAlertLevel = suggestion\n\n[*]\nBasedOnStyles = Voice\n' "$here" >"$work/mine.ini"
	words=$(measures "$1" | jq 'map(.words) | add // 0')
	[ "$words" -gt 0 ] || { echo "voice.sh: Vale read no prose in $1" >&2; exit 2; }
	vale --no-global --no-exit --config="$work/mine.ini" --output=JSON "$1" 2>/dev/null |
		jq -c --argjson words "$words" '
			[.[] | .[] | .Check | sub("^Voice\\."; "")]
			| group_by(.) | map({key: .[0], value: (1000 * length / $words * 10 | round / 10)})
			| from_entries'
}

case "$cmd" in
mine)
	[ $# -eq 2 ] || usage
	need_dir "$1"
	need_dir "$2"
	rates "$1" >"$work/corpus.json"
	rates "$2" >"$work/contrast.json"
	ls "$here/styles/Voice" | sed -n 's/\.yml$//p' | jq -R . | jq -s . >"$work/names.json"
	echo "Per 1,000 words:"
	echo
	printf '%-16s %8s %9s   %s\n' Rule corpus contrast verdict
	# A habit whose opposite is required is banned.
	jq -r --slurpfile c "$work/corpus.json" --slurpfile x "$work/contrast.json" '
		{Contracted: "Uncontracted", Uncontracted: "Contracted",
		 SerialComma: "NoSerialComma", NoSerialComma: "SerialComma",
		 Numeral: "Spelled", Spelled: "Numeral"} as $opp
		| (map(. as $n
			| ($c[0][$n] // 0) as $a | ($x[0][$n] // 0) as $b
			| {key: $n, value: {a: $a, b: $b, v:
				(if $a == 0 and $b >= 0.5 then "ban: the corpus never does this"
				 elif $b == 0 and $a >= 2 then "require: the corpus does, the contrast never"
				 elif $a >= 2 and $a >= 3 * $b then "require: far more common in the corpus"
				 elif $b >= 2 and $b >= 3 * $a then "consider a ban: rare in the corpus"
				 else "-" end)}})
			| from_entries) as $r
		| .[] as $n | $r[$n] as $e
		| (if ($e.v | test("^(-|consider)")) and ($r[$opp[$n] // ""].v // "" | startswith("require"))
			then "ban: the corpus does the opposite" else $e.v end) as $v
		| [$n, $e.a, $e.b, $v]
		| @tsv' "$work/names.json" |
		awk -F '\t' '{ printf "%-16s %8s %9s   %s\n", $1, $2, $3, $4 }'
	;;

profile)
	[ $# -eq 1 ] || usage
	need_dir "$1"
	measures "$1" >"$work/m.json"
	n=$(jq length "$work/m.json")
	[ "$n" -ge 3 ] || { echo "voice.sh: a profile needs at least three files Vale can read; found $n" >&2; exit 2; }
	printf '%-36s %7s %9s %10s %6s\n' File ease sentence paragraph long
	jq -r '.[] | [(.file | split("/") | last), .ease, .sentence, .paragraph, .long] | @tsv' "$work/m.json" |
		awk -F '\t' '{ printf "%-36.36s %7s %9s %10s %6s\n", $1, $2, $3, $4, $5 }'
	echo
	jq -r --argjson pad "$pad" "$RANGES"'
		ranges($pad) | to_entries[] | "\(.key): \(.value.min) to \(.value.max)"' "$work/m.json" |
		sed 's/^ease:/Reading ease:/; s/^sentence:/Words per sentence:/; s/^paragraph:/Sentences per paragraph:/; s/^long:/Long words (%):/'
	echo
	# Each file against the ranges of the others: does the profile describe
	# writing it has not seen?
	jq -r --argjson pad "$pad" "$RANGES"'
		. as $all
		| [range(0; length) as $i
			| ($all | del(.[$i]) | ranges($pad)) as $r
			| $all[$i] as $f
			| {file: ($f.file | split("/") | last),
			   out: [("ease", "sentence", "paragraph", "long")
				| select($f[.] < $r[.].min or $f[.] > $r[.].max)]}]
		| (map(select(.out | length == 0)) | length) as $in
		| "Held out one at a time, \($in) of \(length) files are inside the ranges of the others.",
		  (.[] | select(.out | length > 0) | "  \(.file) is out on: \(.out | join(", "))"),
		  (if $in < length then "The ranges are tighter than the voice. Add files to the corpus, or widen them with -k." else empty end)
	' "$work/m.json"
	;;

rules)
	[ $# -eq 2 ] || usage
	need_dir "$1"
	mkdir -p "$2" || exit 2
	measures "$1" >"$work/m.json"
	n=$(jq length "$work/m.json")
	[ "$n" -ge 3 ] || { echo "voice.sh: a profile needs at least three files Vale can read; found $n" >&2; exit 2; }
	jq -r --argjson pad "$pad" "$RANGES"'ranges($pad) | to_entries[] | "\(.key) \(.value.min) \(.value.max)"' "$work/m.json" |
		# A condition compares floating-point numbers, so 18 is written 18.0.
		awk '{ printf "%s %.1f %.1f\n", $1, $2, $3 }' |
		while read -r name min max; do
			case "$name" in
			ease)
				file=Ease formula='round(10 * flesch_reading_ease) / 10'
				msg="Reading ease is %s, and the voice runs from $min to $max. Below it, shorten the longest sentences. Above it, join short sentences and explain more."
				;;
			sentence)
				file=SentenceLength formula='round(10 * words / sentences) / 10'
				msg="Sentences average %s words, and the voice runs from $min to $max. Below it, join the ones that share an idea. Above it, split the ones with two."
				;;
			paragraph)
				file=ParagraphLength formula='round(10 * sentences / paragraphs) / 10'
				msg="Paragraphs average %s sentences, and the voice runs from $min to $max. Below it, let a point take two sentences. Above it, break after each point."
				;;
			long)
				file=LongWords formula='round(1000 * long_words / words) / 10'
				msg="%s%% of the words are long, and the voice runs from $min to $max. Below it, use the exact term where there is one. Above it, use the common word."
				;;
			esac
			# One rule holds both ends: the condition is the formula again,
			# for the lower one.
			printf 'extends: metric\nmessage: "%s"\nlevel: suggestion\nformula: %s\ncondition: "> %s || %s < %s"\n' \
				"$msg" "$formula" "$max" "$formula" "$min" >"$2/$file.yml"
			echo "$2/$file.yml"
		done
	;;

conflicts)
	[ $# -ge 1 ] && [ $# -le 2 ] || usage
	need_dir "$1"
	own=${2:-}
	out=$(vale --no-exit --output=JSON "$1" 2>"$work/err") || {
		echo "voice.sh: vale could not lint $1:" >&2
		grep -v '^[[:space:]]*$' "$work/err" | tail -n 2 >&2
		exit 2
	}
	# Vale.* is spelling and terms: a hit there is a word for the vocabulary,
	# not a habit of the voice.
	printf '%s\n' "$out" | jq -r --arg own "$own" '
		[.[] | .[] | select((.Check | startswith("Vale.")) | not)
			| select($own == "" or (.Check | startswith($own + ".") | not))]
		| group_by(.Check)
		| map("\(.[0].Check) = NO   # \(length) in the corpus, such as \(.[0].Match | .[0:40] | @json)")
		| if length == 0 then "No rule in the project'"'"'s configuration reports the corpus." else .[] end'
	;;

*) usage ;;
esac
