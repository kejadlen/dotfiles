# 0001: Keep DotSlash for single-binary tools

Date: 2026-12-17

## Status

Accepted. Supersedes the part of [the nix migration plan][plan] that
moves DotSlash tools into the nix package profile.

[plan]: ../nix-migration.md

## Context

`flake.nix` builds a package profile with `buildEnv`, and the Mac
installs it with `nix profile`. The migration plan proposed moving every
`bin/` tool that nixpkgs packages into that profile, so one lockfile
would cover both the Mac and Linux.

Of the third-party tools in `bin/`, 22 are in nixpkgs. Two aren't:
nixpkgs has no `prime-agent`, and its `cq` is markus-wa's tool rather
than technicalpickles'. The tools built from my own repos (frork,
jeans, ramekin, ranger, viri, and the zoekt fork) ship as GitHub
releases with DotSlash files.

A dry run of the 22 tools against nixpkgs-unstable showed that every
store path comes from cache.nixos.org, so nothing compiles locally. The
download is 413.7 MiB, and 2.3 GiB once unpacked. nixpkgs-unstable was
also ahead of several DotSlash pins: jj 0.48.0 against 0.47.1, gh
2.108.0 against 2.105.0, and zizmor 1.33.1 against 1.32.0.

The options were:

- Move the 22 tools into the profile and keep DotSlash for the rest.
- Make my own tools flake inputs too, either compiling on each machine
  or pushing builds to a binary cache, and drop their release
  pipelines.
- Keep DotSlash for every single-binary tool in `bin/`.

## Decision

Keep DotSlash for every single-binary tool in `bin/`, including the
ones nixpkgs packages. The nix profile holds tools with dependency
trees, GUI apps, and `dotslash` itself.

DotSlash files are legible: each one names its tool's version, download
URL, and digest, and a bump shows up as a readable diff. They also pin
per tool, so one tool can move or hold without moving all of nixpkgs.

## Consequences

- My own tools keep their GitHub release and DotSlash publishing jobs,
  since `bin/` consumes them.
- Updates stay manual through `rake dotslash:<name>`, so pins drift
  when nobody runs it.
- Linux machines need Linux entries in each DotSlash file. 21 of the 33
  files have a `linux-x86_64` entry today.
- A new DotSlash file reaches every machine through Syncthing and takes
  effect on its next run, with no profile upgrade step.

---

Drafted with Claude Code.
