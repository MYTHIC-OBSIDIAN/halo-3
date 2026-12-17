# MCC → Xbox 360 Halo 3 map converter: findings

## Tools (all Python, run with `python3 -I`)
- `tt/layout.py`: TagTool C# definitions (/home/claude/ext/TagTool, a git clone, read as TEXT only — building/running
  TagTool was refused by the permission classifier) → per-platform layouts. `layouts('Original')` (360) /
  `layouts('MCC')`. Struct keys are TagTool full class names, identical on both platforms, fields by name.
- `tt/validate.py`: 360 layouts vs the port's port/data/cache_swap_tables.inc: 991 structures match. Mismatches:
  phmo root (TagTool 0x1a0, table 0x198), eqip InvincibilityBlock (0x2c vs 0x3c), zone (table has 8 blocks where
  TagTool has 96 bytes padding at +0x170; PredictionMoleculeKey 0x18 vs 0xc). Trust the table there.
- `tt/walk_mcc.py`: MCC layouts walk every tag of s3d_avalanche cleanly except matg InterfaceTags, mulg runtime,
  eqip, zone prediction keys (all taken from 360 maps anyway / rebuilt).
- `conv/caches.py`: `Cache(path)` reads 360 or MCC maps; `read_tag(i)` → neutral tree; `index[(group,name)]`.
- `conv/writer.py`: `TagHeap` lays trees out as 360 BE tag data. `conv/roundtrip.py`: 10,100/10,100 sidewinder tags
  round-trip (1 differs, NaN).

## Formats
- MCC: v13 LE; masks 0x4cc; sections 0x4dc (addr,size) debug/resource/tags/locale; file = addr+mask. Tag base u64
  0x2e0, tags header u64 0x2e8. Instance/block/data addresses are <<2. String ids: sets
  [0xD24,0x499,0xB13,0xBA5,0xBFB,0xC0B,0xC57,0xC90,0xCA4,0xCB1], min 0x499, index bits 19, set bits 6.
- 360: v11 BE; header 0x3000; section_address_to_offsets 0x46c, sections 0x47c; file = addr + offset.
  sidewinder: header | debug (sid idx, sid buf, tag name buf, tag name idx; 0x1000 aligned) | resource (pages) |
  tags | locale. String ids: sets [0xC11,0x4B7,0xA7D,0xB0F,0xBAF,0xB63,0xBBF,0xBF0,0xC04], min 0x4B7, 16/8 bits.
- Tag memory: tag_memory_base + total_tags_size must equal 0xBFC00000 (g_cache_tag_memory_end). 6 ranges:
  0 play, 1 tags header+groups/instances+zone+ugh!+snd!, 2 matg, 3 phmo/weap/eqip, 4 empty (0x390000), 5 rest.
  Hash sections: 1 = ranges 0..2, 2 = ranges 3..5. Salt of tag datums 0xE175+index.
- Global tags (tags header): draw, play, ugh!, zone, scnr, matg. interop fixups: 0 (interops only in resources).
- Maps are RSA-signed (cache_file_header_verify_signature + scenario_tags_load section hashes, key from xex "00");
  converted maps need a port override that skips this for marked maps.
- Resource pages: both 360 and MCC use raw deflate (zlib wbits -15), codec GUID 7eda2ab4-80cf-4905-...
  Page XboxFlags bit0/bit5 = validate hash (salted SHA with xex "00" section salt). Leave clear → no check.
  play: CodecDefinitions, SharedFiles (mainmenu.map, shared.map on 360; english/mainmenu/shared on MCC),
  Pages (SharedCacheIndex -1 local), SubpageTables, Sections (segments: page index + offset).
  zone: ResourceDefinitions (types), InteropDefinitions, TagResources (parent tag, type, definition data
  offset/length in DefinitionData, fixups, interop locations, segment index), zone manifests with resource bit
  vectors and per-tag ActiveResourceOwners bit vectors.
- Text: unic OffsetCounts[lang] = (start,count) into matg LanguagePacks string tables in the locale section
  (index table: sid + offset; data); hashes are unsalted SHA-1 (text_group verify).
- DLC: drop-in folder <data>/dlc/<name>/ with <map>.map, <map>.mapinfo (blf), images *.blf (see extract-odst-dlc).
- Shader pack: launcher runs shaderpack --xenos --all over disc maps and --dlc-dir; converted maps must carry
  360 rmt2/pixl/vtsh (taken from 360 maps) so their microcode gets translated.

## Content decisions (with the user)
- substitutions.json: ODST pistol→magnum, silenced SMG→SMG, red plasma rifle→plasma rifle, DMR→BR,
  pelican rocket pods→missile pod, snow gauss hog→gauss hog, sky_bridge hornet_lite→DLC hornet_lite.
  Kept (360 has them): behemoth (Sandtrap Elephant), snow ghost/mongoose/scorpion/warthog (Avalanche),
  spike grenade (claymore_grenade), Prowler (mauler), excavator, missile pod, golf club, hornet lite.
- Order: Diamondback (avalanche), Icebox (turf), Reactor, Edge, then Lockout, Waterfall, Skybridge.
- Shaders: MCC shader template = 360 categories + 3 appended (halogram +2); map to exact/near 360 template
  (tmap.py / levelshaders.py); postprocess parameters must be re-routed by name to the 360 template.

## Progress (2026-12-01)
- `conv/mapfile.py` MapWriter: writes a full 360 map (header from donor, debug/resource/tag/locale sections, ranges,
  tags header/groups/instances/global tags, MARKER in signature[0x36c]). Header offsets: name 0x18c,
  scenario_path 0x1b0, digest 0x330..0x36c, signature 0x36c..0x46c.
- `conv/repack.py`: sidewinder → repack: all tags + pages identical (read back).
- `conv/resources.py` ResourceBuilder: copy 360 resources (definition data, sections, pages, subpages, shared files
  by path) + `add_resource/add_page/add_section` for converted ones; rebuilds manifests/usage.
  `conv/rebuild_test.py`: 4804/4804 resources identical.
- `swapcheck/swapcheck <map>`: the port's own port/data/cache_swap.cpp walks the tag section (as the game does on
  load): 0 bounds errors on repack/rebuild.
- 360 pages: codec -1 = stored (uncompressed), 0 = raw deflate. XboxFlags bit0 set on all retail pages (hash);
  converter pages clear bits 0 and 5 → no hash check.
- `conv/plan.py`: Diamondback = 12,046 tags: 11,311 from 360 maps (9,796 sidewinder), 735 from MCC (306 bitm,
  113 rmsh, 33 rmt2/pixl/vtsh [must map to 360 templates instead], 67 decs, 15 hlmt/mode, 11 phmo, sbsp, sky,
  lightmap sLdT, 9 snd! + 6 lsnd ambient, 2 jmad mancannon, effects).
