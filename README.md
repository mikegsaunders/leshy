# leshy

[felicitty](https://github.com/mikegsaunders/felicitty), tried again in
[Blood](https://blood-lang.org). An experiment: one window so far, with a shell of its own or one of
felicitty's.

It needs Blood 0.0.25, clang, lld, the development packages for Wayland, XCB, xkbcommon,
FreeType, HarfBuzz and Fontconfig, and `wgpu-native` v29 in `/usr/local`.

```sh
blood pkg fetch              # once, after cloning
./build.sh
target/leshy
target/leshy attach          # the felicitty session used last, or this tab's
target/leshy attach blog     # one by name or number
```
