# Using these plugins outside Claude Code

This page is for people who use an AI coding tool other than Claude Code and want the plugins in
this marketplace.

## Short version

1. **Codex and GitHub Copilot CLI read this marketplace directly.** You add the marketplace and
   install a plugin with the tool's own commands. No conversion is needed.
2. **Cursor loads the plugins that Claude Code has installed** on the same machine.
3. **Antigravity imports Claude Code plugins** with one command.
4. **OpenCode reads the skills only.** It has no support for Claude Code plugins.
5. **Hooks behave differently on every tool.** The guards of `aida` are reliable only in Claude
   Code. Read [AIDA guards outside Claude Code](#aida-guards-outside-claude-code) before you rely
   on `aida` in another tool.

## How this page was checked

We ran two of these routes. We wrote the others from each tool's own documentation and did not run
them, because we do not have those tools installed.

| Tool | How we checked | Version we ran, or newest version in the documentation | Checked |
|---|---|---|---|
| Codex | Ran it | codex-cli 0.172.0 | 2026-12-25 |
| Cursor command-line tool (`cursor-agent`) | Ran it, on a machine that also has Claude Code | 2026.11.22 and 2026.12.23 | 2026-12-25 |
| GitHub Copilot CLI | Documentation only | changelog 1.0.129 | 2026-12-25 |
| Antigravity | Documentation only | command-line tool changelog 1.6.4 | 2026-12-25 |
| OpenCode | Documentation only | 2.6.7 | 2026-12-25 |

If you run one of these routes, please [tell us what happened](#tell-us-what-you-find). A report
that a route works is as useful as a report that it fails.

## Install

Each example installs `aida`. Replace it with any plugin name from the
[README](README.md#installation).

### Codex

Ran on 2026-12-25.

```bash
codex plugin marketplace add camoa/claude-skills
codex plugin add aida@camoa-skills
```

`codex plugin list` shows every plugin in the marketplace.

Codex documentation says that you must trust a plugin's hooks before Codex runs them, inside a
Codex session. We did not run that step. Our run used the flag that skips hook trust.

### Cursor

Ran on 2026-12-25, on a machine that also has Claude Code.

- **With Claude Code on the same machine:** there is no install step. `cursor-agent` loads every
  plugin that is installed in Claude Code.
- **For one session:** `cursor-agent --plugin-dir <path to the plugin folder>`.
- **Without Claude Code:** not run. Cursor's documentation is now at
  [docs.grok.com](https://docs.grok.com/build/features/skills-plugins-marketplaces). It says that
  the newer `grok` command-line tool reads Claude Code marketplaces. It says that `/plugins` opens
  the list where you install a plugin. `cursor-agent` has `plugin marketplace add <git URL>`, and
  we found no documented install step after it.
- **The Cursor editor:** it can import a team marketplace from a GitHub repository. The
  [plugin reference](https://docs.grok.com/build/agents-window/reference/plugins) says that the
  repository needs a `.cursor-plugin/marketplace.json` file. This repository does not have one.

### GitHub Copilot CLI

From documentation. Not run.

```bash
copilot plugin marketplace add camoa/claude-skills
copilot plugin install aida@camoa-skills
```

GitHub documents that Copilot CLI reads a `.claude-plugin/marketplace.json` file and plugins in
Claude Code's format.

### Antigravity

From documentation. Not run.

If the plugins are installed in Claude Code on the same machine:

```bash
agy plugin import claude
```

Otherwise, clone this repository and import one plugin folder:

```bash
git clone https://github.com/camoa/claude-skills
agy plugin import ./claude-skills/aida
```

### OpenCode

From documentation. Not run. Skills only.

Clone this repository, then add the path of your clone to the `skills` list in
`~/.config/opencode/opencode.jsonc`:

```jsonc
{ "skills": ["<path to your clone>"] }
```

OpenCode names a skill by its folder. If two plugins have a skill folder with the same name, one
replaces the other. OpenCode may also read other markdown files in the clone as skills.

### Any other tool that reads `SKILL.md`

Each skill here is a folder with a `SKILL.md` file, the form that the open
[agentskills.io](https://agentskills.io/specification) format describes. Some skills add fields
that the specification does not list. Copy a folder from `<plugin>/skills/` into the folder where your tool reads skills. A skill gives
the model knowledge. It does not give you the plugin's commands, agents or hooks.

## What loads on each tool

| Tool | Skills | Agents | Hooks |
|---|---|---|---|
| Codex | Yes, ran | No, ran. Codex offered only its general subagents | Yes, ran with the flag that skips hook trust |
| Cursor | Yes, ran, from Claude Code's install | Yes, ran | Yes, ran. Cursor sends its own tool names |
| Copilot CLI | Documented | Documented | Documented |
| Antigravity | Documented | Not confirmed | Not confirmed |
| OpenCode | Documented | No | No |

We did not check slash commands on any tool.

## AIDA guards outside Claude Code

`aida` promises that some actions are refused: an edit to a frozen test, a write outside the files
a role owns, a destructive git command. Hooks enforce those promises, and the hooks expect Claude
Code's tool names and fields.

**Outside Claude Code, treat `aida` as a set of skills with no reliable enforcement.** The skills
still guide the model, and the model can skip a step that a guard would refuse.

What we know for each tool:

- **Cursor, ran in part.** We ran a test plugin in Cursor. Cursor ran its hooks and accepted a
  refusal. We did not run the guards of `aida` inside Cursor. We read the guard code and gave it
  payloads in Cursor's form. Cursor names its shell tool `Shell`, and the guards wait for `Bash`,
  so the guards ignore every shell command. Some checks on file writes still act, and they can
  refuse a correct write. Nothing tells you this.
- **Codex, ran in part.** Codex sends a shell command in the same form as Claude Code and accepts
  a refusal. It sends a file edit as patch text, which the frozen-test guard does not read. The
  role agents do not load. We did not run the guards of `aida` themselves on Codex.
- **Copilot CLI, documentation only.** GitHub documents Claude Code's event and tool names. It
  documents two ways to refuse a call: exit code 2, or a top-level decision field. The guards
  answer in Claude Code's nested form, and the documentation does not say that Copilot accepts it.
- **Antigravity, documentation only.** Antigravity blocks a call only when a hook answers in
  Antigravity's own form. The guards answer in Claude Code's form.
- **OpenCode.** It runs no Claude Code hooks.

Some other plugins here also have hooks. We did not check those hooks on any other tool.

## Tell us what you find

Please [open an issue](https://github.com/camoa/claude-skills/issues/new/choose) and include:

- the tool and its version
- the commands you ran
- what loaded: skills, agents, commands, hooks
- what failed, with the message

## Sources

Documentation checked 2026-12-25.

- [agentskills.io specification](https://agentskills.io/specification)
- Codex: [hooks](https://learn.chatgpt.com/docs/hooks), [plugins](https://developers.openai.com/plugins/build/plugins)
- Cursor: [skills, plugins and marketplaces](https://docs.grok.com/build/features/skills-plugins-marketplaces), [hooks](https://docs.grok.com/build/agents-window/hooks), [plugin reference](https://docs.grok.com/build/agents-window/reference/plugins)
- Copilot CLI: [finding and installing plugins](https://docs.github.com/en/copilot/how-tos/copilot-cli/customize-copilot/plugins-finding-installing), [plugin reference](https://docs.github.com/en/copilot/reference/copilot-cli-reference/cli-plugin-reference), [hooks reference](https://docs.github.com/en/copilot/reference/hooks-reference)
- Antigravity: [documentation](https://antigravity.google/docs)
- OpenCode: [skills](https://opencode.ai/docs/skills/), [plugins](https://opencode.ai/docs/plugins/)