- Forge additions: warthog_troop→warthog, wraith_anti_air→wraith; wrecked hog turret + MCC ammo packs removed
  (substitutions.json 'remove').

## Progress (2026-12-01, later): Icebox (s3d_turf) converts end to end
- `conv/convert.py <mcc map> <out map>`: 11,365 tags, 319 MB; swapcheck 0 errors; shaderpack (Vulkan) 2720 shaders,
  0 failed; every page decompresses; no dangling references.
- Geometry (`geomdef.py`, `geomconv.py` via libgeomswap.so built from port/data/geometry_swap.cpp): MCC
  normals/tangents/binormals Short4N → DHEN3N, PRT Short4N → DEC3N, format 9 (ambient PRT) = 1 byte a vertex, 4 to
  an element; format 10 bytes b-127 / b-126.
- sbsp: MCC's render geometry lives in the Lbsp tag (inlined into sLdT.Lightmaps[]); surfaces / surface-to-triangle
  / edge-to-seam are moved out of MCC's pathfinding resource into the tag. Small collision BSP only: the 360 casts
  plane indices to short (< 32768). Diamondback (62,263 planes), Reactor (60,744) and Skybridge (42,706 2D nodes)
  need the port's collision BSP to take unsigned plane indices first.
- Shader objects: XboxShaderReference points outside the pixl/vtsh blocks (D3D object at +0x28 / +0x368, magic
  0x102a1100, microcode at +0x10): copied and relocated (writer.py 'shaderobj').
- Scripts (`mcc_scnr`): function opcodes remapped by name (hs_tables.json); mp_wake_script → wake; engine globals
  (flag 4, 0x8000) remapped; node data re-encoded big-endian by hs_syntax_data_width (port/data/cache_swap_internal.h).
  Script calls (flag 2) and their name node carry a script index, not a function: left as they are.
- Signed content: converted maps carry "MCC->360 CONVERTED MAP (UNSIGNED)" in the signature; port overrides
  (cache_files.cpp, autosave_queue.cpp, network_storage_cache.cpp) accept such maps and unsigned add-on
  .mapinfo / image files (downloadable content only).
- `conv/package.py`: the DLC drop-in folder (<data>/dlc/online_anvil/): <map>.map, .mapinfo (levl v3), images.
  Map id = the MCC scenario's MapId (Icebox 31; retail ids 30, 300-400, DLC 410-740).
- Still dropped in Icebox: MCC-only animation graphs (turf_train, turf_hornet: 10 refs), MCC ambient sounds
  (18 refs), 5 decal bitmaps with no data (placeholders).

- Cache slots: a multiplayer map must fit a 150 MB cache slot (k_cache_file_ranges); converted maps are larger
  (Icebox 319 MB), so the port's cache_files_windows.cpp override makes slots 11-12 400 MB for them.
- Copying a map into a cache slot checks s_cache_file_header.cached_map_checksum (0x2c4): XOR of every big-endian
  64-bit word after the 0x3000-byte header, halves XORed. mapfile.py computes it (the donor's value made the copy
  fail: "Players failed to load content").

- Page records (play Pages = s_cache_file_tag_resource_element): the last word is (number of sections using the
  page << 16) | 0xffff (first_handle, shared_page_index; 0 there made a page "shared page 0"); Unknown0 is the
  global page index (shared pages: their shared map's; local pages: -1). Retail pages are all hashed (XboxFlags 1):
  salted SHA-1 (salt = default.xex resource "00"[0:34], xexsalt.py) of the uncompressed page, its first and last
  0x400 bytes; converter pages are hashed the same way. Unhashed pages crashed the match load (dirty disc error).
- Map image .blf files must be under 0xc000 bytes (c_gui_custom_bitmap_widget's read buffer); package.py lowers the
  JPEG quality to fit (the large image was missing in the lobby).

- Memory: a map's required resources must fit the 360's memory (zone MinimumRequiredPageableDataSize: retail MP
  117-173 MB, campaign up to 225 MB, shared pages included). Icebox first needed 538 MB: required and optional
  segments shared pages (a page is loaded whole), whole source pages were copied for sounds, and MCC carries ~3x a
  360 map's texture data. Now: required segments share pages, each optional segment has its own page (as retail);
  segments with subpage tables are cut by TotalSize; large textures keep level 0 apart (optional); MCC textures
  above 512 lose their top levels (build360.MAX_TEXTURE_SIZE), except the textures the scenario's sky objects draw
  with, kept up to 4096 (MAX_SKY_TEXTURE_SIZE, the largest size retail uses): capped, a 4096x1024 sky sphere was
  512x128 and Burnout's ring 512 for 2048. Required resources with full-size skies (convert.py prints them): Burnout
  182, Edge 226, Icebox 231, Waterfall 244, Reactor 255, Diamondback 266, Skybridge 266 MB (+0.5 to +18 MB). Icebox: 256 MB required (154 local + 101 shared).
- A page deflate cannot shrink (an empty one too) is stored, codec -1, as retail: the game's inflater reads its
  input a dword at a time and failed on empty pages' 2-byte streams ("resource page could not be read").
- The header's precache table (s_cache_file_tag_resource_file_header at 0x49c, saved_game_data 0x142 = 1): the map's
  required local pages (compressed size << 2, size, EntireBufferHash) laid out first in the resource section,
  contiguous from offset 0, their page records' Unknown0 = their index in the table; the zone's usage bits (LSB
  first) for those and for the required shared pages' global indices. The game reads required pages through it;
  the donor's table (Avalanche's two pages) made every required read fail. resources.layout_pages /
  precache_header_patch.
- Header timestamp (0x16c, FILETIME low word first): the game keeps a map copied to a cache slot for as long as
  the source's header timestamp matches the copy's (cache_files_windows.cpp), so each conversion writes its own;
  with the donor's, every later Icebox build was ignored for the first copied one.
- Multiplayer maps load only mainmenu.map and shared.map as shared maps; resources a campaign map keeps in
  campaign.map are copied in from a copy of campaign.map (resources.SHARED_COPIES) or dropped (Icebox: 87, mostly
  the Phantom, campaign equipment and crates).
- Tag memory ranges 1 and 5 are made read-only after load; the game writes the zone's DefinitionData (resource
  fixups) and the sound gestalt's runtime blocks, which retail keeps in range 2. The converter puts zone and ugh!
  wholly in range 2 (the zone in range 1 crashed in tag_resource_fixup_cache_data_references).
- A geometry with no MCC render geometry resource gets no resource (null id). An empty structure_bsp_tag_resources
  resource there was registered as the BSP's collision and its null root crashed collision_model_instance_list_fixup;
  retail's equivalent is a null resource entry. Resource Flags/Unknown1 as retail: collision Flags 4; textures with
  an optional segment Unknown1 3.
- Range 5 is read-only after load as well: groups whose blocks the game writes at load (retail keeps those blocks in
  range 3: scnr script expressions/strings, mopp codes, sbsp clusters/physics, pixl/vtsh shaders, havok shapes, sncl,
  skya) go wholly to range 3 (mapfile.WRITABLE_GROUPS); writing the script expressions in range 5 crashed.
