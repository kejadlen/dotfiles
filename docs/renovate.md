# Renovate

Renovate watches the dotfiles for newer versions of what they pin. The
hosted Mend Renovate app watches the GitHub mirror,
`kejadlen/dotfiles`, because it can't reach quire.

## What Renovate reads

`renovate.json` turns off every built-in manager except these:

- The nix manager keeps `flake.lock` and `.config/ramekin/flake.lock`
  current with weekly lock file maintenance, titled `nix: update`.
- The git-submodules manager bumps `src/fzf-git.sh` to the head of its
  branch. It skips tpm, which goes away with the tmux config.
- Two regex managers read the release tag from each GitHub and Gitea
  download URL in a `bin/` DotSlash file.

Renovate can't recompute a DotSlash file's digests, so DotSlash updates
never get a pull request on their own. They wait under "Pending
Approval" on the Dependency Dashboard instead. Update one with its
`rake dotslash:<name>` task, or by hand for the files with no task (see
[ADR 2026-12-26](adr/2026-12-26-list-dotslash-releases-on-the-renovate-dashboard.md)).
Don't tick one there: the pull request it opens bumps the tag but keeps
the old digests.

My own tools tag releases `v<yyyy>-<mm>-<dd>[-<hhmm>]+<sha>`, so a
regex orders them by date. Their URLs encode the `+` as `%2B`, which the
regex also accepts.

## Cadence

Renovate opens and adds to branches on Monday mornings, Pacific time.
Branches rebase onto `main` whenever it moves, even outside the
schedule.

## Land an update

GitHub is a push mirror of quire, so a pull request merged on GitHub
would split the two histories. Land the update through quire instead:

1. Fetch the branches: `jj git fetch --remote github`.
2. Move `main` to the branch:
   `jj bookmark set main -r renovate/<branch>@github`.
3. Push to quire, which pushes `main` on to the mirror.
4. For `nix: update`, rebuild the profile: `rake nix:upgrade`.

The branch sits on `main`, so step 2 is a fast-forward, and GitHub
marks the pull request merged.
