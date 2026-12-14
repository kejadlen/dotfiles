---
description: Fork this session into a new Rex tab, a pane (right, left, above, or below), or a float
argument-hint: "[right|left|above|below|float]"
disable-model-invocation: true
allowed-tools: Bash(rex run:*), Bash(rex api call:*)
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

If it is `float`, open a floating layer over this window instead, filling 80% of it:

```sh
rex api call -s "$REX_SESSION" session.new_layer '{"bounds":[0.1,0.1,0.8,0.8],"focus":true,"layout":{"block":{"flavor":"com.superlogical.terminal.shell","label":"shell","options":{"cwd":"<cwd>","command":["claude","--resume","${CLAUDE_SESSION_ID}","--fork-session"]}}}}'
```

Anything else is an error: say the argument must be a direction, `float`, or nothing, and run nothing. If `REX_BLOCK` is unset, say this session isn't in a Rex pane and run nothing.

Run the one command, then reply in a single line saying where the fork opened, or with rex's error output if it failed.