- A copied resource is classed (required/optional/streamed) by every zone set of its source map: a campaign map's
  resources are spread over many, and the first one alone left e.g. the flock rat's animations out of Icebox's
  zone set, so they were never loaded and a spawning rat crashed (c_model_animation_graph::get_animation_data).
- zone MapId/CampaignId are the converted scenario's (they were the donor's).

## Next
1. Sort order: retail maps\info and odst_mythic .mapinfo sort orders (from the user) so the MCC maps sort
   alphabetically among the stock maps (gui_selected_items_map.cpp sorts by sort_order).
2. MCC jmad and sound resources → 360 (Icebox's train/hornet animations and snow ambience).
3. Edge, Lockout, Waterfall (small collision BSPs); then the collision change for Diamondback, Reactor, Skybridge.

## Next (earlier)
1. convert MCC tag trees (zero pads, subs/removals, shader template remap + postprocess re-routing).
2. MCC resources → 360: bitmaps (306), render geometry (mode/sbsp/decs), sbsp collision/structure resource,
   jmad, sounds (ugh! merge), lightmap.
3. ugh! sound gestalt: donor's + sounds from other maps + MCC ambients.
4. locale/unic merge; matg language packs.
5. port: cache_files.cpp override accepting MARKER maps; DLC folder (mapinfo blf + images from user's pictures).

## Textures (done, `conv/texconv.py`, `conv/mccres.py`)
- MCC bitmap resource: BitmapDefinition (LE): Primary TagData (mips 1.. or all levels, D3D11 order: array layer,
  then mip, tight block rows) at 0, Secondary TagData (level 0 of every layer) at 0x14, interop def at 0x28
  (w,h,depth,levels(incl. base),type,highres,DXGI format, Format, Curve, Flags), D3DStructure at 0x38.
  Fixups: 12 → 0x40000000 (required segment), 32 → 0x60000000 (optional segment), 0x38 → 0x20000000.
- 360 bitmap resource (64 bytes): BitmapDefinition 0x34 (Primary TagData @0, Secondary @0x14, interop @0x28:
  w,h (BE shorts), depth, levels, type, highres, D3DFORMAT @0x30), D3DStructure @0x34 (ptr fixup → 0x20000000,
  0, b0063001). Fixups 12, 32, 52; interop location 0x20000034 type index of s_tag_d3d_texture.
- 360 D3DFORMAT per (Format, Curve, Type): mcc/out/d3dformats.json (bitmap_formats.py); converter clears tiled
  (bit 8) and endian (bits 6-7) and lays the data out with xenos_texture_get_layout from libtexconv.so (built
  from port/data/texture_convert.cpp); a single allocation when not split (mips at contiguous_mip_offset, 0 when
  level 0 is packed). DXN: MCC BC5_SNORM → flip endpoints' top bit. Gamma 8888 checked with the plain 8888 layout.
  Diamondback: 299/299 textures convert and convert back to MCC's pixels exactly. 22 decal bitmaps have no data
  in the MCC map → need placeholders.
- Image XboxFlags for converted: 2|16|(32 if split) (pitch spacing, bump hack, high-res valid; not tiled/byte order).

## Geometry (next)
- render_geometry_api_resource_definition identical on both: blocks of D3DStructure<Vertex/IndexBufferDefinition>
  {Count, Format (vertex type), VertexSize, Data TagData}. Elements differ: TagTool
  Geometry/RenderGeometry/VertexBuffer/VertexStreamXbox.cs vs VertexStreamHalo3RetailMCC.cs give each vertex
  type's element encodings (360 DHen3N/Dec3N/Float8_1/SByte4N vs MCC UShort4N/Short4N/Float/UByte4 ...).
  Port: port/data/geometry_swap.h (declarations, element swap units).

## Icebox freeze: per-mesh visibility MOPPs (2026-12-01)
- Black screen + no input: the stall watch caught a thread inside phys_out_stream::operator<<, i.e. a MOPP VM printing
  "Unknown command - This mopp data has been corrupted" without end.
- Cause: render geometry MeshClusterVisibility[].MoppCode (two serialized hkpMoppCodes a mesh) was copied from MCC
  as is. MCC writes the 64-bit little-endian header (size at +0x28); the game (visibility_collection_structure.cpp,
  cache_swap.cpp swap_mopp_code_sequence) reads the 32-bit big-endian one (0x0030 0x0080 at +4, offset float4 at
  +0x10, size at +0x24, capacity at +0x28, build type byte at +0x2c). Code bytes start at +0x30 and records step by
  (size + 63) & ~15 in both, so build360.convert_mopp_code_sequence rewrites each header in place (retail: capacity =
  size, build type uninitialised, 0 most common). Icebox: 538 meshes, 1076 codes, all validate; swapcheck counts
  mesh_mopps=1076, 0 bounds errors.
- Everything else MOPP-shaped was already valid: sbsp cluster/tag mopps, collision resource instanced-geometry mopps
  (112), coll, sddt. MCC-converted phmos carry no Mopps shapes and no MoppData.
- Player deaths ~45 ticks after spawn still unexplained: the scenario's safe zone (trigger volume 1, the only
  ScenarioSafeTriggers entry) contains the logged spawn points. The port now logs damage to and deaths of player units.

## Render-method routing (2026-12-01)
- Next Icebox crash: SetPixelShaderConstantF with register 0x1c42 from render_method_submit_update_animated_state.
  MCC render methods kept MCC's EntryPoints / Passes / RoutingInfo: their registers belong to MCC's templates and
  carry a high byte (0x7101 = 28929 in nearly every MCC route), and the converter swaps in a 360 template anyway.
- rmroutes.rebuild lays them out from the 360 template as retail does (see its docstring); MCC's animated parameters
  are matched to the 360 template by name (shaders.py). rmroutes_test.py reproduces all 914 retail render methods
  checked (sidewinder, ghosttown; 571 more in chillout, sandbox, mainmenu). Unanimated: all three blocks empty.
- Icebox: 15 MCC render methods animated (273 routes, registers <= 235), 130 static; one animation lost
  (detail_map2, absent from the nearest 360 template). All 667 render methods in the map pass a bounds check.

## Stripped 360 resources (2026-12-01)
- Next Icebox crash: render_mesh_part (transparent object pass) read a null geometry block: the mode
  objects\levels\multi\snowbound\icicle_06_inch came from chill.map, which keeps the tag but strips its resource (an
  empty TagResources entry: no type, data or pages), as retail does in a map that never loads it.
- convert.restore_stripped_resources takes such a resource from another 360 map that has the same tag with it
  (matched by position among the tag's resource references). Icebox: 5 restored (icicle from snowbound.map; snow
  decal, reference grids, alpha_grey50); monochrome_alpha_grid is stripped in every map and stays empty, as retail.

## BSP MOPP shape keys (2026-12-01)
- Icebox loads and plays; players fell through the floor at some spawns and died to the safe-zone ("Guardians")
  damage below z -5.7 (logged: damage effect flags 4, 125). The collision BSP polygons were right (surface 24104 at
  z 0 under the fall point); the BSP MOPP reached it, but with MCC's key: type 1 at bit 29 with the sink layer at
  bit 26 (0x34000000 | surface), where the 360 reads index | sub << 16 | type << 29 (havok_shape_key.h).
- moppkeys.convert_bsp_mopp rewrites the absolute key operands (TERM_REOFFSET32, TERM32) of reachable instructions:
  2130 in Icebox. Instanced-geometry MOPPs use small local keys in both; type 2 (instance) keys match. Icebox has no
  sink vertices (all sub 5); retail sidewinder gives sink surfaces keys sub 0-4.
- /tmp-style check: a Python port of hkMoppSphereVirtualMachine (opcodes per phys_bvh_commands.h) hits every
  sampled floor surface of retail sidewinder and of Icebox.
- Still open on Icebox: very bright light blooms, dark floor patches, some broken textures.

## Per-vertex lighting (2026-12-01)
- Icebox played but looked wrong: blown-out and black surfaces. All 1451 of its instanced-geometry instances are lit
  by static per-vertex lighting buffers (vertex format 6: 5 SH coefficients, BYTE4N on the 360), copied raw.
  MCC biases each byte like the PRT data (s + 127, s + 126 below zero). Per coefficient/component means, retail
  (snowbound, guardian) vs MCC unbiased vs MCC raw: retail DC terms +50..+107 with w -13..-35; MCC unbiased
  +57..+115, w -5..-14; MCC raw -69..-14 with w +44..+105 (black, and overbright). geomconv now unbiases them.

## Decorator orientation (2026-12-01)
- Icebox's litter (decorators) stood at odd angles. Decorator placements (vertex format 20) carry an orientation
  quaternion in bytes 8..11: retail signed (sidewinder: x, y wrapping around 0, z ~ +60, w broad); MCC biased by
  127 like the lighting data (x, y ~127, z ~187, w ~130). geomconv now unbiases them; colors (bytes 12..15) match.
- Icebox features still missing: MCC animation graphs (turf_train, turf_hornet, fabric_01/04/15_moving: train,
  hornet and moving fabric stand still); MCC sounds (snow/wind ambience, energy barrier, vent hum, water, sparks,
  moving fabric, distant gunfire, ghosttown spooky tubes); 5 decal bitmaps the MCC map has no data for
  (placeholders); MCC ammo packs and the wrecked warthog turret removed; red plasma rifle -> plasma rifle, silenced
  SMG -> SMG; textures above 512 lose their top mip levels; one animated detail_map2 parameter.

## Animations, sounds, Forge palette (2026-12-01)
- MCC animation graphs (jmad) are converted: ModelAnimationTagResource has the 360 layout; each member's codec data
  (MCC uses codecs 1, 3, 4, 6, 7, 8) is byte-swapped by the port's own port_resource_swap_animation_data
  (port/data/resource_swap.cpp built as libresswap.so: g++ -shared -fPIC resource_swap.cpp cache_swap.cpp
  geometry_swap.cpp) and checked by swapping back (animconv.py). Icebox: train, hornet (3), 3 moving fabrics.
- MCC sounds hold no audio: codec compression 7 there is FMOD, the resource segments are empty and permutations
  carry only an FsbSoundHash (the banks are outside the map); the 360 / port plays XMA only. Agreed with the user:
  the closest 360 multiplayer sounds (substitutions.json 'lsnd' / 'snd!', keyed by group so sound scenery objects
  of the same name stay): snow -> snowbound alpine_wind (half for light snow), energy barrier -> sidewinder
  shield_barrier, fabric -> cloth_looping, vent hum -> metal_thick_hum_hollow_med_looping, water flow / splash ->
  riverworld water_creek / water_brook, splash on metal -> deadlock drips, distant gunfire -> zanzibar distant
  battle, spooky tubes -> ghosttown_int_tubes, sparks -> visual_fx sparks / sparks_medium.
- Forge crashed opening the palette: SandboxVehicles kept an entry whose object (the removed wrecked warthog
  turret) was null. Sandbox palettes now keep 360 objects only, once each (convert.forge_palette_360_only): 11
  MCC-only objects, 3 duplicates from weapon substitutions and the null entry dropped. Placed objects stay placed.

## Sound pages stored (2026-12-01)
- Icebox had no map-local sound (weapons and loops silent or broken): every retail sound page is stored (codec -1,
  sidewinder: 99 local + 2122 shared, required and optional), as the game streams sound chunks straight out of the
  page by offset; the converter had packed copied sound segments into deflated pages (149 required, 101 optional).
  resources.add_segment kind 'stored': each sound segment (sound_resource_definition) gets an uncompressed page of
  its own. Icebox now: 149 + 2122 required and optional sound pages, all codec -1; no chunk past its data.

## Simulation definition table; scripted scenery (2026-12-01)
- Placing a Forge object crashed in game_engine_sandbox_find_placement_point reading tag -1: the simulation sends
  an object definition as a 12-bit index into scenario.simulation_definition_table (bsearch, 32-bit a - b compare),
  built when a map is compiled; MCC's scenario has none, so every spawn decoded to -1. Retail lists every tag of an
  obje-derived group plus effe and jpt!, sorted by datum as a signed long (sidewinder 1523 with duplicates).
  convert.simulation_definition_table builds it from the final tag list: Icebox 1564 entries, all 137 Forge palette
  objects in it.
- Icebox's train and hornet are animated by its scripts (s3d_turf_main wakes trainmoveloop and hornetanimcontrol;
  hornetanimselect: scenery_animation_start hornet_01 ... hornet1/hornet2 after a 1200-1500 tick wait). Scripts,
  opcodes, the hlmt -> jmad chain, animation names and playback data all match MCC; MCC's
  object_set_custom_animation_speed maps to the 360's unit_set_animation_speed (any animated object). The port now
  logs script prints and scenery_animation_start results ("port: script ...") to find what fails at run time.

