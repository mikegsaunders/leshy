# leshy

[felicitty](https://github.com/mikegsaunders/felicitty), tried again in
[Blood](https://blood-lang.org). An experiment: its own server keeps your shells
when the window closes, and it can show felicitty's sessions as tabs instead. The keys and `init.lua` are felicitty's.

It needs Blood 0.0.25, clang, lld, the development packages for Wayland, XCB, xkbcommon,
FreeType, HarfBuzz and Fontconfig, and `wgpu-native` v29 in `/usr/local`.

```sh
blood pkg fetch              # once, after cloning
./build.sh
target/leshy                 # the tabs you left, or a new one
target/leshy --help          # everything else it does
target/leshy attach          # every felicitty session, starting at this tab's or the last used
target/leshy attach blog     # only one, by name or number
```
