# Moving the dotfiles to nix

This note tracks moving package installs to nix, so the dotfiles work on
Linux hosts as well as the Mac. frork keeps creating the symlinks on
every machine, with or without nix. The note covers how the layers
split, what's done, what's left, and the reasoning that still shapes
the remaining work. It doesn't cover the Ansible playbooks in `meta/`
or the ramekin container image.

## How the layers split

The following table lists what sets up each layer of a machine:

| Layer                           | Tool                                                                                                             |
| ------------------------------- | ---------------------------------------------------------------------------------------------------------------- |
| CLI tools with dependency trees | The nix package profile in `flake.nix`                                                                           |
| Single-binary CLI tools         | DotSlash files in `bin/` ([ADR 2026-12-17][adr-dotslash])                                                        |
| GUI apps                        | The nix profile for the chat apps, Zoom, and OmniWM; Homebrew casks, `Brewfile.personal`, and `mas` for the rest |
| Symlinks                        | `frork/_dotfiles.fnl`, mostly whole directories (`~/.config`, `~/.claude`, `~/.hammerspoon`)                     |
| macOS state                     | `frork/_defaults.fnl`, dockutil, `scutil` hostname, `chsh`                                                       |
| One-off commands                | frork: `bat cache`, the sketchybar restart                                                                       |
| Editor and shell plugins        | vim.pack (with a lockfile), tpm, and zsh4humans                                                                  |

[adr-dotslash]: adr/2026-12-17-keep-dotslash-for-single-binary-tools.md

## Where things stand

As of 2026-12-17:

- `flake.nix` builds a `buildEnv` profile for aarch64-darwin,
  aarch64-linux, and x86_64-linux. The Mac installs it with
  `nix profile`, through `rake nix:install`, `nix:upgrade`, and
  `nix:update`. imperishable-night installs it for `alpha`.
- bash and nix-direnv come from the profile instead of hand installs.
- neovim comes from [neovim-nightly-overlay][nno] instead of a Homebrew
  HEAD build.
- frork has Linux builds, and `frork/main.fnl` loads `_macos` only on
  darwin.
- 21 of the 33 DotSlash files in `bin/` have Linux entries.
- The flake's devShell gives ramekin sessions on Linux the tools the Mac
  has elsewhere: Lua, Fennel, mergiraf, shellcheck, and rex.

[nno]: https://github.com/nix-community/neovim-nightly-overlay

The profile uses `buildEnv` with `nix profile` rather than home-manager,
flakey-profile, `nix-env --set`, or nix-darwin system packages. That
choice kept the existing `nix profile` format (`nix-env` refuses
manifest version 3) and needs no extra tool. A stray
`nix profile add` can still leave an element outside the flake.

## Remaining work

1. Finish frork's links-only entrypoint. `frork/main.fnl` still runs
   `dscl` and `chsh`, `bat cache --build`, and the sketchybar restart on
   every platform.
2. Add Linux entries to the 12 Mac-only DotSlash files: bat, difft,
   efm-langserver, fd, git-lfs, hyperfine, rg, tea, yamlfmt, zoekt,
   zoekt-git-index, and zoekt-index.
3. Move the `DIRENV_BASH` export into tracked config, set only on macOS.
   It lives in `.config/zsh/local.zsh`, which isn't tracked, so another
   Mac would run nix-direnv under the system bash 3.2. nix-direnv needs
   bash 4 or later.
4. Decide which of the Brewfile's 25 formulae move to the profile.
   Portable ones such as ffmpeg, restic, and the language servers could;
   sketchybar and dockutil are Mac-only. universal-ctags builds from
   HEAD for a reason nobody remembers, so a nixpkgs release is probably
   fine.
5. Hook frork into the profile switch, so one command applies both.
6. Update `bootstrap.sh` to install nix where possible and run the same
   switch. Today it installs Homebrew and DotSlash, then runs frork.
7. Optionally, add nix-darwin.

## Why frork keeps the links

The config directories must stay live. Syncthing edits them, agents
write into `~/.claude` constantly, and changes take effect without a
rebuild. home-manager's default `home.file` copies files into the
read-only nix store, which breaks all three.

