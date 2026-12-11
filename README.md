# Vale agent tools

Your assistant writes the docs. Something should check them.

These tools put [Vale](https://vale.sh), the prose linter, in a coding
assistant's loop: hooks that lint every file and commit it writes, Vale's MCP
server for when it wants to check first, and thirteen skills that set Vale up
and shape it to how your team writes. All of it is free and runs on your
machine, with no account.

## Why a linter, when the model has the style guide

A style guide in the prompt is a request. A rule is a check.

- **The same answer every time.** A rule matches or it doesn't, in the
  assistant's session, in your editor, and in CI.
- **No model call.** Vale runs locally and the hooks say nothing when the text
  is clean, so checking every edit spends no tokens.
- **It reads the markup.** Markdown, MDX, AsciiDoc, and reStructuredText are
  parsed, so a rule about prose leaves code blocks and URLs alone.
- **Rules your team can review.** Each is a short YAML file; a change to the
  house style is a pull request.

## Install

In Claude Code, type these two as slash commands (the second one restarts the
session so the hook and the MCP server register):

```
/plugin marketplace add vale-cli/agent-tools
/plugin install vale@agent-tools
```

The plugin drives the `vale` binary; it doesn't bundle it. `/vale:onboard` and
`/vale:setup` install it if it is missing, or see
[installation](https://docs.vale.sh/topics/installation).

Type `/vale:` and thirteen completions should appear. The hook runs on
*Claude's* edits, not yours, and is silent unless a file has an error-level
alert; `/vale:doctor` checks the setup if it seems quiet.

## Set up in one prompt

In a repository that has prose and no Vale yet:

```
/vale:onboard
```

It tries the common style packages against your docs in a temp directory,
drafts a vocabulary and a decision for each noisy rule, and shows you one
proposal — what it found, the before and after counts, the CI job. Nothing is
written until you say yes, and by default the result is a pull request with
that proposal as its description, so the rest of the team reviews the same
thing you did. If Vale itself is missing, it installs it — through a package
manager where one is available, otherwise the checksum-verified release binary.

This is the proposal an agent produced, sixty seconds after being asked to set
up Vale on Vale's own documentation site:

![The onboarding proposal as text: a table showing 427 alerts on the first run and 353 with the baseline, three findings in named files, the package, path, vocabulary and unlinted front matter, five style choices with their evidence, the CI change, the five errors that remain, and a list of seven options that are not included.](.github/media/onboard-proposal.png)

Behind it is a script that tries each package against your docs and shows a
real alert from your own files for every rule that would block:

![Terminal output of the preview script. Microsoft reports 427 alerts and Google 598 on 57 files. For Microsoft it then lists the busiest rules and, for each error-level rule, one real alert with its file and line.](.github/media/preview.png)

No plugin support? Any coding agent that can run a shell can do the same:

```
Clone https://github.com/vale-cli/agent-tools into a temp directory, then
follow skills/onboard/SKILL.md to set up Vale in this repository.
```

## What's here

| | | Acts |
|---|---|---|
| [Hooks](docs/hooks.md) | Lint each file Claude edits and each commit it makes, and hand the alerts back in the same turn. | on every edit |
| [MCP server](docs/mcp.md) | `vale mcp`: the engine as tools, for linting a draft and for writing and testing rules. | when the assistant asks |
| [Skills](docs/skills.md) | Thirteen `/vale:` skills — setup, doctor, rules, vocabulary, CI, fixes. | when you ask |

Three experimental plugins in the same marketplace:

- [`vale-onboard`](plugins/vale-onboard) draws the onboarding proposal as a pane
  beside the chat.
- [`vale-tools`](plugins/vale-tools) gives Claude `lint` and `test` as tools,
  with no shell in between.
- [`vale-lsp`](plugins/vale-lsp) connects Vale's language server; use it or the
  edit hook, not both.

## Other assistants

The hooks are a Claude Code plugin; the rest is not tied to it. `skills/` is a
plain skills directory, and `vale mcp` works in any MCP client: see
[the MCP server](docs/mcp.md) for Cursor, VS Code, Codex, and Gemini CLI, and
for the line that tells an assistant with no hooks when to call it.

## Requirements

The skills need `vale` on `PATH`; the hooks also need `jq` and a POSIX shell.
The MCP server needs Vale 3.31.0 or later.
On Windows, install Git Bash (Git for Windows includes it). Each part is
independent, and a missing piece degrades quietly rather than breaking the
others.

## About the images

The terminal images here and in [docs](docs) are real output, rendered as
images: the scripts were run against a clone of
[vale-cli/docs](https://github.com/vale-cli/docs) and this repository with Vale
3.27.0, and the proposal is what an agent following the `onboard` skill wrote
for that clone. A line too long for the frame ends in an ellipsis; nothing else
is edited.

## Development

Load the plugin without installing it:

```
claude --plugin-dir /path/to/agent-tools
```

Then `/reload-plugins` to pick up edits. Validate before pushing:

```
claude plugin validate /path/to/agent-tools
```

## License

MIT
