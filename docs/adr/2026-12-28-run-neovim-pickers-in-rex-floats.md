# Run Neovim pickers through fry in Rex floats

Date: 2026-12-28

## Status

Accepted.

## Context

The Neovim pickers run on fzf.vim, which passes fzf flags that fry
doesn't accept, so moving them to fry means writing them. fry draws
full-screen in a terminal, and something has to host that terminal and
get the pick back to Neovim.

The options were:

- Run fry in a Neovim `:terminal` float, as fzf.vim does. Neovim owns
  the process, so an exit callback reports picks, cancels, and crashes,
  and it works outside Rex.
- Run fry in a Rex float, like the ctrl+t widget and `,z`. Rex owns the
  process, so the float has to report back over Neovim's RPC.
- Stay on fzf.vim, and float fzf in Rex through `,fzf-rex`.

## Decision

Run fry in a Rex float. The picker then floats over the pane at the same
size as every other picker here. RPC lets the float ask the running Neovim
for data as well as send the pick. Pickers move from fzf.vim one at a time.

## Consequences

- Outside Rex, and inside tmux, the pickers stay on fzf.vim.
- fry has no multi-select, so a moved picker can't open several files or
  send several hits to the quickfix list.
- fzf.vim and `,fzf-rex` stay until the last picker has moved.

---

Drafted with Claude Code.
