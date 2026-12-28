# leshy

[felicitty](https://github.com/mikegsaunders/felicitty), tried again in
[Blood](https://blood-lang.org). An experiment: it opens shells of its own, or shows felicitty's
sessions as tabs. The keys and `init.lua` are felicitty's.

It needs Blood 0.0.25, clang, lld, the development packages for Wayland, XCB, xkbcommon,
FreeType, HarfBuzz and Fontconfig, and `wgpu-native` v29 in `/usr/local`.

```sh
blood pkg fetch              # once, after cloning
./build.sh
target/leshy
target/leshy attach          # every felicitty session, starting at this tab's or the last used
target/leshy attach blog     # only one, by name or number
```
