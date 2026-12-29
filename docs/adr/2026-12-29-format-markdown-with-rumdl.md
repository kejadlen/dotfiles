# Format Markdown with rumdl

Date: 2026-12-29

## Status

Accepted.

## Context

Nothing linted or formatted Markdown, and unaligned tables are hard to
read in source. The options were rumdl and Prettier.

## Decision

Use rumdl. It's a single binary, so it fits in `bin/` as a DotSlash
file, and it lints as well as formats. Prettier needs Node and only
formats.

`.rumdl.toml` enables only table alignment (MD060).

## Consequences

- `bin/rumdl check .` reports unaligned tables, and `bin/rumdl fmt .`
  fixes them. Nothing runs either one automatically outside the editor.
- Neovim formats Markdown with rumdl only under a directory that has a
  `.rumdl.toml`.
- Other lint rules stay off until someone turns them on.

---

Drafted with Claude Code.
