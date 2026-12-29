# Errors

Library errors are concrete types deriving `thiserror::Error` and
`miette::Diagnostic`. Binaries return `miette::Result<()>` from `main`.
Everything below is about making the chain that reaches the user read
well, and about keeping call sites free of `map_err` noise.

A rendered error is a chain: the outermost message first, then each
`source()` beneath it. Write every layer so the chain reads as a stack
of "while doing X" lines, each adding something new. miette renders
the example under "Call sites" like this:

```
  × failed to load config at ./app.toml
  ├─▶ invalid TOML
  ╰─▶ TOML parse error at line 1, column 5
```

## Messages

Write `#[error("...")]` as a concise lowercase phrase with no trailing
punctuation (std's [`Error`][std-error] docs, API guideline
[C-GOOD-ERR][c-good-err]). Describe the operation that failed at *this*
layer, with the identifying data it holds: `"failed to read config at
{path}"`, not `"error"` or `"io error"`.

Never interpolate the source. A field marked `#[source]` or `#[from]`,
or named `source`, is already printed by the reporter as the next line
of the chain. Writing `{0}` or `{source}` in the message prints it
twice. std's docs say the wrapped error should be "either returned by
the outer error's `Error::source()`, or rendered by the outer error's
`Display` implementation, but not both."

```rust
// Don't — the io error appears twice in the report.
#[error("failed to read config: {source}")]
ReadConfig { path: Utf8PathBuf, source: io::Error },

// Do
#[error("failed to read config at {path}")]
ReadConfig { path: Utf8PathBuf, source: io::Error },
```

When a variant adds nothing over its source, use `#[error(transparent)]`
instead of a message that restates it. If the inner error is itself a
`Diagnostic`, add `#[diagnostic(transparent)]` too, or its code, help,
and labels are lost.

## Variants

Name variants after the operation that failed, not after the source's
type: `ReadConfig`, `ParseManifest`, `ConnectDb`, not `Io`, `Toml`,
`Sqlx`. A type name tells the reader nothing the source doesn't already
say.

Put identifying data (path, line, id, URL) in struct-variant fields
next to the source. Name the source field `source`, so thiserror picks
it up without an attribute.

Use `#[from]` only when *every* occurrence of that source type in the
error's scope means the same operation. `From` is an implicit claim
that "any `io::Error` here means the config read failed." When the
same source type can come from two operations, the two get separate
variants, and each call site picks one explicitly.

Scope error types to an operation or module, not to the crate. The
type lives next to the function that returns it, not in a crate-wide
`error.rs` ([Modular Errors in Rust][jewson]). A narrow scope keeps
callers from matching variants a function can never return, and it is
what makes `#[from]` safe again. Inside `config::load`, an `io::Error`
can only mean the read failed.

## Call sites

A `map_err` earns its place only when it picks the variant or adds
context. Remove any that does neither:

| Smell                                                               | Fix                                                                                                      |
| ------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| `.map_err(\|e\| X(e.to_string()))`                                  | Keep the typed source: `X { source: e, .. }`. Stringifying cuts the chain and drops any `Diagnostic`.    |
| `.map_err(\|_\| X)`                                                 | Keep the source. For `Option`, use `.ok_or(X)` / `.ok_or_else(\|\| ..)`. Lint: `clippy::map_err_ignore`. |
| `.map_err(Into::into)` or `.map_err(X::from)`                       | Plain `?`, which already calls `From`.                                                                   |
| `.map_err(\|e\| { tracing::error!(..); e })`                        | Log where the error is handled, not everywhere it passes through.                                        |
| `.map_err(\|e\| X(e))`                                              | `.map_err(X)`. A tuple-variant constructor is a function.                                                |
| A `map_err` on every line of a function, all adding the same `path` | Wrap once (below).                                                                                       |
| Wrapping a `fs_err` call only to attach the path                    | Drop it. `fs-err` already names the path and operation.                                                  |

When several steps share the same context, wrap once at the boundary
instead of at each step. Let the inner steps use `?` with `#[from]` on
a kind enum, and attach the context in one place:

```rust
use camino::{Utf8Path, Utf8PathBuf};
use fs_err as fs;
use miette::Diagnostic;

#[derive(Debug, thiserror::Error, Diagnostic)]
#[error("failed to load config at {path}")]
#[diagnostic(code(app::config::load))]
pub struct LoadError {
    path: Utf8PathBuf,
    #[source]
    #[diagnostic_source]
    kind: LoadErrorKind,
}

#[derive(Debug, thiserror::Error, Diagnostic)]
pub enum LoadErrorKind {
    // fs-err's message already says what it was doing and where.
    #[error(transparent)]
    Read(#[from] std::io::Error),

    #[error("invalid TOML")]
    Parse(#[from] toml::de::Error),
}

pub fn load(path: &Utf8Path) -> Result<Config, LoadError> {
    read_and_parse(path).map_err(|kind| LoadError {
        path: path.to_owned(),
        kind,
    })
}

fn read_and_parse(path: &Utf8Path) -> Result<Config, LoadErrorKind> {
    let text = fs::read_to_string(path)?;
    Ok(toml::from_str(&text)?)
}
```

## miette

Libraries return concrete error types, never `miette::Report`. The
[miette docs][miette] say libraries "should always return concrete
types."

`into_diagnostic()` is for errors that *aren't* `Diagnostic`. Calling
it on one "will reduce it to the common denominator of
`std::error::Error`", which loses its code, help, and labels. A
`Diagnostic` goes through plain `?`.

In binaries, add context with `.wrap_err("...")`, or
`.wrap_err_with(|| format!(...))` when the message needs formatting.
The same message rules apply: describe the operation, and don't
interpolate the error being wrapped.

```rust
// Don't — duplicates the cause and flattens it to a string.
.map_err(|e| miette!("failed to bind {addr}: {e}"))?;

// Do
.into_diagnostic()
.wrap_err_with(|| format!("failed to bind {addr}"))?;
```

When an outer error wraps an inner `Diagnostic` and adds its own
message, mark the field `#[diagnostic_source]` alongside `#[source]`.
`#[source]` alone treats the inner error as a plain
`std::error::Error`.

[std-error]: https://doc.rust-lang.org/std/error/trait.Error.html
[c-good-err]: https://rust-lang.github.io/api-guidelines/interoperability.html#c-good-err
[jewson]: https://sabrinajewson.org/blog/errors
[miette]: https://docs.rs/miette/latest/miette/
