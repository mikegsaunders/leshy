# leshy

A terminal for Linux, written in [Blood](https://blood-lang.org). Its own server keeps your shells
when the window closes, and it is made for working beside coding agents: they can offer you a command
to run, open a pane beside the session, and show pictures and web pages there.

It is an experiment in a young language. It has only been used on Fedora, on 64-bit Intel and AMD.
A Windows version has been started on the `windows` branch.

## Install

You need:

- [Blood](https://blood-lang.org) 0.0.25. Newer versions often break older code.
- clang and lld, and the development files for a few libraries. On Fedora:

  ```sh
  sudo dnf install clang lld wayland-devel libxcb-devel libxkbcommon-devel libxkbcommon-x11-devel \
    freetype-devel harfbuzz-devel fontconfig-devel
  ```

- [wgpu-native](https://github.com/gfx-rs/wgpu-native/releases/tag/v29.0.1.1) v29.0.1.1, from
  `wgpu-linux-x86_64-release.zip`: `webgpu.h` and `wgpu.h` go in `/usr/local/include/webgpu`, and
  `libwgpu_native.so` in `/usr/local/lib`. Blood only accepts headers from system folders.
- For the icons, a [Nerd Font](https://www.nerdfonts.com). It looks for CaskaydiaCove unless you
  [choose another](docs/using.md#settings).

Then:

```sh
blood pkg fetch     # once, after cloning
./install.sh
lsy                 # the tabs you left, or a new one
lsy --help
```

`install.sh` puts `leshy` and its short name `lsy` in `~/.local/bin`. If you use Claude Code, it also
adds a skill to `~/.claude/skills/leshy` that tells Claude what it can do inside leshy.

Some things need another program: [Ladybird](https://ladybird.org) for web pages beside a session,
ImageMagick for WebP pictures, and leshy itself in `~/.local/bin` on any machine whose shells should
survive a lost connection. Without it there, leshy uses plain ssh.

Keys, commands and settings are in [docs/using.md](docs/using.md).

## Phone app

`android/` is an Android app that lists your agents and answers them over ssh. `./phone.sh` tests it,
builds it and puts it on a connected phone. It needs Java 21 and the Android SDK.

The app's key can only start `leshy phone`, but that can open shells, so treat it like a login: if you
lose the phone, remove its line from `~/.ssh/authorized_keys` on each machine.

## Security

leshy opens no network connections and listens on none. It reaches other machines by running your
`ssh`, and web pages by running Ladybird. It has not been audited by anyone else.

Please report a security problem privately, with "Report a vulnerability" on the repository's
Security tab.

## Licence

MIT, in [LICENSE](LICENSE). The phone app carries a build of Cascadia Code under the SIL Open Font
License, in [android/OFL.txt](android/OFL.txt).
