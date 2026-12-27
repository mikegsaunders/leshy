# leshy

felicitty tried again in Blood, to learn the language. felicitty (`~/dev/felicitty`) is the daily
terminal and the reference for how things look and behave: read its `AGENTS.md` for the design rules,
which apply here too, including no code comments. The task is TTY-32 on the helical board, project
`felicitty`.

- `./build.sh --dev` builds quickly, `./build.sh` makes the optimised one. `blood test` runs the unit
  tests and `tests/window.sh` types into a real window on an unseen screen.
- Blood is pre-alpha and breaks old code between releases, so stay on the version in `package.lock`
  until there is a reason to move. Its guide for agents is `~/.blood/default/share/skill/SKILL.md`.
- Blood refuses headers for downloaded packages unless they are in a system folder, so `wgpu-native`
  lives in `/usr/local`.
- `ui.terminal` depends on Blood's `http`, which needs network access granted in `package.blood`.
  `main` never provides a network, so leshy cannot use one. Keep it that way: use ssh.
- Mike works on this as a design engineer. Explain what changes on screen, not the code.
- Wherever felicitty is orange, leshy is red, so the two can be told apart. It means the same thing.
