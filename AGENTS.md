# leshy

felicitty tried again in Blood, to learn the language. felicitty (`~/dev/felicitty`) is the daily
terminal and the reference for how things look and behave: read its `AGENTS.md` for the design rules,
which apply here too, including no code comments. The two never talk to each other: leshy needs nothing
of felicitty's to build, run or be tested, and has its own settings, sockets and commands. What is done
and what is next is on the helical board, project `leshy` (LSH): read a task before starting it, and
keep details there, not here.

- `./build.sh --dev` builds quickly, `./build.sh` makes the optimised one. `blood test` runs the unit
  tests. `tests/window.sh` types into real windows on unseen screens, one file in `tests/cases` each,
  and leaves pictures in `target/window`: look at them. Builds, tests and
  lint share a cache, so run them one at a time. `./install.sh` puts leshy, its short name `lsy` and its
  Claude skill where they are used.
- `tests/server.py target/leshy [part of a name]` tries the server without a window, in a home of its own.
- `tests/race.sh target/leshy [another terminal]` measures typing, printing, memory and pictures, and `blood bench`
  the terminal alone (`bench.blood`). Measure before and after anything meant to be faster. Rules that must hold
  for any input get a seeded test (`blood test --release --seeds 200 history.blood`).
- Quiet sessions pack their history, in the server and the window (`history.blood`).
- leshy is one program with two halves. The server (`server.blood`, started by `door.blood`) holds every
  shell and outlives the window. It works on one thread, except that during a flood a helper reads the next
  batch while this one is taken in (`Server.read_shell`), and always ends before anything else happens. The window only ever talks to a server, here or through
  `leshy pipe` over ssh. Its files are in `$XDG_RUNTIME_DIR/leshy` and `~/.local/state/leshy`, and its
  settings in `~/.config/leshy/init.lua` (keep `docs/using.md` up to date). Shells inside get `LESHY_SOCKET` and `LESHY_SESSION`.
- `windows` is the branch for Windows, where the window opens other machines over ssh and has no shells of its own yet
  (`platform.blood`). GitHub builds and tests it there only when the last commit pushed says `[windows]`, as it costs minutes.
- `leshy show` reads PNG, JPEG and GIF itself (`pixels.blood`). Only WebP goes through ImageMagick.
- Pictures travel with the screen they are on (`picture.blood`), but only the part in view: ones scrolled
  off the top are lost when a tab is reopened.
- A clicked Markdown file opens beside in `leshy read` (`read.blood`, laid out by `page.blood`).
- Web pages beside (`browse.blood`) are `ladybird --headless=terminal` in a passing session, always on the computer
  with the window. One from another machine is asked about first and kept to its site by Ladybird's own blocker
  (`kept_to`). What an agent asks of a page goes server, window, then a short-lived `leshy look` (`hands.blood`), which
  reaches Ladybird's DevTools on 127.0.0.1 through a small `bash` process, as leshy has no network. Clicks and typing are
  sent as the terminal would send them. Ladybird takes one connection at a time, so the page's own helper
  (`leshy follow`, for the pointer's shape and where the page has got to) steps aside while an agent looks.
  Ladybird's own bottom line is hidden: `foot.blood` writes three lines in its place. The scripts run in the page are in `scripts.blood`.
- `leshy phone` (`phone.blood`) is for a phone app over ssh, in lines of JSON the felicitty app also reads: add
  fields, never change one. The server's half is `pocket.blood`. A reply is only typed when `prompt.blood` sees
  Claude's prompt empty, and a password only while the command asks for one. Keep both. It can open shells, so
  a key that may run it is as good as a login.
- `android/` is leshy's own phone app, begun as a copy of felicitty's, with its own key. `./phone.sh` tests it,
  builds it and puts it on a connected phone.
- In the window, `App` (`app.blood`, `hear.blood`) only decides, and queues what should happen as `Todo`s.
  `carry_out` in `main.blood` does them, through `Wires`, which owns every connection.
- A panic in the server ends every shell, so nothing a program prints or a client sends may cause one.
- The server sends a screen as ordinary terminal codes (`whole.blood`), including what a full-screen
  program covers. Handing over to a new build (`carry.blood`) sends the same codes through memory.
- Bars, boxes and the palette are text: they are written on a `Sheet`, then fed to a pane as codes.
- Blood is pre-alpha and breaks old code between releases, so stay on the version in `package.lock`
  until there is a reason to move. Its guide for agents is `~/.blood/default/share/skill/SKILL.md`.
- Blood refuses headers for downloaded packages unless they are in a system folder, so `wgpu-native`
  lives in `/usr/local`.
- `ui.terminal` depends on Blood's `http`, which needs network access granted in `package.blood`.
  `main` never provides a network, so leshy cannot use one. Keep it that way: use ssh.
- Mike works on this as a design engineer. Explain what changes on screen, not the code.
- Wherever felicitty is orange, leshy is red, so the two can be told apart. It means the same thing.
- Only the server answers a program's questions, so the window drops replies made while showing its output.
- Every letter is pinned to its cell. Blood spaces out whole runs otherwise, and long lines drift.
