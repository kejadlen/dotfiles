---
description: Fork this session into a new Rex tab, or a pane (right, left, above, or below)
argument-hint: "[right|left|above|below]"
disable-model-invocation: true
allowed-tools: Bash(rex run:*)
---

Fork this session into Rex. The argument is `$ARGUMENTS`.

Replace `<cwd>` with the primary working directory from your environment, not the shell's current one: `--resume` only finds sessions under the directory they started in.

If the argument is empty, open a new tab:

```sh
rex run -s "$REX_SESSION" -c <cwd> --label shell -- claude --resume ${CLAUDE_SESSION_ID} --fork-session
```

If it is `right`, `left`, `above`, or `below`, open a pane beside this one instead:

```sh
rex run -s "$REX_SESSION" -b "$REX_BLOCK" --split <direction> -c <cwd> --label shell -- claude --resume ${CLAUDE_SESSION_ID} --fork-session
```

Anything else is an error: say the argument must be a direction or nothing, and run nothing. If `REX_BLOCK` is unset, say this session isn't in a Rex pane and run nothing.

Run the one command, then reply in a single line saying where the fork opened, or with rex's error output if it failed.
