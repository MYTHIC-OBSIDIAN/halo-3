# mcc-convert (work in progress)

Converts Halo 3 MCC multiplayer maps (the Halo Online remakes `s3d_*.map`) into Xbox 360 Halo 3 cache files that
this port loads, taking every tag the 360 maps already have from them and converting only what is MCC's own
(level geometry, textures, shaders, lighting, sky, ambient sound, the few MCC-only objects).

Status: the layout reader, map writer, resource tables and texture conversion work and are checked against the
port's own code (`port/data/cache_swap.cpp`, `port/data/texture_convert.cpp`). Geometry, shaders, the structure
BSP, lighting, sounds, text and the port's acceptance of unsigned maps are still to do. `NOTES.md` has the
formats, findings and next steps; `substitutions.json` the MCC-only weapons and vehicles and what replaces them.

The scripts are Python 3 (run with `python3 -I`) and still use the paths of the machine they were written on:
- TagTool's C# definitions (read as text only, never built or run): a clone of
  https://github.com/TheGuardians-CI/TagTool at `/home/claude/ext/TagTool`;
- the 360 maps (`/home/claude/h3maps`), the MCC maps and MCC's `shared.map`;
- `libtexconv.so`: `port/data/texture_convert.cpp` built as a shared library
  (`g++ -O2 -std=c++17 -shared -fPIC -DPORT_MS_ABI= -Iport/data -Iport port/data/texture_convert.cpp`);
- `swapcheck`: `swapcheck.cpp` + `port/data/cache_swap.cpp`, which walks a map's tag section as the game does.

| Script | Does |
|---|---|
| layout.py | Tag layouts for the 360 and MCC from TagTool's definitions |
| validate.py | Checks the 360 layouts against `port/data/cache_swap_tables.inc` |
| walk_mcc.py | Walks every tag of an MCC map with the MCC layouts |
| caches.py | Reads 360 and MCC maps' tags into neutral trees |
| writer.py, mapfile.py | Lays trees out as 360 tag data; writes a whole 360 map |
| resources.py | Builds the resource tables (zone, play) and the resource section |
| mccres.py | Reads MCC resources (deflate pages, MCC shared.map) |
| texconv.py, bitmap_formats.py | MCC textures to 360 bitmap data, checked by converting back |
| plan.py | Where each tag of a converted map comes from (360 map or MCC) |
| repack.py, rebuild_test.py, roundtrip.py | Checks: a 360 map rebuilt through the writer reads back the same |