## The other Halo Online maps (2026-12-01)
- maps/maps.json: display name, map id (the MCC scenario's: 31, 700-711; no retail DLC id clashes), description
  (the user's document, text after the dash; Burnout shortened to fit 127 characters, by the user's choice),
  picture, players. maps/package_all.py packages each into its own zip. s3d_lockout is shown as Burnout.
- Converted: Icebox, Edge, Burnout (lockout), Waterfall. Not yet: Diamondback (avalanche), Reactor, Skybridge, whose
  collision BSPs are MCC 'large' ones the 360 format cannot hold: plane references are 15 bits (surfaces,
  references, 3D nodes mask 0x7fff), 2D node links 15 bits. Diamondback 60153 distinct planes, Reactor 57998;
  Skybridge's planes fit (12537) but it has 42706 2D nodes. Needs large-BSP support in the port or a rebuilt BSP.
- MCC maps were saved against two builds of MCC's shared.map: Icebox / Edge / Waterfall against the 935.8 MB copy
  we have, Burnout / Diamondback / Reactor / Skybridge against another (pages up to 938.6 MB). mccres detects it and
  refuses those pages (SharedVersionMismatch); a bitmap that needs one gets a placeholder (Burnout: sparklenoisemap).
- Bitmap format 28 (A16B16G16R16; H3 numbering skips Reach-only members): Xenos 16_16_16_16, the swizzle of retail
  abgrfp16, unsigned fraction (texconv); checked by the port's converter.
- Undefined (TagTool NullBlock) blocks are emptied: Burnout's 10 sbsp weather polyhedra were written with a bad
  address; the game never reads weather_polyhedra.
- Forge: entries keep only objects some retail Forge palette offers (dropping e.g. autoturret / invincibility /
  invisibility equipment, never Forge items), and a name retail does not use takes the retail name for the object
  (an MCC-only string id showed blank). maps/forge_names.json caches the retail names.
- MCC's mp_wake_script names its script with a string (value type 9); the 360's wake wants a script reference
  (type 10, index + ffff, as retail). Icebox's train and hornet scripts never woke. Icebox 2, Waterfall 7 calls.
- Placeholders for 'bitmap without data' are bitmaps the MCC map itself strips (no type, data or pages).

## Large collision BSPs; script object constants; Forge text (2026-12-01)
- Diamondback, Reactor and Skybridge keep their collision in MCC's LargeCollisionBsps (62263 / 60744 planes;
  Skybridge 42706 2D nodes): past what the retail layout holds (15-bit plane designators, 15-bit 2D children).
  The port reads a large layout (include/physics/collision_bsp_large.h), told apart by the signature 'lbsp' ('lbs2' with wide 3D nodes past 65536 planes) in
  the bsp3d_nodes block header's definition word, which no retail BSP has; every retail map runs the original
  code. Only the BSP tree changes: 3D node planes read unsigned (16-bit), references 8 bytes and 2D nodes 20
  bytes (32-bit, flag 0x80000000). largebsp.py orders the planes so every surface and cluster portal plane is
  below 32768, so surfaces, edges, vertices, leaves, portals and everything reading them stay retail. Engine:
  collision_bsp.cpp (large_* sphere/vector tests), bsp3d.cpp (bsp3d_test_point), port/data/resource_swap.cpp
  (the two wide blocks swapped as 32-bit words; kept in paged data). Checked: point-in-leaf and 2D lookups match
  MCC's traversal on 20000 random samples per map; the port's walker swaps every block of Diamondback's BSP to the
  values written (resswapcheck.cpp). Fallback: branch pre-large-collision-fallback (9088c4f).
