---
name: nvim
description: Use when editing, testing, or debugging the Neovim config in .config/nvim, written in Fennel and compiled by Hotpot, or when managing its plugins with vim.pack - covers syncing Hotpot after editing .fnl files outside Neovim, changes that have no effect or warnings about code already changed, headless verification, and vim.pack add, update, delete, the lockfile, and PackChanged hooks
---

# Neovim config

*This is a self-improving skill. If you used it and it came up short — a missing command, flag, gotcha, or workflow — invoke the `self-improving-skills` skill and follow it before you finish.*

`~/.config/nvim` is this repo's `.config/nvim`, reached through the
`~/.config` symlink. It targets Neovim nightly (0.13 as of December 2026).

| Path                  | Role                                                                                                            |
| --------------------- | --------------------------------------------------------------------------------------------------------------- |
| `init.lua`            | Hand-written bootstrap: installs [Hotpot][hotpot] with `vim.pack.add`, then `require`s it and the `init` module |
| `fnl/init.fnl`        | The main config, which passes `fnl/plugins.fnl` to `vim.pack.add`                                               |
| `fnl/plugins.fnl`     | The `vim.pack` spec list for every plugin but Hotpot                                                            |
| `fnl/*.fnl`           | Modules such as `lsp`, `treesitter`, and `fzf`; `fnl/alphabaster/` is the colorscheme                           |
| `ftplugin/fennel.fnl` | Fennel in a runtime directory, compiled like any module                                                         |
| `nvim-pack-lock.json` | The vim.pack lockfile, committed                                                                                |

For plugin work (adding, updating, removing, pinning, hooks), read
[references/pack.md](references/pack.md).

[hotpot]: https://github.com/rktjmp/hotpot.nvim

## Neovim runs the Hotpot cache, not the source

Hotpot v2 compiles ahead of time, when a `.fnl` file is saved *inside
Neovim*. Neovim never reads the `.fnl` file. It loads the compiled Lua from:

```
~/.local/share/nvim/site/pack/hotpot/opt/hotpot-config-cache/
```

The cache mirrors the source tree: `fnl/init.fnl` becomes `lua/init.lua`,
and `ftplugin/fennel.fnl` becomes `ftplugin/fennel.lua`. An edit made with
the Edit or Write tool, `jj restore`, a rebase, or a pull changes the source
only. Until the next sync, every Neovim session keeps running the old code.
That is why a fixed deprecation can still warn, and why a removed
`vim.pack.add` entry can keep a plugin active.

## Sync after every edit

After changing any `.fnl` file from outside Neovim, sync:

```bash
nvim --headless -c "Hotpot sync context=$HOME/.config/nvim" -c 'qa!'
```

- Pass `context=` as an absolute path: Hotpot doesn't expand `~`, and
  `context=~/.config/nvim` fails with `does not exist`. Without it, Hotpot looks for a context starting from the
  current working directory, and from anywhere outside the config it fails
  with `Unable to find nearest context to '<cwd>': no .hotpot.fnl in tree`.
  The config has no `.hotpot.fnl`; Hotpot uses its defaults there.
- `Synced <path>` means it worked. Add `verbose` to see the duration.
- The command exits 0 even when compilation fails, so read the output, not
  the exit code. A failure prints `Compile error:` with the file, line, and
  column, then `Some files had compilation errors!`.
- A failed sync writes nothing at all: one broken file blocks every other
  file in the context. Fix it and sync again.
- Add `force` to recompile files whose Lua already looks up to date.

Sync compiles every changed file in the tree, including uncommitted work by
the user or another agent. Say so when other `.fnl` files have pending
changes in `jj st`.

## Verify against the cache

Check the compiled output, not the source:

```bash
grep -n 'some_call' ~/.local/share/nvim/site/pack/hotpot/opt/hotpot-config-cache/lua/init.lua
```

To exercise the config, run a headless session that does the thing, then
read stderr for errors and deprecation warnings:

```bash
nvim --headless -c 'call setline(1, "abc")' -c 'normal! yy' -c 'qa!'
```

To read the bundled docs for the installed version, find the runtime with
`nvim --headless --clean +'lua io.write(vim.env.VIMRUNTIME)' +q` and grep
`$VIMRUNTIME/doc/` (`news.txt`, `lua.txt`, `pack.txt`).

## Hotpot gotchas

- Never create `.config/nvim/init.fnl`. Hotpot always compiles it to
  `.config/nvim/init.lua`, overwriting the bootstrap that installs Hotpot
  itself. The main config is `fnl/init.fnl`, which compiles into the cache.
- Macro files (anything loaded with `import-macros`) must use the `.fnlm`
  extension. Regular modules stay `.fnl`.
- Undefined globals are compile errors (`unknown identifier`). Reference real
  globals through `_G` or bind them locally.
- Any directory other than the config needs a trusted `.hotpot.fnl`, with at
  least `{:schema :hotpot/2 :target :colocate}`. Headless, an untrusted one
  fails with `Unable to continue with untrusted file`. To trust it
  non-interactively, open it and run `:trust`:
  `nvim --headless -c 'edit <dir>/.hotpot.fnl' -c trust -c 'qa!'`.
  `:trust ++remove <file>` undoes it.
- `:Hotpot locate <file.fnl>` prints a source file's compiled counterpart.
  `:checkhealth hotpot` shows each context's destination directory.
- Hotpot's own docs are at
  `~/.local/share/nvim/site/pack/core/opt/hotpot.nvim/README.md`.
