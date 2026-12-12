---
name: voice
description: Builds a Vale style that holds drafts to a writer's own voice, measured from a corpus of their writing, and writes drafts in that voice. Use when the user says "match my voice", "write it the way I write", "in my words", "make a style from my posts", or "this doesn't sound like me".
allowed-tools: Bash(sh ${CLAUDE_SKILL_DIR}/scripts/voice.sh *)
---

# Hold drafts to a writer's voice

## When to use this

The user has writing of their own and wants new drafts to read like it. The
output is a style in the project: rules for the habits the writing never has,
rules for the ones it always has, and four measures of how it reads. Vale then
checks each draft, and the edit hook reports what is off as you write.

For a voice someone else described, use the `Voices` package. For a written
style guide, use `from-guide`.

## Prerequisites

1. `vale ls-config` resolves and lists the project's styles directory. If it
   does not, run `setup` first.
2. `jq` is on `PATH`.
3. A corpus: a directory of at least three pieces the user wrote, in any
   format Vale reads (Markdown, AsciiDoc, reStructuredText, Org, HTML, plain
   text). Five or more is better. Ask where it is.

Convert a corpus from the web with its markup intact. A code span that
arrives as plain text counts as words, and the measures move.

## Workflow: find the habits

`${CLAUDE_SKILL_DIR}` is the directory this file is in. Each step below is
one command of `scripts/voice.sh`. The corpus is only read.

**1. Find a contrast.** A habit shows only against writing that lacks it. Use
other prose from the same project, in a directory of its own. If there is
none, write a draft on one of the corpus's subjects before reading the
corpus closely, and use that.

**2. Mine the habits.**

```bash
sh ${CLAUDE_SKILL_DIR}/scripts/voice.sh mine <corpus> <contrast>
```

```
Rule               corpus  contrast   verdict
Clipped                 0       1.3   ban: the corpus never does this
StartsSo                0       1.3   ban: the corpus never does this
Parenthetical        10.8       0.7   require: far more common in the corpus
You                  26.9       6.8   require: far more common in the corpus
```

Show the user the table and ask which verdicts to keep. A corpus of a few
files is thin evidence, and the user knows which habits are theirs.

**3. Write the rules.** Copy each kept `ban` rule from
`${CLAUDE_SKILL_DIR}/styles/Voice/` into the project's own style folder, with
its test cases. Name the style for the writer or the publication, never
`Voice`.

A `require` on `Contracted`, `Uncontracted`, `SerialComma`,
`NoSerialComma`, `Numeral`, or `Spelled` needs no rule of its own. `mine` bans its opposite, and that
ban holds it.

For any other `require` verdict, write an `occurrence` rule with a `min`,
since the candidate reports each use:

```yaml
# styles/House/Address.yml
extends: occurrence
message: "Walk the reader through it with 'we' and 'you'."
level: suggestion
scope: summary
ignorecase: true
min: 5
token: '\b(?:we|you|our|your)\b'
```

## Workflow: measure the voice

**4. Check that the measures hold.**

```bash
sh ${CLAUDE_SKILL_DIR}/scripts/voice.sh profile <corpus>
```

The last lines hold each file out and test it against the ranges of the
others. Report that count to the user as it is printed. When files are out,
ask for more writing before widening the ranges with `-k`.

**5. Write the measures as rules.**

```bash
sh ${CLAUDE_SKILL_DIR}/scripts/voice.sh rules <corpus> styles/House
```

This writes four `metric` rules. Each message gives the draft's number, the
range, and what to change on either side of it.

**6. Let the voice win.** Add the style to `BasedOnStyles` in a section that
matches the drafts and the corpus, then list the project's other rules that
report the corpus:

```bash
sh ${CLAUDE_SKILL_DIR}/scripts/voice.sh conflicts <corpus> House
```

Each line it prints is ready to paste into that section. Paste them. A rule
that reports the writer's own phrase is wrong for these files.

**7. Prove it.** Run `vale test styles/House`, then lint the corpus: it has
to come back clean apart from spelling. Lint the contrast: it has to report.
Show the user both counts.

## Workflow: write in the voice

1. Read two files from the corpus before writing. Work from them, never from
   a description of them.
2. Write the draft with the editing tools, so the edit hook checks it.
3. Run `vale` on the draft. Fix what the voice's style reports.
4. Revise at most three times. Then report which measures are still out.
   Reading ease and long words follow the subject as well as the voice, and
   padding prose to move a number makes it worse.

The voice's rules are suggestions and warnings. Tell the user to set the
plugin's alert level to `warning` or `suggestion`, or the edit hook stays
silent about them.

## Notes

- Never switch off a rule of the voice's own style to clear an alert.
- When another style reports a phrase the corpus uses, switch that rule off
  for these files and leave the phrase.
- Add writing to the corpus and run steps 4 to 6 again as the voice changes.
