# Architecture decision records

Each file here records one decision about how the dotfiles work: a
choice between paths that were all valid, with the reasons the chosen
one won. Status quo and constraints that nobody weighed against an
alternative don't get a record.

Name files `NNNN-short-slug.md`, numbered in order. A record doesn't
change once accepted; a later decision that reverses it gets its own
record and marks the old one superseded.

Each record has these sections:

- Status: accepted, or superseded by a later record.
- Context: the situation and the options on the table.
- Decision: what was chosen, and why.
- Consequences: what follows, good and bad.

## Records

- [0001: Keep DotSlash for single-binary tools](0001-keep-dotslash-for-single-binary-tools.md)
- [0002: Split personal apps into their own profile](0002-split-personal-apps-into-their-own-profile.md)
- [0003: List DotSlash releases on the Renovate dashboard](0003-list-dotslash-releases-on-the-renovate-dashboard.md)