- Script constants of object types (object .. effect scenery, value types 65-71) are two shorts, name index and
  -1 (retail 030_outskirts: 0036ffff). Converted as one long they came out ffff006e: scenery_animation_start got
  no scenery on every map (Icebox's hornet and train, Waterfall's pelicans and hornet).
- Forge names: the menu reads palette names from ui\halox\sandbox_ui\strings, whose text is in the map's locale
  tables (matg language packs: {string id, offset} table + utf8 data, both SHA-1 checked at load). The donor's
  tables lack DLC objects' names (golf club, crates, rust walls, shield doors, filters): forgetext.py takes their
  text in every language from the 360 maps that have it and rebuilds the locale section (unic ranges after the
  sandbox strings shift).
- Sounds for the large maps: closest 360 multiplayer sounds (substitutions.json); Skybridge's rain has none in
  multiplayer and takes 040_voi's rain loop.
- Visibility MOPP headers (lightmap and BSP render geometry MeshClusterVisibility): MCC fills unused header words
  with cbcbcbcb on Burnout, Diamondback, Reactor and Skybridge. The converter recognised the header by its
  0x30/0x80 words and left those unconverted: the game read garbage sizes ('Unknown command' every frame, nothing
  drawn: Burnout and Diamondback's black screen; Skybridge crashed loading). Recognised now by the sizes chaining
  to the end of the data.
- Reactor's faux lightmap holds water vertex buffers (MCC formats 26 water triangle indices, 27 tessellated water
  parameters, 28 eight float4): converted to the 360 declarations (3 SHORT2, 3 FLOAT3, 8 FLOAT4); it was dropped.
- Shader templates: when no 360 template has MCC's options, blend mode weighs most, then alpha test and
  self-illumination (shaders.WEIGHTS): alpha-blended sky cards and panoramas had been drawn additive or opaque
  (Edge and Waterfall skies). An MCC halogram with no 360 halogram template but a 360 shader template of the same
  albedo, self-illumination, blend mode and misc becomes that shader (rmsh, rmdf shaders\shader): Edge's and
  Waterfall's from_diffuse alpha-blended skies use sidewinder's _0_0_0_0_0_0_4_3_0_0.
