---
name: leshy
description: Put a command in front of the user, ready to run, with `leshy prepare`, or run something in a pane beside the session with `leshy beside`. Show a picture with `leshy show`, or a web page such as a dev server's with `leshy browse`. Only inside the leshy terminal, when $LESHY_SOCKET is set. Use beside for dev servers, logs and long test runs the user would want to watch. Use prepare instead of asking them to copy and paste when a command needs them (sudo, system installs, logins, passwords, approval).
---

These work only when `$LESHY_SOCKET` is set. Without it, give the command in your
reply instead.

```bash
leshy prepare "sudo dnf install zig" --why "Zig is needed to build the project"
```

Opens a box where the user runs or dismisses it.

- One line, in one pair of quotes. It runs in your current directory.
- Prepare only what needs the user, never something you were denied.
- It waits for them: run it in the background or with a long timeout. If that
  times out the box is still open: `leshy prepare --result` says what came of it
  (exit 75: no answer yet), and the same command again goes on waiting.
- It prints the output, then `ran, exit N`. Non-zero isn't always a failure.
- `dismissed` (exit 130) means no: don't ask again.

```bash
leshy beside "npm run dev"
```

Runs it in a pane beside the session and returns at once. For things worth
watching, not for every command.

- `leshy beside --read` prints what it shows and whether it is still running.
- One pane at a time: a new command replaces it. `--close` ends it.
- `leshy beside "leshy read --stay notes.md"` shows a Markdown file laid out, and
  keeps it up to date as the file changes.

```bash
leshy show shot.png --beside
```

Shows a picture in that pane, such as a screenshot you took. It updates when the
file changes.

```bash
leshy browse localhost:3000
```

Shows a web page in that pane, drawn by Ladybird. From another machine the user is
asked first, and localhost means that machine. Then:

- `leshy browse --read` prints its address, text, errors and failed requests.
- `--shot [file]` saves what they see and prints the path. `--shot --wide` loads it
  afresh at desktop width, but not from another machine.
- `--reload`, `--scroll down`, `--click "Save"`, `--type hello --into "Name"`,
  `--press enter` and `--close` do what they say. Each says what it did.
- Don't act on a page that isn't yours to change unless they asked.
- Ladybird is young: check a page that looks wrong in another browser before blaming it.

`leshy open https://example.org` opens a page in the user's own browser, even over
ssh. Do it only when they asked to see it.
