# Using camoa-skills with Cursor

An earlier version of this page told you to convert each plugin into a `.cursor/` folder. That is
no longer needed. Cursor's command-line tool, `cursor-agent`, loads plugins in Claude Code's format.

Checked 2026-12-25 on `cursor-agent` 2026.11.22 and 2026.12.23, on a machine that also has Claude
Code.

- **With Claude Code on the same machine:** there is no install step. Cursor loads every plugin
  that is installed in Claude Code, with its skills and agents, and it runs the plugin's hooks.
- **For one session:** `cursor-agent --plugin-dir <path to the plugin folder>`.
- **Without Claude Code:** see [PORTABILITY.md](PORTABILITY.md#cursor). We did not run that route.

## What is different in Cursor

- Cursor sends its own tool names to a hook. The shell tool is `Shell`, not `Bash`.
- The guards of `aida` wait for `Bash`, so they ignore every shell command in Cursor. Some checks
  on file writes still act. See
  [AIDA guards outside Claude Code](PORTABILITY.md#aida-guards-outside-claude-code).
- Cursor's documentation now lives at [docs.grok.com](https://docs.grok.com/build/features/skills-plugins-marketplaces).

If you use these plugins in Cursor, please
[tell us what you find](PORTABILITY.md#tell-us-what-you-find).
