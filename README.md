# cc-statusline

A two-to-three line status line for Claude Code, in plain bash: model, effort,
directory, git branch, cost (main thread, as Claude Code reports it) and
context usage on line 1; account mode or plan
rate limits on line 2; an optional per-call token sparkline or per-turn stats
line. Its plugin, a Claude Code mod, draws the rows of the agent panel, one per
subagent.
The living design document is `statusline-design.md`; decisions are in
`docs/decisions/`, dated specs and plans in `plans/`.

## Requirements

- bash 3.2 or newer (macOS `/bin/bash` is enough)
- `jq`
- `git` (branch and dirty state on line 1)

## Install

The status line itself needs a clone of this repository: the script, `lib/`
and the justfile are not shipped in the plugin. From the clone:

```sh
just install
```

This symlinks `~/.claude/statusline-command.sh` to `statusline-command.sh` in
this checkout and prints the settings block with your home directory filled
in. Add it to `~/.claude/settings.json`, with the path written out in full
(Claude Code does not expand `~`):

```json
{
  "statusLine": {
    "type": "command",
    "command": "/Users/you/.claude/statusline-command.sh",
    "refreshInterval": 60
  }
}
```

Upgrading from 0.1.1: remove the `subagentStatusLine` block from
`~/.claude/settings.json` (its script is gone; the plugin draws the agent
rows). `just install` deletes the old `~/.claude/subagent-statusline.sh`
link and warns while the block is still there.

`just uninstall` removes the symlink. `just test`, `just lint` and
`just precommit` run the suite and shellcheck.

Installation is a script rather than a plugin because a plugin's `settings`
cannot carry `statusLine`: only the `agent` and `subagentStatusLine` keys take
effect from a plugin. The plugin alone gives only the agent-panel rows and the
Fable weekly limit, which line 1 reads; install it from Claude Code:

```
/plugin marketplace add ddaanet/claude-plugins
/plugin install cc-statusline@ddaanet
```

## Subagent rows

With the plugin installed, each row of the agent panel shows, left to right:

```
▶ 4m12  general-purpose  ❷ Opus ● high  ⛁ 117k ██▃
```

- status: `▶` running and `⏸` waiting (with the running time), `◌` idle,
  `…` pending, `✔` completed, `✘` failed, `■` killed
- the agent type, with its name when it has one
- model and effort, in the same glyphs as line 1
- the agent's current context, coloured and barred like line 1's

No cost is shown. When the row is narrow, the bar goes first, then the labels.
If the row cannot be built, Claude Code keeps its default row.

## Account badge

The account line shows when the `claude-account` switcher from the
`../cc-switch` repository has put Claude Code in API mode: `API` followed by
the scheduled switchback time, `No auto-switchback`, or token usage (today and
7 days, for OpenRouter), or `Auth state inconsistent` when the account state
checks fail. Its state checks are `lib/account-validation.sh`, which lives
here and which the switcher sources. Without the switcher, the mode is `plan`
and nothing extra is shown.

## Configuration

Flag files under `~/.claude/`:

- `statusline-line2` selects the last line: `sparkline` (per API call, the
  default), `stats` (per user turn) or `off` (no last line).
  `echo off > ~/.claude/statusline-line2`.
- `sparkline-always-on` keeps the sparkline visible while the session is idle;
  by default it is hidden. `touch` to enable, `rm` to go back to the default.
  When always-on and idle, the trailing value is the final turn's completed
  duration, dropped once the prompt cache has expired (over an hour idle).
- `statusline-chrome-cols` overrides the number of columns reserved for Claude
  Code's own chrome around the status line.

State (caches, a debug dump of the last payload, a timing log) lives in a
private per-user directory: `$CC_STATUSLINE_STATE_DIR` if set, else
`$XDG_RUNTIME_DIR/cc-statusline`, else `~/.cache/cc-statusline`. It is created
mode 0700; if it is a symlink or not owned by you, the statusline runs uncached
and writes nothing.

## Layout

```
statusline-command.sh        entry point (always exits 0)
hooks/                       the mod: agent-panel rows, Fable weekly limit
lib/                         rendering modules, sourced relative to the script
test-statusline-helpers.sh   assert harness: bash test-statusline-helpers.sh
statusline-design.md         living design doc
docs/decisions/              decision records
plans/                       dated specs and implementation plans
```
