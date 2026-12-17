# Agent Guide

## Repository Overview

This is a macOS dotfiles repo managed with [jj](https://martinvonz.github.io/jj/) (not git). The repo lives at `~/.dotfiles` (synced via Syncthing to `~/sync/dotfiles`). Config files are symlinked into `$HOME` by [frork](https://git.kejadlen.dev/alpha/flork), a Fennel-based config management tool — see `frork/` for the manifests (especially `_dotfiles.fnl` for the symlink declarations).

Key directories:

- `.config/` — app configs (omniwm, ghostty, nvim, jj, etc.)
- `.hammerspoon/` — Hammerspoon config in Fennel (`.fnl` files compiled to Lua)
- `ai/claude/` — Claude Code config: `CLAUDE.md`, `rules/`, settings, and hooks (symlinked in as `~/.claude`)
- `ai/pi/` — pi agent settings and extensions (symlinked in as `~/.pi/agent`)
- `ai/skills/` — skills, shared by both agents
- `ai/_AGENTS.md` — global agent conventions shared by both agents (symlinked in as `~/.pi/agent/AGENTS.md`; `ai/claude/CLAUDE.md` imports it)
- `.ssh/` — SSH config
- `.zsh/` — Zsh config
- `src/` — git submodules (fzf-git, tpm)
- `Brewfile` — Homebrew dependencies

## Version Control

Main bookmark: `main`. Don't commit directly to `main` — work on the `@` change or create new ones.

`ai/_AGENTS.md` owns the jj rules; reach for the `jj` skill before free-handing commands. Its commit-granularity rules are looser here — there's nothing to build and no test suite to bisect, so related config changes can share a commit rather than being split into one logical unit each. Still split changes that have nothing to do with each other.

## Task Tracking

Tasks are tagged `project:dotfiles`, managed with the `ranger` CLI (see the `ranger` skill):

```bash
ranger --default-filter project:dotfiles task list
ranger --default-filter project:dotfiles task create --state ready --description "..." "Title"
ranger comment add <key> "Comment body"
```

Pass `--default-filter` rather than `--filter` when creating. If `RANGER_DEFAULT_FILTER` holds a `state:` term such as `-state:done`, `--filter` only narrows it, and ranger rejects `--state` alongside that term.

## Conventions

- **Hammerspoon**: Config is written in Fennel, not Lua. `init.lua` bootstraps Fennel; all logic lives in `.fnl` files.
- **Shell**: Zsh with [zsh4humans](https://github.com/romkatv/zsh4humans) (z4h). Main config in `.zshrc`, additional sourced files in `.config/zsh/`.
- **No secrets in repo**: API keys are managed via 1Password / `op` CLI, not committed. `.envrc` is a local-only file (not tracked) and should never be committed.
- **Submodules**: Use shallow clones with `--depth 1` when adding submodules.

## Decisions

When a discussion settles on one path among other valid options, record it as an ADR in `docs/adr/` (see its README for the format). Status quo and constraints nobody weighed against an alternative don't need one.

## Skills

Skills live in `ai/skills/<name>/SKILL.md`. See the `skill-notes` skill for authoring conventions.

Pi loads these via `ai/pi/settings.json`, which points to `~/.dotfiles/ai/skills`. Claude reaches them through `ai/claude/skills` (a symlink to `../skills`), so both agents read the same files — only ever edit `ai/skills/`.

A skill can declare behavioral evals in `ai/skills/<name>/evals.yml` — prompts that should (and should not) load it, plus tasks with expectations to grade once it is loaded. Run them with `/skill-eval run <name>`; see `ai/pi/extensions/skill-eval/README.md`.

## Pi Packages

Pi manages plugins natively via `pi install` / `pi remove` / `pi update` / `pi list`. Global packages are declared in `~/.pi/agent/settings.json` under `packages`. Project-scoped packages use `.pi/settings.json` with the `-l` flag.

Use the object form with `skills` filters to load specific plugins from multi-plugin repos.
