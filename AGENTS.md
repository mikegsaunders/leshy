# leshy

A terminal written in Blood: a window, and a server that keeps the shells. How to use it is in `docs/using.md`.

Rules for changing it:

- No code comments. Agents copy what they find, so one excusing a workaround spreads. Names and tests say what the code is for.
- Orange means something wants the person, so nothing else that stays on screen is orange.
- Programs may write the clipboard but never read it, since any machine reached by ssh could ask.
- Another machine is never trusted. It can't choose a command, an ssh option, a file name or an address used
  on the computer with the window without the person agreeing to exactly that.
- Never write screens, history or the environment to disk, as they can hold secrets. Never write to `init.lua`.
- A prepared command never opens over typing, and Enter does nothing until its box has drawn and the whole command
  is visible. What is shown must be what runs. The pane beside never takes the keyboard by itself.
- Default keys must be free on Windows too. Tests never start a real agent.

How it is built:

- `./build.sh --dev` builds quickly, `./build.sh` makes the optimised one. `blood test` runs the unit
  tests. `tests/window.sh` types into real windows on unseen screens, one file in `tests/cases` each,
  and leaves pictures in `target/window`: look at them. Builds, tests and
  lint share a cache, so run them one at a time. `./install.sh` puts leshy and its
  Claude skill where they are used.
- `./release.sh` makes the files of a Linux release in `target/release`, and `tests/get.sh` installs them in clean containers with
  `get.sh`, the script people download. Raise the version in `package.blood` and `commands.blood` first, and publish with
  `gh release create`. The Windows files (`release.ps1`) are made and tried by the GitHub build (`tests/windows/get.ps1`): take them from there. They are an installer
  (`windows/setup.iss`, made by Inno Setup), which moves running programs aside instead of closing them, and the files winget wants (`windows/winget`). `get.sh` always fetches the latest release, so its files keep their names.
- `tests/server.py target/leshy [part of a name]` tries the server without a window, in a home of its own.
- `tests/race.sh target/leshy [another terminal]` measures typing, printing, memory and pictures (`ONLY=pictures` for one part), and `blood bench`
  the terminal alone (`bench.blood`). Measure before and after anything meant to be faster. Rules that must hold
  for any input get a seeded test (`blood test --release --seeds 200 history.blood`).
- After 4 MB without a pause, a window gets glimpses of the screen instead of every byte, then the whole screen and history
  once it is calm (`flood.blood`). Building 50,000 lines twice over is slow because it doesn't fit the processor's cache.
- Quiet sessions pack their history, in the server and the window (`history.blood`).
- leshy is one program with two halves. The server (`server.blood`, started by `door.blood`) holds every
  shell and outlives the window. It works on one thread, except that during a flood a helper reads the next
  batch while this one is taken in (`Server.read_shell`), and always ends before anything else happens. The window only ever talks to a server, here or through
  `leshy pipe` over ssh. Its files are in `$XDG_RUNTIME_DIR/leshy` and `~/.local/state/leshy`, and its
  settings in `~/.config/leshy/init.lua` (keep `docs/using.md` up to date). Shells inside get `LESHY_SOCKET` and `LESHY_SESSION`.
- On Windows the same server holds PowerShell (`windows.blood`, `platform.blood`). It looks
  at its shells every few milliseconds, as Windows can't wait for a terminal and a socket together. A Windows terminal
  can't change hands, so after an update the old server stays only to pass bytes for its shells to the new one, until they end
  (`keep.blood`). Builds of different ages talk that way, so add to its messages, never change one. PowerShell tells its folder with each prompt, marked so that nothing it shows can pretend to.
  Linux calls are marked `@target(os: "linux")`, so `blood build --target x86_64-pc-windows-msvc` finds any that Windows
  reaches from Linux too: it is right when only `d3d12_win.c` fails. `build.ps1` adds the icon and `leshy-start.exe` (`windows/start.cs`), which opens it from the Start menu
  without a console, and `install.ps1` puts them in place. GitHub builds and tests it on Windows only when the
  last commit pushed to `main` says `[windows]` (`tests/windows/window.ps1`).
- `leshy show` reads PNG, JPEG and GIF itself (`pixels.blood`). Only WebP goes through ImageMagick.
  Windows drops pictures that a program prints, so there `show` hands them to the server, which draws them in the pane beside (`keep_painted`).
- Blood has no borderless or see-through ordinary window on Linux. `tools/wgpu-clang` swaps two calls while Blood's `shell_linux.c` is
  compiled, for the ones in `linux/window.c`: one hides the desktop's offer to draw a border, the other makes the surface see-through.
  Only on Wayland. The `wayland` window check fails if a new Blood breaks either.
  Blood also rounds a screen's scale up, so at 150% it thinks the screen is smaller than it is. `linux/screen.c` asks the desktop for the true size.
  It never says when scrolling comes from a touchpad, so `linux/touch.c` listens for that, and `by_finger` (`glide.blood`) moves a page as far
  as Chrome would. The tests can only turn a wheel, as KDE gives made-up input no source.
  Emoji on Linux are drawn by `linux/emoji.c`: Blood hands them over as text in one colour, and `leshy_scene` swaps them for pictures
  painted by cairo, which is opened when leshy starts, so it isn't a library leshy needs. The `emoji` window check wants a colour emoji
  font, on the system or in `target/fonts`.
  It also swaps one call in `wgpu_linux.c`, so the window is cleared to its background colour (`leshy_ground`). Painting that
  as a layer of its own doubled the graphics chip's work, so think twice before drawing anything the size of the window.
