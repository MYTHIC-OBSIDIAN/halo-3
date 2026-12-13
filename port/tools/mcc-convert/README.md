# mcc-convert (work in progress)

Converts Halo 3 MCC multiplayer maps (the Halo Online remakes `s3d_*.map`) into Xbox 360 Halo 3 cache files that
this port loads, taking every tag the 360 maps already have from them and converting only what is MCC's own
(level geometry, textures, shaders, lighting, sky, ambient sound, the few MCC-only objects).

Status: Icebox (`s3d_turf`) converts end to end (`convert.py`) and is packaged as a DLC folder (`package.py`);
the result passes the port's own tag walk (`swapcheck`) and Vulkan shader translation. Still to do: MCC-only
animation graphs and sounds (dropped for now), the other maps (Diamondback, Reactor and Skybridge first need the
collision BSP change described in `NOTES.md`), and the stock maps' sort orders. `NOTES.md` has the formats,
findings and next steps; `substitutions.json` the MCC-only weapons and vehicles and what replaces them.

The scripts are Python 3 (run with `python3 -I`) and still use the paths of the machine they were written on:
- TagTool's C# definitions (read as text only, never built or run): a clone of
  https://github.com/TheGuardians-CI/TagTool at `/home/claude/ext/TagTool`;
- the 360 maps (`/home/claude/h3maps`), the MCC maps and MCC's `shared.map`;
- `libtexconv.so`: `port/data/texture_convert.cpp` built as a shared library
  (`g++ -O2 -std=c++17 -shared -fPIC -DPORT_MS_ABI= -Iport/data -Iport port/data/texture_convert.cpp`);
- `libgeomswap.so`: `port/data/geometry_swap.cpp` built the same way;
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
| convert.py | Converts an MCC map: `convert.py <MCC map> <output map>` |
| build360.py, geomdef.py, geomconv.py | 360 bitmap and render-geometry resources from MCC's |
| resview.py | Reads and writes structured resources (collision, pathfinding) |
| shaders.py | MCC shaders onto 360 templates, constants re-routed by name |
| sounds.py | Merges sounds taken from other 360 maps into the donor's sound gestalt |
| package.py | The DLC drop-in folder: map, unsigned `.mapinfo` and preview images |
| hs_tables.json, d3dformats.json | Script function/global tables (MCC → 360), 360 texture formats |
| repack.py, rebuild_test.py, roundtrip.py | Checks: a 360 map rebuilt through the writer reads back the same |

Digsite's Playground is a 360 map's scenario with Digsite's objects laid out in it rather than an MCC map:
`MCC_BASE_MAP=salvation MCC_BASE_NAME='digsite\levels\multi\playground\playground' MCC_PLAYGROUND=maps/playground.json
MCC_MAP_ID=806 convert.py farm.map playground.map sidewinder` keeps Epitaph's level and takes the objects that
`maps/playground.json` places (bipeds, weapons, equipment, vehicles, the med kit crate; their floor positions) from
Digsite's Farm, and, with `MCC_TAG_FILES=<Digsite repo>/tags`, from Digsite's editing-kit tag files: `tagfile.py` reads
them (TagTool's Monolithic/SingleTagFile*.cs describe the format) into TagTool's MCC layouts, and `tfconv.py` does what
tool does when it builds a map (texture and vertex buffers, shader postprocess, animation resources, model, biped and
physics runtime data), each checked against MCC's own builds of the same tags in Farm. `MCC_ALPHA_HUD=1` gives the
map's weapons and players Digsite's alpha HUD (its chud definitions; the HUD globals stay retail's).

The Halo Online maps' Forge weapon variants come from ElDewrito's tags: `MCC_HO_TAGS=<tags.dat>
MCC_HO_NAMES=<names.json> MCC_HO_STRINGS=<string_ids.dat> MCC_HO_PAK=<folder>` (the folder `modpack.py` unpacks a mod
package into: its tag cache, names and resources). `hocache.py` reads the tags, the package's over the base's, by
TagTool's HaloOnlineED layouts; `hores.py` reads a pageable resource from the package's LZ4 resource cache, whose models
(`tfconv.ho_geometry`) and textures are built as tag files' are. On the seven Halo Online maps the weapons palette gains
Halo Online's variants of Halo 3's weapons, named as Halo Online names them and marked (the entry's first spare word: the
game's sandbox menu lists them on a Weapon Variants tab after Weapons), each with its base weapon's HUD; the variants'
sounds, effects and models only Halo Online's own files have are the base weapon's. The vehicles palette gains the AA
Wraith and the Anvil Chopper (Halo Online's Chopper under its own tag name) after the Wraith and the Chopper.
`MCC_HO_EFFECTS=1` also takes Halo Online's effect scenery in place of MCC's (off by default: MCC is the reference).
