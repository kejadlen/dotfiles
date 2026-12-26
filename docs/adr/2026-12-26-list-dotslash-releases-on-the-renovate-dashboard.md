# List DotSlash releases on the Renovate dashboard

Date: 2026-12-26

## Status

Accepted.

## Context

[2026-12-17](2026-12-17-keep-dotslash-for-single-binary-tools.md) left DotSlash
updates manual through `rake dotslash:<name>`, so pins drift when nobody
runs it. Renovate now watches the repository through the hosted Mend
app on the GitHub mirror, as it does for boxen, and a regex manager can
find each release tag in a DotSlash file's URLs.

Renovate can bump that tag, but not the blake3 digest and size beside
it, so a branch it writes holds files that fail to fetch. Regenerating
the file takes `rake dotslash:<name>`, and the hosted app doesn't run
commands after an update; `postUpgradeTasks` need a self-hosted
Renovate.

The options were:

- Have Renovate only list new releases on its Dependency Dashboard, and
  run the rake task by hand.
- Let Renovate open the pull request anyway, then check out its branch
  and run the rake task to fix the digests before landing it.
- Self-host Renovate in a Gitea Actions workflow on quire, with
  `postUpgradeTasks` allowed, so it regenerates the files itself.

## Decision

List DotSlash releases on the Dependency Dashboard behind approval, so
Renovate never opens a pull request with broken files. The dashboard
turns drift into a list to act on, and landing stays the one rake task
it already is.

## Consequences

- Nothing about a DotSlash update changes except that the dashboard
  says when one is due.
- Ticking a DotSlash entry on the dashboard opens a pull request with
  stale digests. Don't merge one.
- Self-hosting stays open if the rake step gets tedious, at the cost of
  running and securing Renovate on quire.

---

Drafted with Claude Code.
