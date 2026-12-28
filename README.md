# leshy

[felicitty](https://github.com/mikegsaunders/felicitty), tried again in
[Blood](https://blood-lang.org). An experiment: its own server keeps your shells
when the window closes. The keys are felicitty's, and settings go in `~/.config/leshy/init.lua`.

It needs Blood 0.0.25, clang, lld, the development packages for Wayland, XCB, xkbcommon,
FreeType, HarfBuzz and Fontconfig, and `wgpu-native` v29 in `/usr/local`.

```sh
blood pkg fetch              # once, after cloning
./install.sh                 # builds it, and puts leshy and lsy in ~/.local/bin
lsy                          # the tabs you left, or a new one
lsy --help                   # everything else it does
```
