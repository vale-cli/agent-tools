# The MCP server

Ask an assistant for a Vale rule and it will write plausible YAML. Whether it
compiles, whether the regex matches anything, whether it fires on text it
should leave alone — it has no way to find out, so you find out later, in CI.

Vale's MCP server gives it the real engine to check against. It is part of
Vale itself, free and MIT-licensed like the rest of it:

```
vale mcp
```

It needs Vale 3.31.0 or later. It runs on your machine, in your project, over
stdio: it reads the `.vale.ini` found from the directory it is started in and
that configuration's `StylesPath`. There is no account and nothing is sent
anywhere. One tool, `sync`, writes files and uses the network, because that is
what `vale sync` does; the rest only read.

## Set it up

In Claude Code, from the project:

```
claude mcp add vale -- vale mcp
```

In any other client, add it as a local server whose working directory is the
project:

```json
{
  "mcpServers": {
    "vale": {
      "command": "vale",
      "args": ["mcp"]
    }
  }
}
```

Run `/mcp` and look for `vale`. Ask the assistant which rules apply to a file
and it should call `list_rules`.

## The tools

For linting what the assistant writes:

| Tool | What it does |
|---|---|
| `lint_text` | Lints text, or a file, with the project's own configuration. |
| `list_rules` | Lists the rules the configuration runs on a file, with their levels. |
| `explain_rule` | Explains the rule an alert names: its message, level, link, file and YAML. |
| `sync` | Runs `vale sync`, installing the packages the configuration names. |

For writing and maintaining rules:

| Tool | What it does |
|---|---|
| `scaffold_rule` | A valid starter rule for a check type, with the path to save it at. |
| `diagnose_rule` | Compiles a rule and reports any error with its position. |
| `test_rule` | Runs a rule over inputs and says which it flagged. |
| `stress_rule` | Builds near misses from the rule's own tokens, for the false positives its examples miss. |
| `diff_rule` | Runs two versions of a rule over your documents and lists the alerts the change adds and removes. |
| `audit_style` | Finds defects in a style that compiling doesn't catch, and what each rule costs to run. |

A tool that takes a rule takes it as YAML (`rule`) or as a file in the project
(`path`). The server never edits a rule: it returns what it found, and the
assistant makes the change with its own tools.

The server is experimental: the tools and their arguments may change.

## The hosted server

The plugin also registers `vale-cms`, the server [Vale CMS](https://vale.sh/cms)
hosts for its subscribers. It needs a Vale CMS Pro or Site subscription and
answers with a 401 naming Vale CMS without one. Nothing else in this plugin
depends on it, and `vale mcp` works without it.

## How the pieces relate

| | Runs where | Needs an account |
|---|---|---|
| **Skills** | the `vale` CLI, in your repository | no |
| **Hook** | the `vale` CLI, on your machine | no |
| **MCP server** | `vale mcp`, on your machine | no |

The hook and most of the skills **consume** styles — they run rules that
already exist and act on the alerts. `tune` and `from-guide` also write rules,
and check them with `vale test`, against cases kept beside the rule. The MCP
server goes further than a pass or fail: diagnosing why a pattern does not
compile, stress-testing for false positives the cases miss, and diffing a
change against a rule already in use.
