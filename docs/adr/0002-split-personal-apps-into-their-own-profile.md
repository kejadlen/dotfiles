# 0002: Split personal apps into their own profile

Date: 2026-12-21

## Status

Accepted.

## Context

`flake.nix` builds one `profile` package, and every Mac installs it. The
work Mac doesn't need WhatsApp, but the personal Macs do.

The options were:

- Remove WhatsApp from the flake on every machine.
- Pick packages by hostname inside the flake. Flake evaluation is pure,
  so it can't read the hostname without `--impure`.
- Add a second package that only personal Macs install on top of the
  shared profile.

## Decision

Add a Darwin-only `personal` package for apps that only personal Macs
get, and keep `profile` as the set every machine shares. Each machine's
installed `nix profile` entries are the per-host selection, so the flake
stays pure and the work Mac keeps its existing `profile` entry.

## Consequences

- Each personal Mac needs a one-time `rake nix:personal`.
- `rake nix:upgrade` upgrades the `personal` entry wherever one is
  installed.
- Moving an app between the shared and personal sets is a one-line
  change in `flake.nix`.

---

Drafted with Claude Code.
