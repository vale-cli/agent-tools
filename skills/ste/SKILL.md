---
name: ste
description: Holds documentation to Simplified Technical English (ASD-STE100) with Vale's STE package — the sentence, verb, procedure and safety rules, and the dictionary built from the user's own copy of the specification. Use when the user says "write this in STE", "check for Simplified Technical English", "ASD-STE100", "controlled language", or "make our procedures unambiguous".
allowed-tools: Bash(sh ${CLAUDE_SKILL_DIR}/scripts/names.sh *)
---

# Hold text to Simplified Technical English

## When to use this

The user wants maintenance procedures, operating instructions, or any text
that must be read one way only, held to Simplified Technical English (STE).
Vale's [`STE` package](https://github.com/vale-cli/STE) checks it: sentence
and paragraph limits, tenses, the passive voice, -ing forms, noun clusters,
the form of a step, notes, warnings and cautions, and, with the dictionary,
every word and its part of speech.

The rules are checks, not a prompt. Once the package is set up, the edit hook
reports what each draft breaks, in the session, the editor and CI alike.

For plain language with no fixed vocabulary, use the `PlainLanguage` or
`GlobalEnglish` package through `setup`.

## Prerequisites

1. `vale --version` is 3.32.0 or later.
2. `vale ls-config` resolves. If it does not, run `setup` first.
3. For the dictionary: Python 3, and the user's own copy of the specification
   (see step 3).

## Workflow: the rules

**1. Add the package** to `.vale.ini` and enable `STE` for the files that
hold the technical text. Leave other files, such as a changelog, on the
styles they have:

```ini
Packages = https://github.com/vale-cli/STE/releases/latest/download/STE.zip

[docs/manuals/**/*.md]
BasedOnStyles = STE
```

```bash
vale sync
```

`STE` reads a numbered list as a procedure and applies the limits for one
there: 20 words a sentence, one instruction a sentence, a command. Other
text has the limits of descriptive writing. A procedure written as bullets
or as paragraphs is not checked as one; say so if the corpus has them.

**2. Run it and report the first count by rule**, as `triage` does. Rules
that count (`SentenceLength`, `StepLength`, `ParagraphLength`, `Semicolons`,
`Contractions`) are errors. Rules that read grammar (`Passive`, `Tenses`,
`IngForms`, `NounClusters`) are warnings, because a part-of-speech tagger is
sometimes wrong. The edit hook reports errors only by default: to have the
warnings reported on each edit, raise the ones the user wants held, with the
reason beside each:

```ini
# Procedures are active: contract clause 4.2.
STE.StepPassive = error
STE.Tenses = error
```

## Workflow: the dictionary

`STEDictionary` checks every word against the dictionary of the
specification. The package does not include that dictionary, which belongs
to ASD. Each user makes it from their own copy.

**3. Ask the user for their copy.** ASD-STE100 is a free download from
<https://www.asd-ste100.org>. Ask for the path to `ASD-STE100_ISSUE9.pdf`.
Do not download it for them from another site, and do not write a word list
from memory: a list that is not the dictionary reports the wrong words with
the specification's authority.

**4. Make the word list and the module**, with the two scripts the package
ships. Find the styles directory with `vale ls-dirs` or the `StylesPath` of
the config:

```bash
pip install pdfplumber
python3 styles/STEDictionary/import.py ASD-STE100_ISSUE9.pdf > words.txt
python3 styles/STEDictionary/dictionary.py words.txt \
  > styles/config/scripts/ste_words.tengo
```

`import.py` prints how many entries it read. Compare the two counts with the
ones the introduction of the dictionary gives, and tell the user both.

**5. Keep both files out of a public repository.** The specification's
copyright notice permits no reproduction or publication of it, in whole or
in part, without written authority from ASD, and the word list is taken
from it. Add them to `.gitignore` and say why:

```gitignore
words.txt
styles/config/scripts/ste_words.tengo
```

Each contributor and the CI job then make the module from a copy of the PDF
that the project keeps in a private place. If the user says their
organization holds the right to reproduce the specification, committing the
files is their decision; do not make it for them.

**6. Enable the style** beside `STE`:

```ini
BasedOnStyles = STE, STEDictionary
```

## Workflow: technical nouns and verbs

The dictionary holds general words only. The names of the project's parts,
tools, units and actions are technical nouns and verbs, which STE allows and
each project lists for itself. Vale reads them from the vocabulary.

**7. List what the corpus uses.** `scripts/names.sh`, beside this file,
counts the words `STEDictionary.Approved` reports, most frequent first:

```bash
sh ${CLAUDE_SKILL_DIR}/scripts/names.sh docs/manuals
```

```
 uses  word                     the dictionary gives
   41  pressure
   17  valve
    6  utilize                  use
```

`${CLAUDE_SKILL_DIR}` is the directory this file is in; if it reaches you as
literal text, use that path.

**8. Sort the list with the user; do not accept it whole.**

- A name of a thing or an action of the field ("valve", "torque", "reboot")
  goes in the vocabulary, through `vocab`.
- A word with an alternative in the last column is one the dictionary
  replaces. Change the text, unless the project uses the word as a name.
- A general word with no alternative ("various", "typically") is not a
  technical noun. Rewrite the sentence with approved words.

A vocabulary that takes every reported word makes the dictionary check pass
and mean nothing. Show the user the list of names you propose before you
write it.

**9. Report** the styles enabled and on which files, the count by rule
before and after, the entry counts from the import, how many names went into
the vocabulary, which rules were raised to errors, and where the dictionary
files are kept.

## Writing to the rules

When you draft or rewrite text in a file the style covers, the hook reports
what breaks. Write to pass it the first time:

- One instruction in a sentence, as a command: "Remove the cover."
- The condition first: "If the light is on, stop the pump."
- Simple tenses and the active voice. No "has been", no "is turning".
- 20 words at most in a step and 25 in other sentences; six sentences in a
  paragraph.
- A note gives information. An instruction goes in a step.
- A warning or caution starts with the command and then gives the risk.
- Keep every fact, condition and limit of the original. When a shorter
  sentence would lose one, write two sentences.

## Do not

- **Do not say a page complies with ASD-STE100** because Vale reports
  nothing. The package checks what a linter can read; the specification
  also asks for judgment, such as one meaning for each word.
- **Do not commit the word list or the module** to a public repository, or
  paste entries of the dictionary into a rule, a prompt or a commit.
- **Do not switch a rule off to make a page pass.** Rewrite the sentence,
  or tell the user which rule the text cannot meet and why.
- **Do not rewrite text outside the files the style covers.**
