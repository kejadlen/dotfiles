# Architecture decision records

Each file here records one decision about how the dotfiles work: a
choice between paths that were all valid, with the reasons the chosen
one won. Status quo and constraints that nobody weighed against an
alternative don't get a record.

Name files `YYYY-MM-DD-short-slug.md`, dated the day the decision was
made; records from the same day sort by slug. A record doesn't
change once accepted; a later decision that reverses it gets its own
record and marks the old one superseded.

Each record has these sections:

- Status: accepted, or superseded by a later record.
- Context: the situation and the options on the table.
- Decision: what was chosen, and why.
- Consequences: what follows, good and bad.

## Records

- [2026-12-17: Keep DotSlash for single-binary tools](2026-12-17-keep-dotslash-for-single-binary-tools.md)
- [2026-12-21: Split personal apps into their own profile](2026-12-21-split-personal-apps-into-their-own-profile.md)
- [2026-12-26: List DotSlash releases on the Renovate dashboard](2026-12-26-list-dotslash-releases-on-the-renovate-dashboard.md)
- [2026-12-28: Run Neovim pickers through fry in Rex floats](2026-12-28-run-neovim-pickers-in-rex-floats.md)
- [2026-12-29: Format Markdown with rumdl](2026-12-29-format-markdown-with-rumdl.md)
