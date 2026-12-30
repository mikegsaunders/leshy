<img src="logo.svg" width="96" alt="">

# leshy

A terminal for Linux, written in [Blood](https://blood-lang.org). Its own server keeps your shells
when the window closes, and it is made for working beside coding agents: they can offer you a command
to run, open a pane beside the session, and show pictures and web pages there.

It is an experiment in a young language. It has only been used on Fedora, on 64-bit Intel and AMD.
The Windows version is new: it has only run on GitHub's Windows machines so far.

## Install

On 64-bit Intel or AMD Linux:

```sh
curl -fsSL https://github.com/mikegsaunders/leshy/releases/latest/download/get.sh | sh
leshy               # the tabs you left, or a new one
leshy --help
```

It puts leshy in `~/.local/bin` and its graphics library in `~/.local/lib/leshy`, without `sudo`, and adds it to
your app menu. If a system library is missing, it stops and names the packages to install. If you use Claude Code, it also adds a skill to
`~/.claude/skills/leshy` that tells Claude what it can do inside leshy. Run it again to update: your shells carry on.
[get.sh](get.sh) is short, if you would like to read it first.

It needs a processor with AVX2 (most since 2013, and every Ryzen) and glibc 2.38 or newer (Fedora 39, Ubuntu 24.04, Debian 13).

For the icons, install a [Nerd Font](https://www.nerdfonts.com). It looks for CaskaydiaCove unless you
[choose another](docs/using.md#settings). Without one, leshy uses plain symbols.
Emoji are in colour when there is a colour emoji font, such as Noto Color Emoji (`google-noto-color-emoji-fonts` on Fedora,
`fonts-noto-color-emoji` on Debian and Ubuntu), and cairo, which most desktops have. On Windows they are in one colour,
and italics need a font that has them, which the one Windows comes with doesn't.

To remove it, run `leshy stop`, which ends its shells, then:

```sh
rm -r ~/.local/bin/leshy ~/.local/lib/leshy ~/.local/share/applications/leshy.desktop \
  ~/.local/share/icons/hicolor/scalable/apps/leshy.svg
```

Your settings stay in `~/.config/leshy`, and the Claude skill in `~/.claude/skills/leshy`.

### Building it

You need:

- [Blood](https://blood-lang.org) 0.0.26. Newer versions often break older code.

  ```sh
  curl -fsSL https://blood-lang.org/install.sh | sh -s -- --version 0.0.26
  export PATH="$HOME/.blood/bin:$PATH"
  ```

- clang and lld, and the development files for a few libraries. On Fedora:

  ```sh
  sudo dnf install git unzip clang lld wayland-devel libxcb-devel libxkbcommon-devel libxkbcommon-x11-devel \
    freetype-devel harfbuzz-devel fontconfig-devel cairo-devel
  ```

- [wgpu-native](https://github.com/gfx-rs/wgpu-native/releases/tag/v29.0.1.1) v29.0.1.1, in `/usr/local`,
  as Blood only accepts headers from system folders:

  ```sh
  curl -LO https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/wgpu-linux-x86_64-release.zip
  unzip wgpu-linux-x86_64-release.zip -d wgpu
  sudo install -Dm 644 -t /usr/local/include/webgpu wgpu/include/webgpu/*.h
  sudo install -Dm 755 -t /usr/local/lib wgpu/lib/libwgpu_native.so
  ```

Then:

```sh
git clone https://github.com/mikegsaunders/leshy
cd leshy
blood pkg fetch     # once
./install.sh
```

Blood says it "cannot verify Clang default config" while building: that is harmless.

### Windows

On 64-bit Intel or AMD Windows, in PowerShell:

```powershell
irm https://github.com/mikegsaunders/leshy/releases/latest/download/get.ps1 | iex
```

[get.ps1](get.ps1) downloads the installer, checks it and runs it. You can also download `leshy-setup-x86_64.exe` from the
[latest release](https://github.com/mikegsaunders/leshy/releases/latest) and open it yourself. It isn't signed, so Windows may warn about it.
It installs leshy for you alone, without administrator rights. To remove it, use Windows' list of installed apps: that ends
every shell leshy holds, and keeps your settings. To build it instead, you need Blood and clang, as above:

```powershell
blood pkg fetch
powershell -ExecutionPolicy Bypass -File install.ps1
```

Either way it goes in `%LOCALAPPDATA%\Programs\leshy`, on your PATH and in the Start menu. Do the same again to update: your shells
carry on. Shells are PowerShell, web pages open in your
browser, and the phone app can't reach a Windows computer yet.

Some things need another program: [Ladybird](https://ladybird.org) for web pages beside a session,
ImageMagick for WebP pictures, and leshy itself in `~/.local/bin` on any machine whose shells should
survive a lost connection. Without it there, leshy uses plain ssh.

Keys, commands and settings are in [docs/using.md](docs/using.md).

## Phone app

`android/` is an Android app that lists your agents and answers them over ssh. `./phone.sh` tests it,
builds it and puts it on a connected phone. It needs Java 21 and the Android SDK. It signs with your
own debug key, so don't hand that build out.

To add a machine, type its login and its password, once. The app shows the machine's key before the
password is sent: check that it matches. New projects are started in `~/dev`.

The app's key can only start `leshy phone`, but that can open shells, so treat it like a login: if you
lose the phone, remove its line from `~/.ssh/authorized_keys` on each machine.

## Security

leshy opens no network connections and listens on none. It reaches other machines by running your
`ssh`, and web pages by running Ladybird. It has not been audited by anyone else.

A web page beside a session runs in a network of its own, so nobody else on the computer can control
it. A page another machine asks for needs your yes, is kept to its own site, and can't reach this
computer or private networks unless its address says so. This needs `pasta` (the `passt` package), `nsenter`,
`unshare` and `ip`, and a system that lets people make user namespaces. Without them pages still open, but other users
of the computer could control an open page, and a site that changes its address between the check and
the load could reach a private network.

Please report a security problem privately, with "Report a vulnerability" on the repository's
Security tab.

## Tests

`blood test` runs the unit tests and `python3 tests/server.py target/leshy` tries the server.
`python3 tests/wall.py` tries what a web page can reach. `tests/window.sh`
opens real windows on an unseen screen, and needs KWin (`kwin_wayland`), Xwayland, xdotool, ImageMagick,
`dbus-run-session`, Python's `dbus` module and Ladybird.

## Licence

MIT, in [LICENSE](LICENSE). The phone app carries CaskaydiaCove Nerd Font, whose licences are in
[android/FONT-LICENCES.txt](android/FONT-LICENCES.txt). The colours are the Spacedust scheme, as collected in
[iTerm2-Color-Schemes](https://github.com/mbadolato/iTerm2-Color-Schemes).
