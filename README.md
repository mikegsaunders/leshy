# leshy

A terminal written in [Blood](https://blood-lang.org), begun as an experiment. Its own server
keeps your shells when the window closes. Keys and settings are in [docs/using.md](docs/using.md).

It needs Blood 0.0.25, clang, lld, the development packages for Wayland, XCB, xkbcommon,
FreeType, HarfBuzz and Fontconfig, and `wgpu-native` v29 in `/usr/local`.

```sh
blood pkg fetch              # once, after cloning
./install.sh                 # builds it, and puts leshy and lsy in ~/.local/bin
lsy                          # the tabs you left, or a new one
lsy --help                   # everything else it does
```

The phone app in `android/` carries Cascadia Code, under the SIL Open Font License (`android/OFL.txt`).