- Blood has no middle-click paste or dropped files, so `linux/offers.c` adds both by listening in on its Wayland objects (`leshy_listen`), and
  `windows/window.c` takes dropped files. They become words in `offers.blood`: a path is always quoted, and never run.
- Blood's own search box draws over everything, so leshy never opens it: `find.blood` searches, lights up and scrolls by itself.
- Notifications go through `busctl` (`notice.blood`), one per window, with any words from a program made harmless first.
  The taskbar button is highlighted while a tab waits (`linux/badge.c`), on a connection kept open, as KDE drops the highlight when its sender leaves.
  The `peer` window check has another program select, drop a file and take the notification.
- Wayland doesn't let a window move itself, so `place.blood` hands KDE a short script that does, through `busctl`. The `place` window check
  presses real keys on two unseen screens with `tests/hand.c`. On Windows it is `leshy_put` in `windows/window.c`.
- On Windows `windows/window.c` takes over the window's messages to drop its title bar, and moves and resizes it with the Windows key held.
- A window notes its tabs on other machines in `elsewhere.json` (`elsewhere.blood`), only as a machine, a session and a name, so opening leshy joins
  them again. One window at a time holds that note.
- Pictures travel with the screen they are on and its history (`picture.blood`). Blood writes history as one text, so each is
  put in where the text of the rows from there on begins. At most 32 MB of them and 24 from the history go, newest first.
- A clicked Markdown file opens beside in `leshy read` (`read.blood`, laid out by `page.blood`).
- Web pages beside (`browse.blood`) are `ladybird --headless=terminal` in a passing session, always on the computer
  with the window. One from another machine is asked about first and kept to its site by Ladybird's own blocker
  (`kept_to`). Each runs in a network of its own (`WALL_SCRIPT`, tried by `tests/wall.py`), so its control port is out of
  reach and private networks are cut off. Without `pasta` it falls back to none, so check that it hasn't. What an agent asks of a page goes server, window, then a short-lived `leshy look` (`hands.blood`), which
  reaches Ladybird's DevTools on 127.0.0.1 through a small `bash` process, as leshy has no network. Clicks and typing are
  sent as the terminal would send them. Ladybird takes one connection at a time, so the page's own helper
  (`leshy follow`, for the pointer's shape and where the page has got to) steps aside while an agent looks.
  Ladybird's own bottom line is hidden: `foot.blood` writes three lines in its place. The scripts run in the page are in `scripts.blood`.
- `leshy phone` (`phone.blood`) is for a phone app over ssh, in lines of JSON: phones are updated separately, so add
  fields, never change one. The server's half is `pocket.blood`. A reply is only typed when `prompt.blood` sees
  Claude's prompt empty, and a password only while the command asks for one. Keep both. It can open shells, so
  a key that may run it is as good as a login.
- Words another machine or a file name can influence go to a program as they are, not through a shell. Where a shell is unavoidable, `quoted`
  must hold in fish too, which reads backslashes inside single quotes.
- `leshy send` and `leshy fetch` (`haul.blood`) run `scp`. From the palette that is a session without a tab (`errand.blood`): the window reads
  scp's own line for the bar, and opens the session in a box once it stops at a question. What is fetched lands in a folder of its own first,
  and only the name asked for is moved out of it.
- `android/` is the phone app, with its own key. `./phone.sh` tests it,
  builds it and puts it on a connected phone.
- In the window, `App` (`app.blood`, `hear.blood`) only decides, and queues what should happen as `Todo`s.
  `carry_out` in `main.blood` does them, through `Wires`, which owns every connection.
- A panic in the server ends every shell, so nothing a program prints or a client sends may cause one.
- The server sends a screen as ordinary terminal codes (`whole.blood`), including what a full-screen
  program covers. Handing over to a new build (`carry.blood`) sends the same codes through memory.
- Bars, boxes and the palette are text: they are written on a `Sheet`, then fed to a pane as codes.
- Blood is pre-alpha and breaks old code between releases, so stay on the version in `package.lock`
  until there is a reason to move, and look at the pictures when you do. Its guide for agents is `~/.blood/default/share/skill/SKILL.md`.
- Blood refuses headers for downloaded packages unless they are in a system folder, so `wgpu-native`
  lives in `/usr/local`.
- `ui.terminal` depends on Blood's `http`, which needs network access granted in `package.blood`.
  `main` never provides a network, so leshy cannot use one. Keep it that way: use ssh.
- Only the server answers a program's questions, so the window drops replies made while showing its output.
- Every letter is pinned to its cell. Blood spaces out whole runs otherwise, and long lines drift.
