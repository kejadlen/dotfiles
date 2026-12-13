---
name: theory-building
description: Use when writing or changing code, especially code you didn't write or a change that doesn't fit cleanly — keeps the code an expression of the program's theory, and checks that theory with the user when unsure
---

# Theory building

Peter Naur argued that a program is a theory held by the people who build
it: how the code maps onto the part of the world it handles, why each
part is the way it is, and which changes it can absorb. The text is a
lossy record of that theory. A programmer who lacks the theory can still
make the code do new things, but each change wears it down, because
they patch where someone holding the theory would have reshaped.

An agent arrives without the theory every time, so two habits follow.
Make the code carry as much of the theory as it can, and when you're
unsure what the theory is, check yours against the user's before you
build on it.

## State the theory before changing code

Before a non-trivial change, put the relevant theory into a sentence or
two:

- What part of the world this code models, in the user's terms.
- Why it's shaped this way: the concepts it splits into, and the
  constraint or decision behind each boundary.
- What kind of change it was built to absorb, and what kind it wasn't.

Read the code, the history (`jj log`, commit descriptions), and any
design records to get there. If the sentence comes easily and the code
agrees with it, go ahead.

## When you're unsure, check the theory with the user

You're unsure when any of these hold:

- You can't state the theory, or you can only describe what the code
  does, not why.
- The user's words for the problem don't map to any type, module, or
  function, or they map to two.
- The change needs a special case, a flag, or a parameter that only one
  caller passes.
- The existing code contradicts your theory somewhere.
- You had to invent a name because the domain had none you knew of.

Then restate your theory and ask whether it matches. Use the question
tool, one question at a time, with a "mu" option, and phrase the
theory in the user's vocabulary, not the code's. Ask before writing the
code, not after: a mismatched theory found in review means the code
gets rewritten.

Example: "I read `Ledger` as the record of settled payments only,
with pending ones living in `Cart` until checkout. Refunds would then
be a new kind of ledger entry, not a change to `Cart`. Is that the
model you have?"

The user's answer is theory too. Fold it into the code, and into a
commit description if the code can't carry it.

## Make the code carry the theory

- Name things with the domain's words, the ones the user uses. A name
  the user wouldn't recognize is a gap in the shared theory.
- Make the structure mirror the theory: one concept, one place. If a
  concept is scattered across modules, or one module holds two, the
  code and the theory have drifted.
- Encode invariants in types and constructors instead of comments or
  caller discipline.
- When a change doesn't fit, reshape the code so the new behavior falls
  out of the theory, rather than bolting on a branch. A special case is
  usually a missing concept. If reshaping is a big or uncertain step,
  check the theory with the user first.
- When the theory changes, change the code to match, including names
  and boundaries that are now wrong. Stale names teach the next reader
  the old theory.

## What the code can't carry

Naur held that some of the theory can't be written down at all. The
parts that can, but don't fit in code, go elsewhere: why this shape won
over the alternatives belongs in the commit description, and a
constraint the code can't express gets a one-line comment. See
`working-in-the-open` for routing. If a comment needs a paragraph to
explain the design, the code isn't carrying enough of the theory yet.

## Sources

- [Programming as Theory Building](https://pages.cs.wisc.edu/~remzi/Naur.pdf) (Peter Naur, 1985)