- Missing shader textures: a detail or bump map the MCC shader lacks takes the neutral default bitmap
  (default_detail, default_vector), not a 360 sample shader's map (Burnout's lava terrain turned green). Moving to or
  from albedo constant_color costs more in template matching (Burnout's lava falls were black slabs), MCC-only
  terrain material options match their nearest 360 option, and soft fade no longer stops a halogram becoming a shader.
- Per-mesh part visibility (MeshClusterVisibility) is kept. Dropping it (tried for Diamondback's missing floors) hid
  the ground of every map: c_visibility_collection::generate_cluster_visible_parts only flags a cluster drawable
  (flag 8, which c_structure_renderer::submit_visibility requires) when its MOPP finds parts.
- Pages shared between maps (shared.map's, which every converted map references): a converted map keeps only the
  shared.map tags it uses, so two maps can know different subsets of one shared page's resources (Edge has the
  warthog, Burnout does not; Waterfall the hornet, Edge does not). The port converts a page with the resources the
  map that reads it knows, and a later map took the page over as it was: its own extra resources were still big
  endian (Edge and Waterfall crashed decompressing an animation when loaded after another map). The port now records
  which resources each page was converted with and reads a page again when the next map's differ
  (port_resource_page_host_order_matches_view, tag_resource_page_relocated_to_disc_order).
- Function data (TagFunction.Data, c_function_definition) is bytes in the tag, so the readers keep it as it is; MCC
  writes its words little endian and the 360 game (and the port's swap) reads them big endian. Copied as they were,
  every converted function read garbage (Edge's and Waterfall's waterfalls stood still). functions.py converts each
  blob as the MCC reader reads it (caches.py), by the layout port/data/cache_swap.cpp swap_function_blob walks.
- Large collision BSPs were never used in game: resource fixups store a 64-bit pointer into each 32-bit address
  field, which zeroed the word after it, the bsp3d_nodes block's definition word that marks the BSP as large. Every
  query on Diamondback, Reactor and Skybridge ran the retail code over the wider blocks; on Skybridge its 2D tree
  recursed until the stack overflowed while loading. The store stays pointer sized (readers of native pointers, the
  Havok MOPP shapes among them, rely on the cleared high half: a 32-bit store crashed the campaign); it keeps the
  word after the address when that word is the large BSP signature (tu/blamlibxbox/tag_resource_internals.cpp).
- Resources copied from campaign maps are classed by every zone manifest of their map (designer, BSP and cinematic
  zones too), not only its zone sets: Skybridge's sparks sounds, from a campaign map, were in none of the converted
  map's manifests and crashed the game when an effect played them (no slot for their page).
- Decorator meshes (non-indexed strips, a subpart per variant) are rebuilt as the 360 lays them out: the game draws a
  variant's instances as one strip, so each subpart starts with its first vertex three times and ends with its last
  three times, with an even count. MCC's bare subparts joined each instance to the next (Reactor's grass stretched
  across the map).
- An MCC bitmap without its pixels in its own map takes them from another of the MCC maps that has them (painted
  decals); the rest still get a transparent 4x4 placeholder, as the MCC map shows nothing for them either.

## Bitmap overrides

`overrides/<tag path>.png` replaces the pixels of that bitmap's first image (same size; DXT1/DXT3/DXT5 2D textures).
The converter encodes each mip level with Pillow in MCC's layout (top level in the secondary segment when MCC keeps
it there) and converts it as if MCC had shipped it. Copy the folder to `/home/claude/mcc/overrides`.

- `levels\multi\s3d_reactor\bitmaps\reactor_holo_01`: the Reactor control panel with the Halo 3 era UNSC logo
  (user-supplied edit; MCC's has the Halo 4 era logo).
- `levels\solo\s3d_tutorial\bitmaps\decals_all_02` (Waterfall's holographic eagle): Halo 3 era eagle, and plain
  "UNSC" in place of the Halo 4 era stencil (user-supplied edit).
- `objects\gear\human\military\bitmaps\unsc_packing_crate_giant_pallet_diff` (Waterfall): Halo 3 era eagle
  (user-supplied edit).
- `levels\multi\s3d_waterfall\bitmaps\wtf_decals_all_02`: the same "UNSC" replacement, copied from the edit above
  (the sheets share their layout) and toned to this sheet's colours.

## Textures from Halo Online

36 bitmaps have no pixels in any of the 7 MCC maps (pageless resources). `halo_online_textures.py <ElDewrito maps
folder>` takes 21 of them from Halo Online's tags.dat + textures.dat/textures_b.dat (LZ4 chunks) and writes them,
all levels, in MCC's byte layout to `/home/claude/mcc/overrides_ho` (+ manifest.json). The converter uses them when
no MCC map has the pixels (`halo_online_bitmap`), and texbudget.py counts them. Halo Online's tags have no names:
each was found through its decal system (decal names are string IDs) or its shader, and checked by eye and against
the neighbouring textures MCC does have (e.g. painted digits 1-7 match Halo Online's exactly).

- DXN: Halo Online's ATI2 is unsigned with the Y block first; MCC's BC5 is signed with X first, so the two 8-byte
  halves are swapped and each endpoint byte gets ^0x80.
- Icebox's `water_control` is A8R8G8B8 in MCC and DXT5 in Halo Online; the image takes Halo Online's format.
- Not in Halo Online's tags.dat (ElDewrito): Waterfall's s3d_tutorial and wtf_cabels_04 textures, Skybridge's
  `sbr_decals_arrow_01_02` and `unsc_ship_06_diff`. `unsc_wallpanel_06_c_mask` may be tag 27088, which lives in
  resources_b.dat. These stay placeholders.

## Texture resolution within the memory budget (texbudget.py)

MCC textures above 512 used to lose their top levels everywhere. `texbudget.py <mcc map> <required MB> <file bytes>`
now raises bitmaps' caps a step (x2) at a time, every bitmap one step before any takes a second and the cheapest
first, while the map's required resource memory stays within 264 MB (the largest converted maps, Skybridge and
Diamondback, need 266 MB and play) and its file within 380 MB (the 400 MB cache slot). It writes
`texcaps/<scenario>.json` (copy to /home/claude/mcc/texcaps), which convert.py reads. Result: Burnout and Edge at
MCC's full resolution (up to 2048 / 4096), Icebox 168 bitmaps, Waterfall 119 and Reactor 77 at 1024; Diamondback and
Skybridge unchanged (no room).

## Resources with no pages

A 360 map can hold a resource whose section has no pages (030_outskirts and 110_hc keep sparks_cov_large's sound data
outside the map). convert.py's `stripped` now treats such a resource as stripped, so another map's copy with pages
(050_floodvoi's) is taken. Copied pageless, Skybridge crashed when an effect played the sound: the game found no page
element for it (get_location reading a null element).

## Map images

The main and small images are banners of the stock maps' shape (m_guardian.blf, m_guardian_sm.blf: 463x152), the
picture cut about its centre: the game stretches them into a banner, which squashed a 16:9 picture (and its
watermark) to a third of its height. maps/rebanner.py rewrites them in packaged zips. package.py puts the stock maps' Bungie watermark (m_guardian.blf) on the main and small images: bungie_white.png,
75% opaque, 14% of the image's width, bottom-right, 2.8% of the width from the right and 2.4% from the bottom. The
variant, film and clip images have none, as stock. package.py hard-links the map into the staging folder, and
package_all.py deletes it once zipped (a second copy of each map used to stay in out/pkg).
  A resource with no pages in every map that has the tag (Skybridge's sparks_cov_large_loop sound) is dropped
  (null resource id: submit_resource_read reads nothing for -1) instead of copied pageless.

## Map images, as stock (m_guardian*.blf, m_construct.blf)

Every image is cut from the picture about its centre to the stock size: main and small 463x152 banners with the
Bungie watermark (65x25, 75% opaque, 12 px from the right, 4 from the bottom, matched against the stock logo); film
and clip 256x141 white with the picture 192x119 at (32, 11); variant 182x100, the picture folded like a map (two
flaps, eight facets, zigzag edges, every other facet shaded). texbudget.py raises the map's colour textures first,
then objects' colour textures, then the rest. A 300 MB-budget Reactor (texbudget ... 298 380) is a test of the
memory limit (the game's physical memory region is 0x1a790000, about 423 MB, for everything).

## MCC shared.map builds

The MCC maps were saved against two builds of MCC's shared.map: Edge, Icebox and Waterfall against the May 2025 one
(sharedmcc.map), Diamondback, Burnout, Reactor and Skybridge against a newer one (sharedmcc_2026.map, 938,651,648
bytes, user-supplied). mccres.py takes, per map, the build whose pages decompress to their recorded size at offsets
spread across the file (the builds share their first pages). With both, every shared page of all seven maps reads;
before, 1,400 shared pages of those four did not (in practice only sparklenoisemap's pixels, recovered from another
map). The 36 textures in "Missing textures" are not in either: their MCC entries hold no data at all.

## ODST: Digsite's ODST missions (Mombasa_Streets / Rooftops / Underground, MCC ODST mod-tools builds) -> ODST 360
(started 2026-12-15; MCC_GAME=odst selects ODST everywhere)
- Donors: retail ODST 360 maps from the user: /mnt/user-data/uploads/h100_1.map, sc100_1.map, sc110_1.map (16k tags
  each), /home/claude/untrusted/odst_map/mainmenu.map (3.2k), shared.map (= shared_2.map; resources only, no tags),
  /home/claude/untrusted/odst360/campaign.map (605 MB, from campaign_7z_7.001/.002; resources only, Cache fails).
  By name they hold 93% of each mission's tags (Mombasa 8706/9377, Rooftops 10326/11153, Underground 9329/9881);
  missing per mission ~150-175 bitm, 50-90 rmsh, ~35 hlmt/mode/coll/phmo/bloc, 15-24 rmt2 (+pixl/vtsh), 26-51 snd!,
  26 sqtm, 16 chad, 3-19 jmad, the scnr/sbsp.
- tt/layout.py: TARGET = Halo3ODST when MCC_GAME=odst (both platforms). 360 ODST layouts round-trip every tag of
  sc100 (only pixl/vtsh/glps/glvs differ: the shader object's microcode pointer). tt/validate.py's ODST swap table
  check disagrees (its op decoding, not the layouts: a retail weap's hlmt ref is at 0x34 as TagTool has it).
- String ids: 360 ODST sets [0xD4B,0x519,0xBA3,0xC3E,0xCE2,0xC96,0xCF7,0xD26,0xD3E] min 0x519 16/8. The Digsite MCC
  ODST maps: index bits 19, set bits 6, min 0x52A, sets [0xF99,0x52A,0xC22,0xCBD,0xD15] (sets 1-4 fitted against
  retail h100 by scripts/digsite/sidfit2.py; 5-9 unused). TagTool's ODST MCC resolver is another MCC build's.
- MCC ODST layouts: TagTool has no ODST MCC unit (bipd read without unit), Model.Variant, GlobalDamageInfoBlock,
  Scenario (0x800 vs 0x7fc), ZoneSet, MachineInstance ... tt/asmfix.py derives them from Assembly's plugins
  (/home/claude/ext/asm/Assembly, sparse: Plugins/ODST, ODSTMCC; XML read as data): TagTool 360 field -> ODST plugin
  element at that offset -> same-named ODST MCC element. Applied to 74 structs whose TagTool MCC size differs or is
  missing. Mombasa: every tag reads (0 exceptions); per-struct agreement with h100's same tags (scripts/digsite/
  agree.py): Biped, Model.Variant fixed; what still differs is MCC-specific data (shaders, sound codecs, zone).
- 2026-12-15 fixes: BSP MOPP keys kept as MCC has them for ODST (retail ODST uses 0x34000000|surface; the H3
  rewrite made floors non-solid). UnitSeatsMapping.Unit datums remapped (finish_scripts 'unit'; Rooftops' phantoms
  kept their troops). MCC_PROGRESSION='sc100=19002,sc110=19001' (Mombasa) / 'h100=19000' (Rooftops, Underground)
  retargets the donor gpdt's map progression (types kept, other entries map -1 = back to the lobby; the port
  resolves Digsite scenario paths from its levels). Prototype lighting: fake lightmap + one bright fake instance
  probe (143 single-probe instances in Mombasa); port CPU lightmap sampling now honours Endian 0 textures.
  MCC_PROBE_SCALE=0.0625 (asked for on Mombasa Streets): scales the Lbsp light probes (SH and dominant light).
  Mombasa Streets' build settings (2026-12-16): MCC_PROBE_SCALE=0.25 MCC_PROBE_TINT=0.75,0.78,1.0
  MCC_PROBE_UNLIT_INSTANCES=1 (no MCC_LIGHTMAP_SCALE), with the TAG_PATCHES (minimum luminance 0.1, bloom a quarter,
  auto exposure target -1.02, range -4 to 6). The user's video at probe 1/16 and lightmap 0.35: streets and buildings
  near black under a bright fog, auto exposure held down by the fog.
  2026-12-16 later: MCC_PROBE_AMBIENT=1 added to Mombasa Streets' settings (probe L0 only, no dominant light); auto
  exposure target 0.68 (+5 over the prototype's).
  2026-12-16 10:20: probe scale 0.1 (ambient), auto exposure target -2.92 (+1.4 over the prototype's).
  2026-12-16 12:30: the user's tuning (port tuning keys, since removed) put in the map: build settings
  MCC_LIGHTMAP_SCALE=0.1 MCC_PROBE_SCALE=0.016 (0.1 x 0.16) MCC_PROBE_AMBIENT=1 MCC_PROBE_TINT=0.75,0.78,1.0
  MCC_PROBE_UNLIT_INSTANCES=1; TAG_PATCHES: auto exposure as retail h100's sky camera fx with target and range 1.83 stops
  up (-3.23, 2.58 to 4.33), bloom intensity 0, atmosphere scattering x1.36 and its colours x0.25 (_mombasa_fog).
  Objects lit by sampling the lightmap now take its 0.1 (the keys gave them 0.16).
  2026-12-16 17:28: replaced by the user's second tuning (over the stock-exposure map): MCC_LIGHTMAP_SCALE=0.58
  MCC_PROBE_SCALE=0.1 (others as before); auto exposure target and range 0.17 stops under h100's (-5.23, 0.58 to
  2.33), bloom intensity 0.2125 x 0.11, atmosphere scattering x0.24 and sun x0.24 (fog colours unchanged). Objects lit
  by sampling the lightmap now take its 0.58 (the keys left them at 1).
  17:38 check against the key build: the fog keys left the shader's in-scatter colour (sun over scattering) alone,
  so the thickness now goes into the theta prefixes with the scattering rather than into the sun's intensity (which
  also feeds decorators and the CPU fog). Not reproducible in the map: the level lighting key scaled only the BSP's
  shader constants, while the lightmap's coefficient scales also light every object that samples the lightmap
  (characters, weapons, crates), so those take the 0.58 here.
  2026-12-16 18:14, started again (asked for): every Mombasa lighting change removed; converted as Rooftops and
  Underground are (MCC_PROGRESSION, MCC_GAME, MCC_MAP_ID, MCC_CAMPAIGN_ID only). Why it differs from the others: its
  lighting was never baked. Mombasa: '@@@fake_lightmap_primary/intensity_dxt5_@@@' (16x16, one colour per layer),
  coefficient scales 0.11 0.057 0.047 0.048 0.169, one instance probe for 803 instances (660 with no lighting at
  all), lightmap flags 2. Rooftops/Underground: 1024x1024 baked sc110/sc100 lightmaps, scales 5-24 / 69-614, 33 / 177
  probes, flags 3. The placeholder converts byte for byte (texconv round-trip checks it); how MCC's renderer draws
  an unbaked map is not known here.
  20:13 the user's MCC and port videos, same spot: near walls, arch and floor within about a stop of MCC; the
  distance, the sky and far buildings glow white (neutral) where MCC is dim blue-grey and its sky black. Suspects:
  the prototype camera fx's bloom (third parameter, TagTool 'BloomPoint', is the 360 engine's bloom intensity: 1.2,
  against 0.9 Rooftops, 0.5 sc110, 0 h100) and its atmosphere ('misty_fog', every cluster -1 so the global default,
  sun 0.8). Note: the earlier bloom changes went to TagTool's 'BloomIntensity', which the engine uses as bloom
  brightness. MCC_DIAG=nobloom|nofog|both builds the variants to tell them apart. Also: 3 tags need MCC's
  campaign.map (crate_tech_semi_short model, 020_base concrete_detail, turbine_bump) and are dropped.
  20:37 MCC ODST's campaign.map (the user's, built Sep 2023) as the shared file 'maps\campaign.map'
  (/home/claude/h3maps/req/campaignmcc_digsite.map): Mombasa's crate_tech_semi_short model, 020_base concrete_detail
  and turbine_bump now convert (Rooftops gains concrete_detail; Underground unchanged). mccres: a shared path with no
  SHARED entry no longer raises before SHARED_BUILDS is looked at.
  21:27 none of nobloom / nofog / both looked like MCC. The port's frames show large spheres of white light (around
  the tether in the intro, pools on walls and floor at the start) that MCC lacks: Mombasa places four scenario light
  volumes of Halo 3 020_base's base_flicker (10 units, intensity flickering 0.2 to 10); retail ODST maps place none
  (h100, sc100: 0). MCC_DIAG=nolights drops them, to test.
  21:35 nolights: still very bright. Instance lighting: 660 instances (image 0, no per-vertex, no probe: the game's
  default lighting, the sky model's SH, L0 0.055) and 143 on the placeholder probe (L0 0.83, dominant 2.96: about 16
  times the placeholder lightmap's ~0.053, as bright as Rooftops' real probes); Rooftops' probe instances name no
  lightmap image (-1). If MCC lights an instance naming a lightmap image from the lightmap, all of Mombasa's are at
  the ground's level. MCC_DIAG=noprobe takes the 143 off the probe, to test. (The odst_recon flashlight attachment,
  'flashlight_intensity', is retail's: lit only with VISR on.)
  23:34 screenshots, same spot (start, under the arch), against MCC: A (no bloom) and C (no bloom, no fog) whiter
  than ever: the camera fx's 'BloomPoint' (engine bloom intensity) also drives auto exposure; B (no fog) loses the
  white haze, so the fog made it, but leaves the placeholder-probe buildings far brighter than the rest (pillar 182,
  building 135 against arch 8, left wall 0; MCC: 61, 53, 20, 26 out of 255). The 17:28 bake had put the user's bloom
  key in 'BloomIntensity' instead of 'BloomPoint' (and the fog thickness in the sun), so it differed from their
  test build. MCC_MOMBASA_TUNED=1 (with the 12:10 build settings and MCC_LIGHTMAP_SCALE=0.58) rebuilds that test
  build as their keys made it; the one difference left: objects lit from the lightmap take its 0.58 too.
  2026-12-17 08:08 test F (MCC_MOMBASA_TUNED) matches the user's test build better. Against MCC at the same spot:
  instance walls 123 (MCC 32), arch 0 (MCC 25), corridor end 9 (MCC 65), floor 10 (MCC 2): surfaces facing down get
  nothing from the placeholder lightmap's linear terms while MCC lights them, so its direction disagrees with MCC's.
  MCC_LIGHTMAP_AMBIENT=1 keeps only the constant term (scales 1-4 to 0), as MCC_PROBE_AMBIENT does for the probe:
  test G is F with it.
  2026-12-17 10:50 shipped Mombasa Streets lighting = test F (asked for: "revert to test f lighting"):
  MCC_MOMBASA_TUNED=1 MCC_LIGHTMAP_SCALE=0.58 MCC_PROBE_AMBIENT=1 MCC_PROBE_TINT=0.75,0.78,1.0
  MCC_PROBE_UNLIT_INSTANCES=1 MCC_PROBE_SCALE=0.1 with the plain Mombasa arguments. Tried and not kept: test G
  (+ MCC_LIGHTMAP_AMBIENT; same spot vs MCC out of 255: walls 77/32, ceiling 0/26, corridor end 30/64, floor 14/2)
  and test H (G with MCC_PROBE_SCALE 0.037). Still open: the black ceilings (MCC ~26).
  2026-12-17 13:15 the keys again on the test F map, their last values put in (MCC_MOMBASA_TUNED; the user's log):
  exposure +2.63 stops, bloom x0.00 (as bloom brightness 0: the key scaled only the bloom extract), level lighting
  x0.16 (MCC_LIGHTMAP_SCALE=0.0928), object lighting x0.11 (MCC_PROBE_SCALE=0.011), fog thickness x0.16 and
  brightness x1.33 (the key scaled constant 1 and the theta prefixes, so in-scatter took it squared). Objects that
  sample the lightmap take 0.16 rather than 0.11 (one scale serves the BSP and geometry_sampling.cpp). Shipped:
  MCC_MOMBASA_TUNED=1 MCC_LIGHTMAP_SCALE=0.0928 MCC_PROBE_AMBIENT=1 MCC_PROBE_TINT=0.75,0.78,1.0
  MCC_PROBE_UNLIT_INSTANCES=1 MCC_PROBE_SCALE=0.011 with the plain Mombasa arguments.
  Fire (asked for: "just use stock odst's fire"): the MCC-only rolling_fire_large particle in
  fx\scenery_fx\fire\fire_large (an MCC particle template, matched to 360 _3_8_0_0_0_1_1_0_1_0 with black point on;
  drawn green and as a screen-wide plate up close) is substituted with stock fx\particles\fire\fire_large
  (substitutions_odst.json 'prt3', plan.load_subs). The effect's other particles were stock already.
  13:29 reverted to test F lighting (asked for: "the converted maps never look like the settings entered"); the
  stock ODST fire kept. Shipped: MCC_MOMBASA_TUNED=1 MCC_LIGHTMAP_SCALE=0.58 MCC_PROBE_AMBIENT=1
  MCC_PROBE_TINT=0.75,0.78,1.0 MCC_PROBE_UNLIT_INSTANCES=1 MCC_PROBE_SCALE=0.1 with the plain Mombasa arguments.