home-manager's escape hatch, `config.lib.file.mkOutOfStoreSymlink`,
links through the store to a path in the repo. It needs an absolute
string such as `"/Users/alpha/.dotfiles/.config"`; under flakes, a path
literal resolves to the flake's store copy, so edits wait for a rebuild.
frork already makes plain links and runs without nix, so it keeps that
job. jade's [post on dotfiles without nix][jade] makes the same case: a
symlink script for config, and nix for packages and user services.

[jade]: https://jade.fyi/blog/use-nix-less/

On Linux, the `~/.config` link also brings along Mac-only directories
like `omniwm` and `sketchybar`. Nothing reads them there, so they
aren't worth splitting out.

## Machines without nix

Nix needs root once, to create `/nix`. Where that's not possible, such
as locked-down servers or container images, frork and DotSlash cover the
machine:

- frork creates the same links.
- `bin/` provides the single-binary tools, once each DotSlash file has
  Linux entries.
- zsh, tmux, neovim, and other tools with a dependency tree come from
  the distro, at whatever versions it ships.

Rootless nix exists but doesn't help much. [nix-portable][np] fakes
`/nix` with user namespaces or proot and is slow. A store outside `/nix`
misses the binary cache, because store paths include the prefix, so
everything builds from source.

[np]: https://github.com/DavHau/nix-portable

The ramekin image already installs tools with DotSlash and apt. If it
needs more of `bin/`, the same Linux entries cover it.

## nix-darwin on the Mac

nix-darwin could take over the Mac-specific parts of frork. This is
optional, since frork handles them today:

- `system.defaults` covers nearly all of `_defaults.fnl`, such as
  `dock.autohide`, `dock.orientation`, `NSGlobalDomain.KeyRepeat`, and
  `spaces.spans-displays`
- `system.defaults.CustomUserPreferences` covers the rest, such as
  MailMate and the Safari debug menu, including the dictionary and
  array values that frork's `defaults` type doesn't support
- `networking.computerName` and `networking.localHostName` replace the
  `scutil` calls in `_local.fnl`
- `fonts.packages` with `nerd-fonts.sauce-code-pro` and friends replaces
  the font casks
- The `homebrew` module generates a Brewfile from nix and runs
  `brew bundle` on activation

Homebrew doesn't go away; casks and `mas` apps still come from it, and
activation still pays the `brew bundle` cost that `_macos.fnl` complains
about. Start with `homebrew.onActivation.cleanup = "none"`, then switch
to `"zap"` once the nix lists match what's installed.

Because nix came from the upstream installer, nix-darwin should manage
nix itself (`nix.enable = true`) and takes over `/etc/nix/nix.conf`.
nix-darwin runs activation as root, so frork must not run from it; the
links would land in root's home directory.

Some steps don't map onto nix-darwin and would stay in frork:

- `chsh` to `/bin/sh`, since nix-darwin only manages shells for users
  listed in `users.knownUsers`
- The Firefox `chrome` link, since profile directories are found by
  glob
- `bat cache --build`
- The dockutil setup, unless `system.defaults.dock.persistent-others`
  can express the Downloads stack

Hammerspoon's fennel currently comes from luarocks, built against
Homebrew's `lua@5.4`. nix could provide `lua54Packages.fennel` instead,
but `.hammerspoon/init.lua` would then need a nix store path on
`package.path`.

## Risks

Nix flakes in a git repo only see files that are in the git index. In a
colocated jj repo, new files in `@` are missing from the index, so
evaluating fails with "path is not tracked by Git" until the file is
committed. The `path:` flake URL skips the git check, but it
copies the whole directory into the store, including untracked and
ignored paths like `ai/claude/projects` and `.direnv`.

Every package change costs a full evaluation and switch. Config edits
don't, since frork's links point straight at the repo.

## Open questions

- Which Linux hosts beyond imperishable-night: a desktop, servers (the
  `meta/` playbooks cover `ramble-hard` and a Pi), development VMs, or
  containers?
- NixOS or another distro? On NixOS, packages would likely move into the
  system configuration; frork's links stay the same.
- Which architectures? A Pi needs `aarch64-linux`, which the flake
  already builds.

---

Drafted with Claude Code.
