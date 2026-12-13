"""Convert an MCC Halo 3 multiplayer map into an Xbox 360 Halo 3 map for the PC port.

usage: convert.py <mcc map> <out map> [donor 360 map name, default sidewinder]

Tags the 360 maps have are taken from them (with their dependencies and resources); the rest is converted from the
MCC map. See NOTES.md.
"""
import collections, copy, json, math, os, struct, sys, time
import numpy as np
sys.path.insert(0, '/home/claude/mcc/conv')
from caches import Cache
from mccres import MccResources, SharedVersionMismatch
from mapfile import MapWriter
from resources import ResourceBuilder, Source
from plan import Sources, load_subs, ref_iter, DONOR_ONLY
from resview import ResourceReader, ResourceWriter, struct_key
from layout import layouts
import build360, shaders, sounds, moppkeys, animconv, largebsp, forgetext, texconv, terrainglow

# tag groups that carry render methods inside them (MCC's are converted like shader tags)
EMBEDDED_RENDER_METHOD_GROUPS = ('prt3', 'decs', 'beam', 'cntl', 'ltvl')
# (map, tag) whose render methods inside stay as MCC has them: Diamondback's falling drops as they were on 2026-12-03
# (asked for, 2026-12-04)
EMBEDDED_RENDER_METHOD_KEEP = {('s3d_avalanche', ('prt3', 'fx\\particles\\weather\\waterdrops_falling'))}
# Farm's Digsite vehicle (the "wolverine") is the Kodiak: its prompts said Warthog (drive, flip) and Scorpion (its
# gunner turret, the Scorpion's anti-infantry turret). It gets its own strings, each made from the one it replaces in
# every language (forgetext.add_names), and its own copy of the turret with the Kodiak's.
_WOLVERINE = 'digsite\\objects\\vehicles\\wolverine\\'
KODIAK_TURRET = ('vehi', _WOLVERINE + 'turrets\\anti_infantry\\anti_infantry')
ALIASED_TAGS = {KODIAK_TURRET: ('vehi', 'objects\\vehicles\\scorpion\\turrets\\anti_infantry\\anti_infantry')}
_HUD = 'ui\\hud\\hud_messages'
# the vehicle's name as each language spells it (English, French, Japanese, Korean, Chinese) -> Kodiak
_WARTHOG = ('Warthog', 'warthog', '\u30ef\u30fc\u30c8\u30db\u30b0', '\uc6cc\ud2b8\ud638\uadf8', '\u75a3\u8c6c\u865f')
_SCORPION = ('Scorpion', '\u30b9\u30b3\u30fc\u30d4\u30aa\u30f3', '\uc2a4\ucf5c\ud53c\uc628', '\u5929\u880d\u865f')
STRING_RENAMES = [
    ('farm.map', (_HUD, 'kodiak_enter_driver', 'warthog_enter_driver', (_WARTHOG, 'Kodiak'))),
    ('farm.map', (_HUD, 'kodiak_flip', 'warthog_flip', (_WARTHOG, 'Kodiak'))),
    ('farm.map', (_HUD, 'kodiak_enter_passenger', 'scorpion_enter_passenger', (_SCORPION, 'Kodiak'))),
]
# Digsite's Vortex (an equipment that throws a spinning vortex, standard spawner and proximity-mine equipment parts):
# kept in Forge. Its pickup prompts are retail's own (hud_messages still has vortex_swap and vortex_picked_up, in every
# language); its Forge name is new
_VORTEX = 'digsite\\objects\\equipment\\vortex_equipment\\vortex_equipment'
FORGE_NAMES = {_VORTEX: 'vortex'}
_SANDBOX = 'ui\\halox\\sandbox_ui\\strings'
VORTEX_RENAMES = [(_SANDBOX, 'vortex', 'gravlift_equipment', ('*', 'Vortex'))]
STRING_RENAMES += [(m, r) for m in ('farm.map', 'blam_mountain.map', 'pump_haus.map', 'shaft.map') for r in VORTEX_RENAMES]
# Flood Tunnels (asked for, 2026-12-06): brighter and without the weapons lying on its floor (an MA5K and the Brute
# hammer). Its camera fx exposed it at -3.32 stops, which left the tunnels near black; 7 was a little bright, so 6.5.
# Its floor and trim shaders take their colour from UV-unwrap guide images left in the prototype (rubber_mat_a_unwrap,
# rubber_trim_a_unwrap: blue with red and green); they draw the level's finished grey rubber mat instead
# (rubber_mat_a_dif), tiled as their bump maps are (asked for, 2026-12-06)
FLOOD_TUNNELS_EXPOSURE = 6.5
_FT = 'levels\\temp\\flood_tunnels\\'
_RUBBER = ('bitm', _FT + 'bitmaps\\rubber_mat_a_dif')
_BH_BSP = ('sbsp', 'levels\\dlc2\\beachhead\\beachhead')
_BH_ROCK = ('rmsh', 'levels\\dlc2\\beachhead\\shaders\\nature\\rock_sandstone_big')
_FO_BSP = ('sbsp', 'levels\\dlc2\\fortress\\fortress')
_FO_METAL = ('rmsh', 'levels\\solo\\070_waste\\shaders\\waste_metal_b')
_LS_BSP = ('sbsp', 'levels\\dlc2\\landslide\\landslide')
_LS_PANEL = ('rmsh', 'levels\\multi\\riverworld\\shaders\\forerunner\\panel_generic_simple')
_SA_BSP = ('sbsp', 'levels\\dlc2\\sanctuary\\sanctuary')
_SA = 'levels\\dlc2\\sanctuary\\shaders\\'
TAG_PATCHES = [
    ('flood_tunnels.map', ('rmsh', _FT + 'shaders\\rubber_mat_a_unwrap'),
     ('ShaderProperties', 0, 'TextureConstants', 0, 'Bitmap'), _RUBBER),
    ('flood_tunnels.map', ('rmsh', _FT + 'shaders\\rubber_mat_a_unwrap'),
     ('ShaderProperties', 0, 'RealConstants', 0, 'Values'), [160.0, 160.0, 0.0, 0.0]),
    ('flood_tunnels.map', ('rmsh', _FT + 'shaders\\rubber_trim_a_unwrap'),
     ('ShaderProperties', 0, 'TextureConstants', 0, 'Bitmap'), _RUBBER),
    ('flood_tunnels.map', ('rmsh', _FT + 'shaders\\rubber_trim_a_unwrap'),
     ('ShaderProperties', 0, 'RealConstants', 0, 'Values'), [3.0, 8.0, 0.0, 0.0]),
    ('flood_tunnels.map', ('cfxs', 'levels\\temp\\flood_tunnels\\vic_flood'), ('Exposure', 'Strength'),
     FLOOD_TUNNELS_EXPOSURE),
    ('flood_tunnels.map', ('scnr', 'levels\\temp\\flood_tunnels\\flood_tunnels'), ('Weapons',), []),
    ('farm.map', ('vehi', _WOLVERINE + 'wolverine'), ('Seats', 0, 'EnterSeatString'), 'kodiak_enter_driver'),
    ('farm.map', ('vehi', _WOLVERINE + 'wolverine'), ('FlipOverMessageNew',), 'kodiak_flip'),
    ('farm.map', ('hlmt', _WOLVERINE + 'wolverine'), ('Variants', 0, 'Objects', 1, 'ChildObject'), KODIAK_TURRET),
    ('farm.map', KODIAK_TURRET, ('Seats', 0, 'EnterSeatString'), 'kodiak_enter_passenger'),
    # Beachhead's BSP has two materials with no shader of their own (shaders\invalid: the error texture) on rock
    # faces; given the map's sandstone rock (asked for, 2026-12-08)
    ('beachhead.map', _BH_BSP, ('Materials', 3, 'RenderMethod'), _BH_ROCK),
    ('beachhead.map', _BH_BSP, ('Materials', 18, 'RenderMethod'), _BH_ROCK),
    ('beachhead.map', _BH_BSP, ('CollisionMaterials', 2, 'RenderMethod'), _BH_ROCK),
    ('beachhead.map', _BH_BSP, ('CollisionMaterials', 2, 'RuntimeGlobalMaterialIndex'), 103),
    # Fortress's likewise: given its Forerunner metal (070_waste's waste_metal_b, the map's most used; asked for)
    ('fortress.map', _FO_BSP, ('Materials', 49, 'RenderMethod'), _FO_METAL),
    ('fortress.map', _FO_BSP, ('CollisionMaterials', 30, 'RenderMethod'), _FO_METAL),
    ('fortress.map', _FO_BSP, ('CollisionMaterials', 30, 'RuntimeGlobalMaterialIndex'), 99),
    # Landslide's (its Forerunner bases' spire, door frames and walls): given their Forerunner panel
    ('landslide.map', _LS_BSP, ('Materials', 7, 'RenderMethod'), _LS_PANEL),
    ('landslide.map', _LS_BSP, ('Materials', 8, 'RenderMethod'), _LS_PANEL),
    ('landslide.map', _LS_BSP, ('Materials', 10, 'RenderMethod'), _LS_PANEL),
    ('landslide.map', _LS_BSP, ('CollisionMaterials', 3, 'RenderMethod'), _LS_PANEL),
    ('landslide.map', _LS_BSP, ('CollisionMaterials', 3, 'RuntimeGlobalMaterialIndex'), 99),
    # Landslide's zip line cable (the zipwire instance's second part): a material with no shader at all, which the
    # game does not draw; given the map's riverworld metal (asked for: the cable was not visible)
    ('landslide.map', _LS_BSP, ('Materials', 16, 'RenderMethod'), ('rmsh', 'levels\\multi\\riverworld\\shaders\\riverworld_metal')),
    # Sanctuary's: eleven of its BSP materials and a collision material on shaders\invalid. Each given the map's own
    # shader for what its faces are, judged by where they are (floors, walls, columns, upper carvings) and by the
    # instances using them (temple pieces and masts, ceiling lamps, hanging vines)
    ('sanctuary.map', _SA_BSP, ('CollisionMaterials', 0, 'RenderMethod'), ('rmsh', _SA + 'sanc_stone_walls')),
    ('sanctuary.map', _SA_BSP, ('CollisionMaterials', 0, 'RuntimeGlobalMaterialIndex'), 86),
] + [('sanctuary.map', _SA_BSP, ('Materials', i, 'RenderMethod'), ('rmsh', _SA + n)) for i, n in (
    (10, 'sanc_stone_column'), (12, 'sanc_stone_masonry'), (15, 'sanc_stone_clean'), (24, 'sanc_stone_walls'),
    (27, 'sanc_stone_clean'), (28, 'sanc_stone_masonry'), (31, 'sanc_stone_masonry'), (33, 'sanc_metal_rusted'),
    (34, 'sanc_metal_rusted'), (35, 'sanc_metal_rusted'), (36, 'sanc_trees'))]
# The Anti-Air Wraith on the Halo Online maps (asked for, 2026-12-07): its own name in its prompts, each made from the
# Wraith's in every language with the Wraith's name replaced (as Farm's Kodiak's), and the reticle of its gunner
# turret. The stock Halo 3 AA Wraith is the Wraith with its anti_air variant: a copy of the Wraith's anti-infantry
# turret whose seat has no HUD (the campaign's AI gunners need none), so its gunner saw no reticle; it is given the
# Wraith turret's (ui\chud\v_wraithturret: the same plasma turret).
HO_MAP_FILES = ['%s_1.map' % m for m in ('s3d_turf', 's3d_reactor', 's3d_edge', 's3d_avalanche', 's3d_waterfall',
                                          's3d_sky_bridgenew', 's3d_lockout')]
_AA_WRAITH = ('vehi', 'objects\\vehicles\\wraith\\wraith_anti_air')
_AA_TURRET = ('vehi', 'objects\\vehicles\\wraith\\turrets\\anti_air\\anti_air')
_AA_GUNNER = ('vehi', 'objects\\vehicles\\wraith\\turrets\\anti_infantry\\anti_infantry_anti_air_wraith')
_AA_NAME = ('@' + _SANDBOX + ':wraith', 'Anti-Air Wraith')
AA_WRAITH_RENAMES = [(_HUD, 'aa_wraith_' + k, 'wraith_' + k, _AA_NAME)
                     for k in ('enter_driver', 'enter_gunner', 'flip', 'board')]
STRING_RENAMES += [(m, r) for m in HO_MAP_FILES for r in AA_WRAITH_RENAMES]
AA_WRAITH_PATCHES = [
    (_AA_WRAITH, ('Seats', 0, 'EnterSeatString'), 'aa_wraith_enter_driver'),
    (_AA_WRAITH, ('Seats', 1, 'EnterSeatString'), 'aa_wraith_board'),
    (_AA_WRAITH, ('Seats', 2, 'EnterSeatString'), 'aa_wraith_board'),
    (_AA_WRAITH, ('Seats', 3, 'EnterSeatString'), 'aa_wraith_board'),
    (_AA_WRAITH, ('FlipOverMessageNew',), 'aa_wraith_flip'),
    (_AA_TURRET, ('Seats', 0, 'EnterSeatString'), 'aa_wraith_board'),
    (_AA_TURRET, ('Seats', 1, 'EnterSeatString'), 'aa_wraith_board'),
    (_AA_GUNNER, ('Seats', 0, 'EnterSeatString'), 'aa_wraith_enter_gunner'),
    (_AA_GUNNER, ('Seats', 0, 'UnitHudInterface'), [{'UnitHudInterface': ('chdt', 'ui\\chud\\v_wraithturret')}]),
]
TAG_PATCHES += [(m, r, path, value) for m in HO_MAP_FILES for r, path, value in AA_WRAITH_PATCHES]
# {(map file, render model): [(nodes, axis, low, high, to)]}: skinned vertices moved (geometry.nudge_vertices). Damn's
# drawbridge (damn_bridge_post): its two leaves (nodes 2, 3), folded into the post, had faces in the post's own side
# planes (y = +-2, x = +-1), so the closed bridge z-fought (asked for, 2026-12-08); they are moved 0.006 (2 cm) into
# the post.
VERTEX_NUDGES = {
    ('damn.map', ('mode', 'objects\\levels\\dlc2\\damn\\damn_bridge_post\\damn_bridge_post')):
        [({2, 3}, 1, 1.99, 2.01, 1.994), ({2, 3}, 0, 0.99, 1.01, 0.994)],
}


# BSPs whose Halo Online version names cube map 0 for every instanced-geometry instance (ElDewrito's tags)
HALO_ONLINE_INSTANCE_CUBEMAP_0 = {'s3d_sky_bridgenew'}

LOG = collections.Counter()
EXAMPLES = collections.defaultdict(list)


def note(kind, detail=None):
    LOG[kind] += 1
    if detail is not None and len(EXAMPLES[kind]) < 5: EXAMPLES[kind].append(detail)
    if detail is not None and os.environ.get('MCC_NOTE_FILE'):       # DIAGNOSTIC: every note, not the first 5
        with open(os.environ['MCC_NOTE_FILE'], 'a') as f: f.write('%s\t%r\n' % (kind, detail))


def map_refs(tree, fn):
    """replace every (group, name) reference in place: fn(ref) -> new ref or None"""
    st = [tree]
    while st:
        v = st.pop()
        if isinstance(v, dict):
            for k, x in v.items():
                if isinstance(x, tuple) and len(x) == 2 and isinstance(x[0], str) and isinstance(x[1], str) and len(x[0]) == 4:
                    v[k] = fn(x)
                elif isinstance(x, (dict, list)):
                    st.append(x)
        elif isinstance(v, list):
            for k, x in enumerate(v):
                if isinstance(x, tuple) and len(x) == 2 and isinstance(x[0], str) and isinstance(x[1], str) and len(x[0]) == 4:
                    v[k] = fn(x)
                elif isinstance(x, (dict, list)):
                    st.append(x)


class Converter:
    def __init__(self, mcc_path, donor='sidewinder'):
        t0 = time.time()
        self.mcc = Cache(mcc_path)
        self.mcc_path = mcc_path
        self.mr = MccResources(self.mcc)
        self.S = Sources(donor)
        self.donor_path = self.S.order[0]
        self.donor = self.S.cache(self.donor_path)
        self.w = MapWriter(self.donor)
        self.sources = {}
        self.rb = ResourceBuilder(self.w, self.source(self.donor_path))
        self.subs = load_subs()
        self.removed = set(tuple(x.split('|', 1)) for x in json.load(open('/home/claude/mcc/substitutions.json')).get('remove', []))
        self.origin = {}        # (group, name) -> '360:path' | 'mcc'
        self.queue = collections.deque()
        self.shaders = shaders.ShaderMapper(self)
        self.alias = {}            # converted ref -> the MCC tag it is made from (halograms drawn as shaders)
        self.bump_detail_scale = {}  # bump detail bitmap variant -> the MCC shader's bump_detail_coefficient
        for d, src in self.DOUBLE_MULTIPLY_DECALS.items():      # decal bitmaps with their alpha test baked in
            if ('bitm', src) in self.mcc.index: self.alias[('bitm', d)] = ('bitm', src)
        self.sounds = sounds.SoundMerger(self)
        self.glow = terrainglow.TerrainGlow(self, note, map_refs)  # Halo Online's self-illuminated terrain
        self.tf = None
        if os.environ.get('MCC_TAG_FILES'):
            # MCC editing-kit tag files (Digsite's objects no MCC map has built): taken where neither the 360 maps
            # nor the MCC map have the tag, and built as tool builds them (tfconv)
            import tagfile, tfconv
            self.tf = tagfile.TagFiles(os.environ['MCC_TAG_FILES'])
            self.tfc = tfconv.TagFileConverter(self, note)
        self.ho = self.ho_scenario = self.ho_resources = None
        self.ho_alias = {}         # converted ref -> the Halo Online tag it is made from (the Anvil Chopper)
        self.ho_forced = set()     # refs made from Halo Online's tags whatever the 360 or MCC have of the name
        self.ho_chdt_spec = {}     # a variant's HUD -> what it needs beyond its base weapon's (ho_variant_weapon)
        self.ho_appearance = set()  # tags drawn as Halo Online draws them (ho_appearance_ref)
        if not hasattr(self, 'alias360'): self.alias360 = {}
        self.extra_forge_texts = {}   # Forge strings made here: name -> utf8 text per language
        self.forge_text_overrides = {}  # sandbox strings the donor has, with other text: name -> utf8 per language
        if os.environ.get('MCC_HO_TAGS'):
            # Halo Online's own tags (ElDewrito's tags.dat): the map's effect scenery is taken from them (ho_effects)
            import hocache, hores, tfconv
            # MCC_HO_PAK=<unpacked mod package folder> (scratch/pakinfo.py: tags_0.dat, names_0.json, resources.dat):
            # its tags over the base's, and its own resources (models and textures) read and built (tfconv)
            pak = os.environ.get('MCC_HO_PAK')
            self.ho = hocache.HoCache(os.environ['MCC_HO_TAGS'], os.environ['MCC_HO_NAMES'],
                                      os.environ.get('MCC_HO_STRINGS'),
                                      overlay=os.path.join(pak, 'tags_0.dat') if pak else None,
                                      overlay_names=os.path.join(pak, 'names_0.json') if pak else None)
            # MCC_HO_EXTRACT=<ho_resources_extract.bin>: Halo Online's own resources the additions need (the Power
            # Mauler's and the Anvil Chopper's models, the power variants' textures), copied out of its caches
            ext = os.environ.get('MCC_HO_EXTRACT')
            self.ho_resources = hores.Sources(hores.ResourceCache(os.path.join(pak, 'resources.dat')) if pak else None,
                                              hores.ExtractCache(ext) if ext else None) if pak or ext else None
            if getattr(self, 'tfc', None) is None: self.tfc = tfconv.TagFileConverter(self, note)
            scen = [k for k in self.mcc.index if k[0] == 'scnr'][0]
            if scen in self.ho.index:
                self.ho_scenario = self.ho.read_tag(self.ho.index[scen])
            else:
                note('Halo Online tags without this map', scen)
        print('loaded in %.1fs' % (time.time() - t0))

    def source(self, path):
        if path not in self.sources:
            self.sources[path] = Source(self.S.cache(path))
        return self.sources[path]

    # ---------------------------------------------------------------- deciding where a tag comes from
    # Vehicles with a snow variant (standard -> snow). The snow maps' Forge palettes use the snow ones, the others the
    # standard ones (forge_palette_360_only).
    SNOW_VEHICLES = {'objects\\vehicles\\warthog\\warthog': 'objects\\vehicles\\warthog\\warthog_snow',
                     'objects\\vehicles\\warthog\\warthog_gauss': 'objects\\vehicles\\warthog\\warthog_gauss_snow',
                     'objects\\vehicles\\mongoose\\mongoose': 'objects\\vehicles\\mongoose\\mongoose_snow',
                     'objects\\vehicles\\ghost\\ghost': 'objects\\vehicles\\ghost\\ghost_snow',
                     'objects\\vehicles\\scorpion\\scorpion': 'objects\\vehicles\\scorpion\\scorpion_snow'}
    SNOW_MAPS = {'s3d_turf', 's3d_waterfall'}
    # Tags no 360 map has, built from the 360 tag they are a variant of, with the fields MCC's own copy changes from
    # that tag's MCC copy (derived_tag). MCC's snow Gauss Warthog is its snow Warthog with the gauss model variant, as
    # retail's warthog_gauss is its warthog: the 360 Avalanche (sidewinder) has the snow model's gauss variant and the
    # snow Gauss turret.
    DERIVED = {('vehi', 'objects\\vehicles\\warthog\\warthog_gauss_snow'): ('vehi', 'objects\\vehicles\\warthog\\warthog_snow')}

    def want(self, ref, from_origin):
        """the (possibly substituted) reference to keep for `ref` seen in a tag of `from_origin`"""
        if ref is None: return None
        if ref in self.ho_forced: return ref      # the Forge palette's Halo Online objects, kept by their own name
        if ref[0] in ('chdt', 'chgd') and self.tf is not None and os.environ.get('MCC_ALPHA_HUD') \
                and (ref[0] == 'chdt' or os.environ.get('MCC_ALPHA_HUD_GLOBALS')) \
                and not ref[1].startswith('digsite\\'):
            # Playground's prerelease HUD: a retail HUD (ui\chud\<name>) replaced by Digsite's alpha HUD of that name
            alt = (ref[0], 'digsite\\ui\\chud\\alpha_hud\\' + ref[1].rpartition('\\')[2])
            if self.tf.exists(alt):
                if alt not in self.origin:
                    note('alpha HUD in place of the retail one', (ref[1], alt[1]))
                    self.add(alt, 'tagfile')
                return alt
        if ref in self.DERIVED and self.DERIVED[ref] in self.S.where:
            if ref not in self.origin: self.add(ref, 'derived')
            return ref
        g, n = ref
        if from_origin == 'ho':
            if g not in self.w.group_index:
                note('Halo Online tag of a group the 360 has not (reference dropped)', ref); return None
            if g in ('rmt2', 'pixl', 'vtsh'):
                return self.shaders.template_for(ref)
            if g in self.HO_VARIANT_SUBSTITUTED and ref not in self.S.where and ref in self.ho.index \
                    and (g == 'chdt' or not self.ho_own_resource(ref)):
                base = self.ho_variant_base(ref)
                if base is not None and g == 'chdt' and ref in self.ho_chdt_spec:
                    # the base weapon's HUD with what the variant needs more (its zoom levels' scope, a battery)
                    if ref not in self.origin:
                        self.alias360[ref] = base
                        self.add(ref, '360:' + self.S.where[base])
                        note('Halo Online variant HUD from its base weapon\'s (360), changed', (ref[1], base[1]))
                    return ref
                if base is not None:
                    if ref not in self.origin: note('Halo Online variant tag as its base weapon\'s (360)', (ref[1], base[1]))
                    ref = base; g, n = ref
            if g in ('snd!', 'lsnd') and ref not in self.S.where:
                note('Halo Online sound not converted (reference dropped)', ref); return None
            if g in ('mode', 'jmad') and ref not in self.S.where and ref in self.ho.index \
                    and self.ho_resources is not None and (g == 'jmad' or not self.ho_own_resource(ref)):
                # a Halo Online model whose geometry only Halo Online's own files have (a variant's Elite first-person
                # model and its low-detail model): left out (a weapon's first person takes its other model, ho_tag)
                note('Halo Online model or animations only Halo Online has (reference dropped)', ref); return None
            if g == 'bitm' and ref not in self.S.where and ref not in self.mcc.index and not self.ho_own_resource(ref):
                note('Halo Online bitmap only Halo Online has (reference dropped)', ref); return None
        if from_origin == 'mcc':
            if g == 'rmhg' and ref in self.mcc.index:
                # an MCC halogram the 360 can only draw with a shader template (shaders.halogram_as_shader)
                tree = self.mcc.read_tag(self.mcc.index[ref])
                pps = tree.get('ShaderProperties') or []
                if pps and self.shaders.halogram_as_shader(pps[0]['Template']) is not None:
                    self.alias[('rmsh', n)] = ref
                    g, ref = 'rmsh', ('rmsh', n)
            if ref in self.subs: n = self.subs[ref]; ref = (g, n)
            elif n in self.subs: n = self.subs[n]; ref = (g, n)
            if ref in self.removed: note('removed reference', ref); return None
            if g in ('rmt2', 'pixl', 'vtsh'):
                return self.shaders.template_for(ref)
            if g in ('snd!', 'lsnd') and ref not in self.S.where:
                note('MCC sound not converted yet (reference dropped)', ref); return None
        if g in DONOR_ONLY and g != 'scnr':
            k = [k for k in self.donor.index if k[0] == g]
            return k[0] if k else None
        if g in ('cmpu', 'rsod', 'Lbsp'):
            return None
        if ref not in self.origin:
            if g == 'bitm' and ref in self.mcc.index and self.stripped_in_every_360_map(ref) and self.mcc_has_pixels(ref):
                # Blam Mountain's mp_sand: its sand_color_overlay and sand_detail_bump are in Sandtrap (shrine) with
                # their pixels stripped, and no other 360 map has them. Kept empty, the base map's sampler was never
                # set and the shader read whatever the draw before had left there (the terrain's blend map: red and
                # green ground). The MCC map has the pixels.
                note('bitmap stripped in every 360 map (taken from MCC)', ref[1])
                self.add(ref, 'mcc')
                return ref
            if from_origin.startswith('360:'):
                path = from_origin[4:]
                if ref in self.S.cache(path).index:
                    self.add(ref, from_origin)
                else:
                    note('missing 360 dependency', (from_origin, ref)); return None
            else:
                p = self.S.where.get(ref)
                if p is not None: self.add(ref, '360:' + p)
                elif ref in self.mcc.index or ref in self.alias: self.add(ref, 'mcc')
                elif self.tf is not None and self.tf.exists(ref): self.add(ref, 'tagfile')
                elif self.ho is not None and ref in self.ho.index: self.add(ref, 'ho')
                else: note('missing MCC tag', ref); return None
        return ref

    def add(self, ref, origin):
        self.origin[ref] = origin
        self.w.add_tag(ref[0], ref[1], None)
        self.queue.append(ref)

    # ---------------------------------------------------------------- building
    def run(self, out):
        t0 = time.time()
        for i, g, n in self.donor.tags():
            if g in DONOR_ONLY and g not in ('scnr', 'zone', 'play'):
                self.add((g, n), '360:' + self.donor_path)
        scn = [k for k in self.mcc.index if k[0] == 'scnr'][0]
        # MCC_BASE_MAP=<360 map> (with MCC_BASE_NAME=<scenario tag name>, MCC_PLAYGROUND=<layout.json>): a map built on
        # a retail map's scenario instead of the MCC map's, under its own name, with the layout's objects (from the
        # MCC map) placed in it (playground_scenario). Digsite's Playground: Epitaph with Digsite's objects laid out.
        base = os.environ.get('MCC_BASE_MAP')
        if base:
            path = [p for p in self.S.order if os.path.basename(p) == base + '.map'][0]
            src = [k for k in self.S.cache(path).index if k[0] == 'scnr'][0]
            scn = ('scnr', os.environ.get('MCC_BASE_NAME', src[1]))
            self.alias360[scn] = src
            self.base_path = path
        self.scenario = scn
        self.sky_bitmaps = self.find_sky_bitmaps(scn) if not base else set()
        # per-bitmap caps above 512 that fit this map's memory budget (texbudget.py)
        caps = '/home/claude/mcc/texcaps/%s.json' % scn[1].split('\\')[-1]
        self.texture_caps = json.load(open(caps)) if os.path.exists(caps) else {}
        self.fp_bitmaps = self.first_person_weapon_bitmaps()
        self.rb.unsplit_owners = self.fp_bitmaps
        note('first-person weapon textures loaded whole with the map', len(self.fp_bitmaps))
        self.add(scn, '360:' + self.base_path if base else 'mcc')
        for g in ('zone', 'play'):
            k = [k for k in self.donor.index if k[0] == g][0]
            self.origin[k] = 'built'; self.w.add_tag(g, k[1], None)
        done = 0
        while self.queue:
            ref = self.queue.popleft()
            origin = self.origin[ref]
            try:
                tree = self.convert_tag(ref, origin)
            except Exception as e:
                import traceback
                note('conversion failed', (ref, origin, repr(e)[:200]))
                if LOG['conversion failed'] <= 3: traceback.print_exc()
                tree = None
            self.w.tags[self.w.tag_index[ref]][2] = tree
            done += 1
            if done % 2000 == 0: print('  %d tags (%d queued) %.0fs' % (done, len(self.queue), time.time() - t0))
        # drop tags that failed
        self.sounds.finish()
        failed = [t for t in self.w.tags if t[2] is None and t[0] not in ('zone', 'play')]
        for t in failed: note('tag dropped (not converted)', (t[0], t[1]))
        if failed:
            self.w.tags = [t for t in self.w.tags if t[2] is not None or t[0] in ('zone', 'play')]
            self.w.tag_index = {(t[0], t[1]): i for i, t in enumerate(self.w.tags)}
        self.finish_scripts()
        self.simulation_definition_table()
        bsps = [k for k in self.w.tag_index if k[0] == 'sbsp']
        z, p = self.rb.build_tags(len(self.w.tags), bsps, self.scenario[1])
        for path, parent in getattr(self.rb, 'unavailable', []):
            note('resource in campaign.map (no copy of it; dropped)', parent)
        scnr = self.w.tags[self.w.tag_index[self.scenario]][2]
        if os.environ.get('MCC_MAP_ID'):            # a map id of our own (Digsite's maps carry 0, or a retail map's)
            scnr['MapId'] = int(os.environ['MCC_MAP_ID'])
        if scnr.get('MapType') != 1:                 # a campaign scenario (Digsite's E3 2006, High Charity prototype)
            note('campaign scenario made a multiplayer one', scnr.get('MapType'))
            scnr['MapType'] = 1
        self.prediction_tables(z)
        z['MapId'] = scnr['MapId']                 # the zone tag names its map (it came from the donor's)
        z['CampaignId'] = scnr.get('CampaignId', -1)
        for k, i in self.w.tag_index.items():
            if k[0] == 'zone': self.w.tags[i][2] = z
            if k[0] == 'play': self.w.tags[i][2] = p
        self.coll_model_datums()
        self.copy_locale()
        info = self.w.write(out, header_patch=self.rb.precache_header_patch, map_name=os.path.basename(self.scenario[1]),
                            scenario_path=self.scenario[1])
        print('wrote %s: %d bytes, %d tags, %.0fs' % (out, info['size'], len(self.w.tags), time.time() - t0))
        for k, v in sorted(LOG.items()): print('  %-34s %6d  %s' % (k, v, EXAMPLES.get(k, [])[:3]))
        return info

    def copy_locale(self):
        """the donor's text (its matg language packs point into its locale section), with the Forge palette names
        the donor's sandbox strings lack (forgetext.py)"""
        unic = {k[1]: self.w.tags[i][2] for k, i in self.w.tag_index.items() if k[0] == 'unic'}
        matg = next(self.w.tags[i][2] for k, i in self.w.tag_index.items() if k[0] == 'matg')
        scnr = self.w.tags[self.w.tag_index[self.scenario]][2]
        renamed = [x for m, x in STRING_RENAMES if m == os.path.basename(self.mcc_path)]
        if forgetext.SANDBOX in unic or renamed:
            names = []
            for key in [k for k in scnr if k.startswith('Sandbox') and isinstance(scnr[k], list)]:
                for e in scnr[key]:
                    n = e['Name'] if isinstance(e['Name'], str) else self.mcc.sid_str(e['Name'])
                    if n and n not in names: names.append(n)
            paths = [p for p in self.S.order if not os.path.basename(p)[0].isdigit()]
            texts = dict(forgetext.source_texts(paths))
            texts.update(self.extra_forge_texts)
            names += [n for n in self.extra_forge_texts if n not in names]
            self.w.locale = forgetext.add_names(self.donor, unic, matg, self.w.sids.value, names, texts, note, renamed,
                                                overrides=self.forge_text_overrides)
            return
        c = self.donor
        laddr = struct.unpack_from('>I', c.m, 0x47c + 24)[0]
        loff = (laddr + struct.unpack_from('>I', c.m, 0x46c + 12)[0]) & 0xffffffff
        lsize = struct.unpack_from('>I', c.m, 0x480 + 24)[0]
        self.w.locale = bytes(c.m[loff:loff + lsize])
        for k, i in self.w.tag_index.items():
            if k[0] == 'matg':
                for lp in self.w.tags[i][2]['LanguagePacks']:
                    for f in ('LocaleIndexTableAddress', 'LocaleDataIndexAddress'):
                        if lp[f]: lp[f] = 0x30000000 + (lp[f] - laddr)

    @staticmethod
    def resource_references(tree):
        """the dicts holding a Gen3ResourceID in a tag tree, in a fixed (depth-first, field) order"""
        out = []
        def walk(v):
            if isinstance(v, dict):
                if 'Gen3ResourceID' in v and isinstance(v['Gen3ResourceID'], tuple):
                    out.append(v); return
                for x in v.values(): walk(x)
            elif isinstance(v, list):
                for x in v: walk(x)
        walk(tree)
        return out

    @staticmethod
    def stripped(src, d):
        """a resource the 360 map left empty (no type, data or pages): retail strips a tag's resource from a map that
        never loads it, though the tag is there"""
        e = src.zone['TagResources'][d & 0xffff]
        if e['ResourceTypeIndex'] < 0 and e['SegmentIndex'] < 0 and e['DefinitionDataLength'] == 0:
            return True
        # a section with no pages: the resource's data is somewhere this map does not hold (030_outskirts and 110_hc
        # keep sparks_cov_large's sound data outside the map). Copied as it was, the game found no page for it and
        # crashed reading it (get_location of a null page element) when an effect on Skybridge played the sound.
        if e['SegmentIndex'] >= 0:
            sec = src.play['Sections'][e['SegmentIndex']]
            return sec['RequiredPageIndex'] < 0 and sec['OptionalPageIndex'] < 0
        return False

    def stripped_in_every_360_map(self, ref):
        """True when some 360 map has the tag and every one that has it strips one of its resources"""
        found = False
        for path in self.S.order:
            oc = self.S.cache(path)
            if ref not in oc.index: continue
            tree = oc.read_tag(oc.index[ref])
            refs = self.resource_references(tree) if tree is not None else []
            src = self.source(path)
            if not any(v['Gen3ResourceID'][0] != 0xffffffff and self.stripped(src, v['Gen3ResourceID'][0]) for v in refs):
                return False
            found = True
        return found

    def mcc_has_pixels(self, ref):
        """the MCC map holds every image's pixels of bitmap `ref`"""
        t = self.mcc.read_tag(self.mcc.index[ref])
        hw = t.get('HardwareTextures', []) if t is not None else []
        if not hw: return False
        for h in hw:
            d = h['Gen3ResourceID'][0]
            if d == 0xffffffff or not self.mr.definition(d) or self.mr.entry(d)['SegmentIndex'] < 0:
                return False
        return True

    def restore_stripped_resources(self, ref, path, tree):
        """Takes a resource stripped from the tag's source map from another 360 map that has the same tag with that
        resource (same position among the tag's resource references), copied now; the reference then reads as done
        for remap_tree. Icebox crashed drawing snowbound's icicle_06_inch, taken from chill.map, which strips it."""
        src = self.source(path)
        refs = self.resource_references(tree)
        todo = [i for i, v in enumerate(refs) if v['Gen3ResourceID'][0] != 0xffffffff
                and self.stripped(src, v['Gen3ResourceID'][0])]
        if not todo: return
        for other in self.S.order:
            if other == path or not todo: continue
            oc = self.S.cache(other)
            if ref not in oc.index: continue
            otree = oc.read_tag(oc.index[ref])
            orefs = self.resource_references(otree) if otree is not None else []
            if len(orefs) != len(refs): continue
            osrc = self.source(other)
            for i in list(todo):
                d = orefs[i]['Gen3ResourceID'][0]
                if d == 0xffffffff or self.stripped(osrc, d) or not self.rb.resource_available(osrc, d & 0xffff):
                    continue
                refs[i]['Gen3ResourceID'] = (self.rb.copy_resource(osrc, d & 0xffff),)
                refs[i]['_restored'] = True
                note('stripped resource taken from another map', (ref, os.path.basename(other)))
                todo.remove(i)
        for i in todo:
            e = src.zone['TagResources'][refs[i]['Gen3ResourceID'][0] & 0xffff]
            if e['SegmentIndex'] >= 0:
                # a section with no pages in every map that has the tag (sparks_cov_large_loop's sound): no resource
                # at all, which the game reads as nothing to load (submit_resource_read of -1), where a section
                # without pages crashed it
                refs[i]['Gen3ResourceID'] = (0xffffffff,)
                refs[i]['_restored'] = True
                note('resource with no pages in any map (dropped)', (ref, os.path.basename(path)))
                continue
            # stripped in every map (e.g. the debug monochrome_alpha_grid): kept as the empty entry retail has
            note('stripped resource with no other source (kept empty, as retail)', (ref, os.path.basename(path)))

    def convert_tag(self, ref, origin):
        g, n = ref
        if origin == 'derived':
            return self.derived_tag(ref)
        if origin == 'glow':
            return self.glow.shader(ref)
        if origin == 'ho':
            return self.ho_tag(ref)
        if origin.startswith('360:'):
            path = origin[4:]
            c = self.S.cache(path)
            src = getattr(self, 'alias360', {}).get(ref, ref)
            tree = c.read_tag(c.index[src])
            if tree is None: return None
            self.restore_stripped_resources(src, path, tree)
            self.rb.remap_tree(self.source(path), tree)
            if ref == self.scenario and os.environ.get('MCC_PLAYGROUND'):
                self.playground_scenario(tree, os.environ['MCC_PLAYGROUND'])
            if ref in self.HO_VARIANT_MENUS and self.ho_variants_wanted():
                self.ho_variant_menu(ref, tree)
            if g == 'chdt' and ref in getattr(self, 'ho_chdt_spec', {}) and ref in self.alias360:
                self.ho_variant_hud(ref, tree, self.ho_chdt_spec[ref])
            if g == 'bitm':
                for k, hwt in enumerate(tree.get('HardwareTextures', [])):
                    if hwt['Gen3ResourceID'][0] in getattr(self.rb, 'unsplit', ()) and k < len(tree['Images']):
                        tree['Images'][k]['XboxFlags'] &= ~32          # no high-res level apart
                        tree['Images'][k]['HighResPixelsSize'] = 0
            if g == 'snd!' and path != self.donor_path:
                self.sounds.merge(path, tree)
            if g == 'effg':
                self.mcc_effect_budgets(tree)
            self.tag_patches(ref, tree)
            map_refs(tree, lambda r: self.want(r, origin))
            return tree
        if origin == 'tagfile':
            return self.tagfile_tag(ref)
        # MCC
        tree = self.mcc.read_tag(self.mcc.index[self.alias.get(ref, ref)])
        if tree is None:
            note('MCC group without layout', g); return None
        self.tag_patches(ref, tree)
        if g == 'phmo':
            self.phmo_mopp_headers(ref, tree)
        handler = getattr(self, 'mcc_' + g.replace(' ', '_').replace('!', '_'), None)
        if g.startswith('rm') and g not in ('rmt2', 'rmdf', 'rmop'):
            handler = self.shaders.convert
        self.clear_undefined_blocks(ref, tree)
        if g in EMBEDDED_RENDER_METHOD_GROUPS:
            # the render methods inside: their parameters re-routed by name to the 360 template the MCC template maps
            # to, as a shader tag's are. Left as MCC had them, a particle whose template the 360 lacks kept MCC's
            # parameter order under another template (the dripping water on Diamondback and Sky Bridge), and every
            # one kept MCC's register routing.
            for rm in shaders.render_methods_in(tree):
                if any(m in self.mcc_path and r == ref for m, r in EMBEDDED_RENDER_METHOD_KEEP):
                    note('render method inside kept as MCC has it', ref); break
                self.shaders.convert(ref, rm)
        if handler is not None:
            tree = handler(ref, tree)
        else:
            self.drop_mcc_resources(ref, tree)
        if tree is not None:
            map_refs(tree, lambda r: self.want(r, 'mcc'))
        return tree

    def tagfile_tag(self, ref):
        """a tag from the MCC tag files (MCC_TAG_FILES), built as tool builds it where its tag file holds source data"""
        g = ref[0]
        tree = self.tf.read_tag(self.tf.index[ref])
        if tree is None:
            note('tag file not read (left out)', ref); return None
        self.clear_undefined_blocks(ref, tree)
        if g == 'bitm': tree = self.tfc.bitm(ref, tree)
        elif g == 'mode': tree = self.tfc.mode(ref, tree)
        elif g.startswith('rm') and g not in ('rmt2', 'rmdf', 'rmop'): tree = self.tfc.shader(ref, tree)
        elif g == 'jmad': tree = self.tfc.jmad(ref, tree)
        else:
            if g in ('bipd', 'vehi', 'weap', 'eqip', 'bloc', 'scen', 'proj', 'mach', 'ctrl', 'crea', 'term', 'gint'):
                tree = self.tfc.object(ref, tree)
            if g in ('hlmt', 'bipd', 'phmo', 'chdt', 'coll', 'chgd', 'vehi'): tree = getattr(self.tfc, g)(ref, tree)
            self.drop_mcc_resources(ref, tree)
        if tree is not None:
            map_refs(tree, lambda r: self.want(r, 'tagfile'))
        return tree

    def playground_scenario(self, t, layout_path):
        """a retail scenario emptied of its weapons, equipment, vehicles and bipeds, with the layout's objects placed
        instead: {"objects": [{"tag": [group, name], "pos": [x, y, z], "yaw": degrees}, ...]}. Each object's palette
        entry and placement are made here (block by its group); its tags come from the MCC map."""
        import math
        layout = json.load(open(layout_path))
        blocks = {'bipd': ('Bipeds', 'BipedPalette', 0), 'vehi': ('Vehicles', 'VehiclePalette', 1),
                  'weap': ('Weapons', 'WeaponPalette', 2), 'eqip': ('Equipment', 'EquipmentPalette', 3)}
        template = t['Weapons'][0] if t.get('Weapons') else None
        crate_template = t['Crates'][0] if t.get('Crates') else None
        for block, pal, _ in blocks.values():
            t[block] = []
        # crates (the med kit) are added to the map's own, which are its furniture
        blocks['bloc'] = ('Crates', 'CratePalette', 10)
        unique = 0x44000000
        for o in layout['objects']:
            ref = tuple(o['tag'])
            if ref not in self.mcc.index and not (self.tf is not None and self.tf.exists(ref)):
                note('Playground object in neither the MCC map nor the tag files (left out)', ref); continue
            block, pal, otype = blocks[ref[0]]
            palette = t.setdefault(pal, [])
            idx = next((i for i, e in enumerate(palette) if e.get('Object') == ref), None)
            if idx is None:
                palette.append({'Object': ref, 'Padding': b'\0' * 32}); idx = len(palette) - 1
            e = copy.deepcopy(crate_template if ref[0] == 'bloc' else template) or {}
            if o.get('variant'): e['Variant'] = o['variant']
            e.update(PaletteIndex=idx, NameIndex=-1, Position=tuple(o['pos']),
                     Rotation=(math.radians(o.get('yaw', 0.0)), 0.0, 0.0), UniqueHandle=(unique,),
                     ObjectType={'Halo3Retail': otype}, OriginBspIndex=-1, EditorFolder=-1)
            unique += 1
            if ref[0] == 'weap':
                e.update(RoundsLeft=0, RoundsLoaded=0, WeaponFlags=4)
            if ref[0] in ('vehi', 'bipd'):
                for k in ('RoundsLeft', 'RoundsLoaded', 'WeaponFlags'): e.pop(k, None)
                e.update(BodyVitalityFraction=0.0, Flags=0)
            if ref[0] == 'bloc':
                pass                               # as the map's own crates
            elif ref[0] == 'bipd':
                e.pop('Multiplayer', None)
            elif 'Multiplayer' in e:
                e['Multiplayer'] = dict(e['Multiplayer'], EngineFlags=0 if ref[0] == 'vehi' else e['Multiplayer']['EngineFlags'],
                                        QuotaMinimum=0, QuotaMaximum=1 if ref[0] == 'vehi' else e['Multiplayer']['QuotaMaximum'],
                                        SpawnTime=30, AbandonTime=0)
            t[block].append(e)
            self.want(ref, 'mcc')                  # from the MCC map (a 360 scenario's references are looked up there)
            note('Playground object placed', (ref[1], o['pos']))
        # TESTING ONLY (MCC_PLAYGROUND_TEST_SPAWN=x,y,z,yaw): every respawn point moved there, to look at the layout
        test = os.environ.get('MCC_PLAYGROUND_TEST_SPAWN')
        if test:
            x, y, z, yaw = (float(v) for v in test.split(','))
            spal = t.get('SceneryPalette', [])
            for e in t.get('Scenery', []):
                obj = spal[e['PaletteIndex']]['Object'] if 0 <= e['PaletteIndex'] < len(spal) else None
                if obj and 'spawn_point' in obj[1]:
                    e['Position'] = (x, y, z); e['Rotation'] = (math.radians(yaw), 0.0, 0.0)
            note('TEST respawn points moved', test)

    def coll_model_datums(self):
        """A collision model's BSP physics (its geometry shapes) name its model by datum (GeometryShape 'Model', a raw
        tag index, not a reference): the game takes the surfaces' materials from that model's (hlmt) materials. Each
        source map's datum names a tag of that map, so copied as it was it named another tag of this one: something
        touching Diamondback's cracks (crack_01) read a non-model as the model and crashed (flipping an Anti-Air
        Wraith there). Set to the datum here of the model that uses the collision model (of its name when several
        do), and none (-1) where no model here uses it."""
        users = collections.defaultdict(list)
        for i, (g, n, tree) in enumerate(self.w.tags):
            if g == 'hlmt' and tree:
                cm = tree.get('CollisionModel')
                if isinstance(cm, tuple) and cm[0] == 'coll':
                    users[cm[1]].append((n, i))

        def shapes(v):
            if isinstance(v, dict):
                gs = v.get('GeometryShape')
                if isinstance(gs, dict) and 'Model' in gs:
                    yield gs
                for x in v.values():
                    yield from shapes(x)
            elif isinstance(v, list):
                for x in v:
                    yield from shapes(x)
        for g, n, tree in self.w.tags:
            if g != 'coll' or not tree:
                continue
            us = users.get(n, [])
            pick = next((i for un, i in us if un == n), us[0][1] if us else None)
            datum = self.w.datum(pick) if pick is not None else 0xffffffff
            for gs in shapes(tree):
                if gs['Model'] in (0xffffffff, -1) or gs['Model'] == datum:
                    continue
                gs['Model'] = datum
                note('collision model geometry shapes given their model here', (n, '%08x' % datum))

    def phmo_mopp_headers(self, ref, tree):
        """a physics model's MOPP codes (its mopp shapes'): MCC writes their hkpMoppCode headers 64-bit little-endian,
        and the game read garbage sizes and offsets from them, so nothing collided with the shapes under a mopp (Sky
        Bridge's red and blue containers). The headers are rewritten in the 360's layout (build360), the code kept."""
        md = tree.get('MoppData')
        if not md: return
        new = build360.convert_mopp_code_sequence(bytes(md), size_and_flags=0)
        if new != bytes(md):
            tree['MoppData'] = new
            note('physics model MOPP code headers in the 360 layout', ref)

    def tag_patches(self, ref, tree):
        """TAG_PATCHES: this map's changes to an MCC tag (string ids of seats, the vehicles a model's variant carries)"""
        for m, r, path, value in TAG_PATCHES:
            if m != os.path.basename(self.mcc_path) or r != ref: continue
            node = tree
            for key in path[:-1]:
                node = node[key]
            if isinstance(value, tuple) and len(value) == 2 and value[0] in ('vehi', 'weap', 'eqip', 'scen'):
                if value not in self.mcc.index:
                    self.alias[value] = ALIASED_TAGS[value]     # a copy of an MCC tag under its own name
            node[path[-1]] = value
            note('tag changed for this map', (ref[1], path[-1], value))

    def mcc_effect_budgets(self, tree):
        """effect globals' holdbacks (how many particle systems, locations, emitters... may live at once, by priority)
        as MCC's map has them: MCC raised the particle systems' to 576 (448 at the lowest priority) from the 360's
        320 (192), and its maps place for it: Diamondback's effect scenery alone runs 177 systems, past which the 360's
        budget left effects unmade by creation order (the engine holds 576 on PC 64-bit)"""
        i = self.mcc.index.get(('effg', 'globals\\effect_globals'))
        if i is None: return
        m = self.mcc.read_tag(i).get('Holdbacks', [])
        h = tree.get('Holdbacks', [])
        for a, b in zip(h, m):
            if a['HoldbackType'] != b['HoldbackType']: continue
            if a['OverallBudget'] != b['OverallBudget'] or [p['CountAvailableAtThisPriority'] for p in a['PriorityLevels']] != [p['CountAvailableAtThisPriority'] for p in b['PriorityLevels']]:
                note('effect budget as MCC has it', (a['HoldbackType'], a['OverallBudget'], b['OverallBudget']))
                a['OverallBudget'] = b['OverallBudget']
                for pa, pb in zip(a['PriorityLevels'], b['PriorityLevels']):
                    pa.update({k: pb[k] for k in ('AbsoluteCount', 'RelativePercentage', 'CountAvailableAtThisPriority')})

    def ho_tag(self, ref):
        """a Halo Online tag (ElDewrito's tags.dat), read by TagTool's HaloOnlineED layouts and written as the 360's by
        field name: the effects, particles and light volumes of Halo Online's effect scenery (ho_effects). Its render
        methods convert as MCC's do when the 360 lacks their template; references go to the 360's tag of the name,
        else MCC's, else Halo Online's."""
        src = self.ho_alias.get(ref, ref)
        tree = self.ho.read_tag(self.ho.index[src])
        if tree is None:
            note('Halo Online group without layout', ref[0]); return None
        i = self.ho.index[src]
        if ref[0] == 'mode' and self.ho_resources is not None:
            if not self.tfc.ho_geometry(ref, tree['Geometry'], self.ho.data(i), self.ho_resources):
                note('Halo Online model without its resource (left empty)', ref[1])
        if ref[0] == 'bitm':
            if not self.ho_bitmap_pixels(ref, tree, self.ho.data(i)):
                note('Halo Online bitmap without its resource (placeholder)', ref[1])
            tree = self.tfc.bitm(ref, tree)
        self.clear_undefined_blocks(ref, tree)
        self.ho_object_types(tree)
        self.ho_versioned_fields(ref, tree)
        if ref[0] == 'weap' and self.ho_variant_base(ref) is not None:
            self.ho_variant_weapon(ref, tree)
        for rm in shaders.render_methods_in(tree):
            if any(pp['Template'] and pp['Template'] not in self.S.where and pp['Template'] in self.ho.index
                   for pp in rm['ShaderProperties']):
                self.shaders.convert(ref, rm, origin='ho')
        self.tag_patches(ref, tree)
        if ref in self.ho_appearance:
            map_refs(tree, self.ho_appearance_ref)
        map_refs(tree, lambda r: self.want(r, 'ho'))
        if ref[0] == 'weap' and tree.get('FirstPerson'):
            self.ho_first_person(ref, tree)
        note('Halo Online tag', ref)
        return tree

    # Halo Online tags of these groups whose resources only Halo Online's own files have (a weapon variant's model,
    # sounds, animations, its firing and impact effects with their sounds): its base weapon's 360 tag instead
    HO_VARIANT_SUBSTITUTED = ('mode', 'snd!', 'lsnd', 'effe', 'bitm', 'jmad', 'hlmt', 'coll', 'phmo', 'chdt')
    HO_VARIANT_SUFFIXES = ('_accuracy', '_ammo', '_damage', '_power', '_range', '_rof')

    def ho_variant_base(self, ref):
        """the 360 tag of a Halo Online variant tag's base weapon (objects\\weapons\\pistol\\excavator_power\\
        excavator_power -> ...\\excavator\\excavator), or None"""
        import re
        n = ref[1]
        base = re.sub(r'(_(accuracy|ammo|damage|power|range|rof))(?=\\|$)', '', n)
        base = re.sub(r'_v\d+(?=\\|$)', '', base)
        cand = (ref[0], base)
        if cand not in self.S.where and ref[0] == 'chdt':
            cand = (ref[0], base.replace('covenant_carbine', 'carbine'))     # the 360's carbine HUD's name
        return cand if base != n and cand in self.S.where else None

    def ho_bitmap_pixels(self, ref, tree, tagdata):
        """a Halo Online bitmap's pixels (each image's resource: its whole mip chain, as a tag file's processed pixel
        data holds them) from the mod package's resources; False when they are not there"""
        import hores
        if self.ho_resources is None: return False
        pix, ok = bytearray(), True
        for k, img in enumerate(tree['Images']):
            hw = tree['HardwareTextures'][k] if k < len(tree.get('HardwareTextures', [])) else {}
            ptr = hw.get('HaloOnlinePageableResource')
            data = None
            if ptr:
                page, _ = hores.pageable(tagdata, ptr)
                if self.ho_resources.has(page):
                    data = self.ho_resources.get(page)
            if data is None: ok = False; data = b''
            img['PixelDataOffset'], img['PixelDataSize'] = len(pix), len(data)
            pix += data
        tree['ProcessedPixelData'] = bytes(pix)
        return ok

    # ------------------------------------------------------------ Halo Online weapon variants (asked for, 2026-12-06)
    # The seven Halo Online maps' Forge palettes gain a Weapon Variants tab: Halo Online's variants of the weapons
    # Halo 3 has, under their Halo Online names (its sandbox strings), with the mod package's coloured models
    # (MCC_HO_PAK) and the base weapon's HUD; the Mauler's from Halo Online's tags with the 360's model. The palette
    # entry's first spare word marks a variant (the game's sandbox menu, gui_screen_sandbox_menu.cpp). Vehicles: the
    # AA Wraith after the Wraith on maps whose palette has it. (The tab and the variants were taken out at the user's
    # request on 2026-12-07, and put back at the user's request on 2026-12-13, without the Anvil Chopper.)
    HO_VARIANT_MAPS = {'s3d_turf', 's3d_reactor', 's3d_edge', 's3d_avalanche', 's3d_waterfall', 's3d_sky_bridgenew',
                       's3d_lockout'}
    HO_WEAPON_VARIANTS = [   # (Halo Online weapon, base weapon's palette name, Halo Online string id, its text)
        ('objects\\weapons\\rifle\\assault_rifle_damage\\assault_rifle_damage', 'assault_rifle', 'assault_rifle_v2', 'Assault Rifle DMG'),
        ('objects\\weapons\\rifle\\assault_rifle_rof\\assault_rifle_rof', 'assault_rifle', 'assault_rifle_v3', 'Assault Rifle ROF'),
        ('objects\\weapons\\rifle\\assault_rifle_accuracy\\assault_rifle_accuracy', 'assault_rifle', 'assault_rifle_v5', 'Assault Rifle ACC'),
        ('objects\\weapons\\rifle\\assault_rifle_power\\assault_rifle_power', 'assault_rifle', 'assault_rifle_v6', 'Assault Rifle PWR'),
        ('objects\\weapons\\rifle\\battle_rifle_rof\\battle_rifle_rof', 'battle_rifle', 'battle_rifle_v1', 'Battle Rifle ROF'),
        ('objects\\weapons\\rifle\\battle_rifle_accuracy\\battle_rifle_accuracy', 'battle_rifle', 'battle_rifle_v2', 'Battle Rifle ACC'),
        ('objects\\weapons\\rifle\\battle_rifle_ammo\\battle_rifle_ammo', 'battle_rifle', 'battle_rifle_v3', 'Battle Rifle MAG'),
        ('objects\\weapons\\rifle\\battle_rifle_damage\\battle_rifle_damage', 'battle_rifle', 'battle_rifle_v4', 'Battle Rifle DMG'),
        ('objects\\weapons\\rifle\\battle_rifle_range\\battle_rifle_range', 'battle_rifle', 'battle_rifle_v5', 'Battle Rifle RNG'),
        ('objects\\weapons\\rifle\\battle_rifle_power\\battle_rifle_power', 'battle_rifle', 'battle_rifle_v6', 'Battle Rifle PWR'),
        ('objects\\weapons\\rifle\\smg\\smg_rof', 'smg', 'smg_v1', 'SMG ROF'),
        ('objects\\weapons\\rifle\\smg\\smg_accuracy', 'smg', 'smg_v2', 'SMG ACC'),
        ('objects\\weapons\\rifle\\smg\\smg_damage', 'smg', 'smg_v4', 'SMG DMG'),
        ('objects\\weapons\\rifle\\smg\\smg_power', 'smg', 'smg_v6', 'SMG PWR'),
        ('objects\\weapons\\pistol\\magnum\\magnum_damage', 'magnum', 'magnum_v2', 'Magnum DMG'),
        ('objects\\weapons\\pistol\\magnum\\magnum_power', 'magnum', 'magnum_v3', 'Magnum PWR'),
        ('objects\\weapons\\rifle\\covenant_carbine_rof\\covenant_carbine_rof', 'covenant_carbine', 'covenant_carbine_v1', 'Covenant Carbine ROF'),
        ('objects\\weapons\\rifle\\covenant_carbine_ammo\\covenant_carbine_ammo', 'covenant_carbine', 'covenant_carbine_v2', 'Covenant Carbine MAG'),
        ('objects\\weapons\\rifle\\covenant_carbine_range\\covenant_carbine_range', 'covenant_carbine', 'covenant_carbine_v3', 'Covenant Carbine RNG'),
        ('objects\\weapons\\rifle\\covenant_carbine_damage\\covenant_carbine_damage', 'covenant_carbine', 'covenant_carbine_v4', 'Covenant Carbine DMG'),
        ('objects\\weapons\\rifle\\covenant_carbine_accuracy\\covenant_carbine_accuracy', 'covenant_carbine', 'covenant_carbine_v5', 'Covenant Carbine ACC'),
        ('objects\\weapons\\pistol\\excavator_power\\excavator_power', 'excavator', 'excavator_v3', 'Mauler PWR'),
    ]
    HO_VEHICLES = [   # (Halo Online vehicle, the tag made, base vehicle's palette name, string id, text)
        ('objects\\vehicles\\wraith\\wraith_anti_air', 'objects\\vehicles\\wraith\\wraith_anti_air', 'wraith',
         'aa_wraith', 'Anti-Air Wraith'),
    ]
    HO_VARIANT_CATEGORY = 'category_weapon_variants'
    HO_VARIANT_MENUS = {('dsrc', 'ui\\halox\\sandbox_ui\\categories'),
                        ('scn3', 'ui\\halox\\sandbox_ui\\sandbox_object_creation_menu'),
                        ('scn3', 'ui\\halox\\sandbox_ui\\sandbox_object_creation_menu_splitscreen')}

    # DamageReportingType: Halo 3's and Halo Online's (TagTool, Damage/DamageReportingType.cs)
    H3_DAMAGE_REPORTING = ('Guardians FallingDamage GenericCollision GenericMelee GenericExplosion Magnum PlasmaPistol '
                           'Needler Mauler SMG PlasmaRifle BattleRifle Carbine Shotgun SniperRifle BeamRifle AssaultRifle '
                           'Spiker FuelRodCannon MissilePod RocketLauncher SpartanLaser BruteShot Flamethrower SentinelGun '
                           'EnergySword GravityHammer FragGrenade PlasmaGrenade SpikeGrenade FirebombGrenade Flag Bomb '
                           'BombExplosion Ball MachinegunTurret PlasmaCannon PlasmaMortar PlasmaTurret Banshee Ghost '
                           'Mongoose Scorpion ScorpionGunner Spectre SpectreGunner Warthog WarthogGunner '
                           'WarthogGaussTurret Wraith WraithGunner Tank Chopper Hornet Mantis Prowler SentinelBeam '
                           'SentinelRPG Teleporter Tripmine ElephantTurret').split()
    HO_DAMAGE_REPORTING = ('GuardiansUnknown Guardians FallingDamage GenericCollision ArmorLockCrush GenericMelee '
                           'GenericExplosion Magnum PlasmaPistol Needler Mauler SMG PlasmaRifle BattleRifle Carbine Shotgun '
                           'SniperRifle BeamRifle AssaultRifle Spiker FuelRodCannon MissilePod RocketLauncher SpartanLaser '
                           'BruteShot Flamethrower SentinelGun EnergySword GravityHammer FragGrenade PlasmaGrenade '
                           'SpikeGrenade FirebombGrenade Flag Bomb BombExplosion Ball MachinegunTurret PlasmaCannon '
                           'PlasmaMortar PlasmaTurret ShadeTurret Banshee Ghost Mongoose Scorpion ScorpionGunner Spectre '
                           'SpectreGunner Warthog WarthogGunner WarthogGaussTurret Wraith WraithGunner Tank Chopper Hornet '
                           'Mantis Prowler SentinelBeam SentinelRPG Teleporter Tripmine DMR').split()

    def ho_versioned_fields(self, ref, tree):
        """fields TagTool reads under a version's name, as the 360's layout names them (written by field name, a
        Halo Online name left them 0): weapon flags (Halo Online dropped bit 27, the old dual-fire error code), barrel
        flags (it dropped bit 13, fires locked projectiles), damage reporting types (Halo Online's enum has three more)"""
        def damage(v):
            name = self.HO_DAMAGE_REPORTING[v] if 0 <= v < len(self.HO_DAMAGE_REPORTING) else None
            return self.H3_DAMAGE_REPORTING.index(name) if name in self.H3_DAMAGE_REPORTING else 2   # generic collision
        def barrel(v):
            out = v & 0x1fff
            for a, b in ((13, 14), (14, 15), (15, 16), (19, 18)):
                if v & (1 << a): out |= 1 << b
            return out
        st = [(None, tree)]
        while st:
            key, v = st.pop()
            if isinstance(v, dict):
                if set(v) == {'NewFlags'}:
                    x = v.pop('NewFlags'); v['OldFlags'] = (x & 0x7ffffff) | ((x & ~0x7ffffff) << 1) & 0xffffffff
                    continue
                if set(v) == {'HaloOnline'}:
                    x = v.pop('HaloOnline')
                    if key == 'Flags': v['Halo3'] = barrel(x)
                    elif key and key.endswith('DamageReportingType'): v['Halo3Retail'] = damage(x)
                    else: note('Halo Online versioned field left as it is', (ref[0], key)); v['HaloOnline'] = x
                    continue
                st.extend((k, x) for k, x in v.items() if isinstance(x, (dict, list)))
            elif isinstance(v, list):
                st.extend((key, x) for x in v if isinstance(x, (dict, list)))

    def ho_variant_weapon(self, ref, tree):
        """a weapon variant against its base weapon (the 360's): its messages the base's (the pickup prompt and its
        weapon glyph are the 360's strings; Halo Online's own are not in the map), the weapon type Halo Online added
        (assault rifle, battle rifle, ...) none, and every sound or effect only Halo Online's files have the base's at
        the same place (the SMG variants' firing effects); what its HUD needs beyond the base's"""
        base = self.ho_variant_base(ref)
        c = self.S.cache(self.S.where[base])
        b = c.read_tag(c.index[base])
        for k in b:
            if k.endswith('Message') and isinstance(b[k], str): tree[k] = b[k]
        if tree.get('WeaponType', 0) > 7: tree['WeaponType'] = 0
        wf, bf = tree.get('WeaponFlags'), b.get('WeaponFlags')
        if isinstance(wf, dict) and isinstance(bf, dict) and 'OldFlags' in wf:
            wf['OldFlags'] |= bf.get('OldFlags', 0) & (1 << 27)     # the old dual-fire error code: Halo Online has none
        for tr in tree.get('Triggers', []):
            # Halo Online's ROF battle rifle: latch-rocketlauncher with no tracking, its primary barrel automatic, its
            # secondary the burst; Halo 3's latch-rocketlauncher fires a player's primary barrel only on a release
            # before tracking ends (held, nothing), its latch-zoom the primary unzoomed and the secondary zoomed, as
            # Halo Online's rifle fires (automatic, the burst zoomed in)
            if tr.get('Behavior') == 5 and not tree.get('TrackingType'):
                tr['Behavior'] = 4; note('weapon variant trigger latch-rocketlauncher as latch-zoom', ref[1])
        filled = []
        def is_ref(x): return isinstance(x, tuple) and len(x) == 2 and isinstance(x[0], str) and len(x[0]) == 4
        def fill(v, bv, path):
            if isinstance(v, dict) and isinstance(bv, dict):
                for k in v:
                    if k not in bv: continue
                    x = v[k]
                    if is_ref(x) and x[0] in ('snd!', 'lsnd', 'effe') and x not in self.S.where \
                            and self.ho_variant_base(x) is None and is_ref(bv[k]) and bv[k][0] == x[0]:
                        v[k] = bv[k]; filled.append((path + '.' + k, x[1]))
                    else:
                        fill(x, bv[k], path + '.' + k)
            elif isinstance(v, list) and isinstance(bv, list) and bv:
                for i, x in enumerate(v): fill(x, bv[min(i, len(bv) - 1)], path + '[%d]' % i)
        fill(tree, b, '')
        if tree.get('MagnificationLevels') and any(tree.get(k) and tuple(tree[k]) not in self.S.where
                                                   for k in ('ZoomInSound', 'ZoomOutSound')):
            # zoom sounds of a variant that zooms where its base does not (the SMG's): the battle rifle's
            br = ('weap', 'objects\\weapons\\rifle\\battle_rifle\\battle_rifle')
            cb = self.S.cache(self.S.where[br]); brt = cb.read_tag(cb.index[br])
            for k in ('ZoomInSound', 'ZoomOutSound'):
                if tree.get(k) and tuple(tree[k]) not in self.S.where: tree[k] = brt.get(k); filled.append((k, 'battle rifle'))
        for p, n in filled: note('weapon variant sound or effect as its base weapon\'s', (ref[1], p, n))
        # the base's looping firing sounds (the SMG's: its firing effect has no sound, the loops play while it fires),
        # where the variant had a firing sound of its own in a firing effect only Halo Online has
        have = {a['Type'] for a in tree.get('Attachments', []) if a.get('Type')}
        loops = [a for a in b.get('Attachments', []) if a.get('Type') and a['Type'][0] == 'lsnd' and a['Type'] not in have]
        exports = {f.get('ExportName') for f in tree.get('Functions', [])}
        if loops and not any(a['Type'][0] in ('lsnd', 'snd!') for a in tree.get('Attachments', [])) \
                and all(a.get('PrimaryScale', '') in exports or not a.get('PrimaryScale') for a in loops):
            tree.setdefault('Attachments', []).extend(copy.deepcopy(a) for a in loops)
            note('weapon variant firing sound loops as its base weapon\'s', (ref[1], len(loops)))
        hud = tree.get('HudInterface')
        if hud:
            spec = {'zoom': (tree.get('MagnificationLevels', 0), b.get('MagnificationLevels', 0)),
                    'battery': not tree.get('Magazines') and bool(b.get('Magazines'))}
            if spec['zoom'][0] > spec['zoom'][1] or spec['battery']:
                self.ho_chdt_spec[tuple(hud)] = spec
        self.ho_variant_base_tree = b

    def ho_variant_hud(self, ref, t, spec):
        """a variant's HUD (the base weapon's, 360): the battle rifle's scope for a variant that zooms where its base
        does not (the SMG's), the scope at a second zoom level when the variant has one (the carbine's), and for a
        variant with a battery in place of a magazine (the carbine's) the plasma rifle's battery meter and its warnings
        with the base's weapon outline; runtime widget indices counted again"""
        def chdt360(name):
            r = ('chdt', name); cc = self.S.cache(self.S.where[r])
            return cc.read_tag(cc.index[r])
        sd = lambda w: (w.get('StateData') or [{}])[0]
        zoom_only = lambda f: bool(f) and not f & 1
        widgets = lambda coll: coll.get('BitmapWidgets', []) + coll.get('TextWidgets', [])
        is_scope = lambda coll: zoom_only(sd(coll).get('UnitZoomFlags', 0)) or (widgets(coll) and all(
            zoom_only(sd(w).get('UnitZoomFlags', 0)) for w in widgets(coll)))
        vz, bz = spec['zoom']
        colls = t['HudWidgets']
        if vz > bz and bz == 0:
            br = chdt360('ui\\chud\\battle_rifle')
            colls.extend(copy.deepcopy(c) for c in br['HudWidgets'] if is_scope(c))
            note('variant HUD: the battle rifle\'s scope added', ref[1])
        if vz >= 2:
            for coll in colls:
                for w in [coll] + widgets(coll):
                    for d in w.get('StateData') or []:
                        f = d.get('UnitZoomFlags', 0)
                        if zoom_only(f) and f & 2: d['UnitZoomFlags'] = f | 4
            note('variant HUD: scope at the second zoom level', ref[1])
        if spec['battery']:
            pr = chdt360('ui\\chud\\plasma_rifle')
            outline = next((b for c in colls for b in c.get('BitmapWidgets', []) if b['Name'] == 'scematic'), None)
            keep = [c for c in colls if c['Name'] not in ('ammo_area', 'ammo_area_left', 'ammo_area_right', 'backpack',
                                                          'warning_flashes_spartan', 'warning_flashes_elite',
                                                          'warning_flash_spartan', 'warning_flash_elite')]
            add = [copy.deepcopy(c) for c in pr['HudWidgets'] if c['Name'] not in ('crosshair',)]
            for c in add:
                for b in c.get('BitmapWidgets', []):
                    if b['Name'] == 'scematic' and outline is not None:
                        b['Bitmap'] = outline['Bitmap']; b['BitmapSequenceIndex'] = outline['BitmapSequenceIndex']
                        for k in ('BitmapSpriteIndex',):
                            if k in outline: b[k] = outline[k]
            t['HudWidgets'] = colls = keep + add
            note('variant HUD: the plasma rifle\'s battery meter', ref[1])
        n = 0
        for coll in colls:
            for b in coll.get('BitmapWidgets', []): b['RuntimeWidgetIndex'] = n; n += 1
            for x in coll.get('TextWidgets', []): x['WidgetIndex'] = n; n += 1

    def ho_first_person(self, ref, tree):
        """a weapon variant's first person: an entry left without a model (Halo Online's own Elite model) takes the
        first's (the mod package's, as the 360's weapons give both the same model); animations Halo Online alone has
        are the base weapon's (360)"""
        fps = tree['FirstPerson']
        first = next((f['FirstPersonModel'] for f in fps if f.get('FirstPersonModel')), None)
        base = self.ho_variant_base(ref)
        bfp = []
        if base is not None:
            c = self.S.cache(self.S.where[base])
            bfp = (c.read_tag(c.index[base]) or {}).get('FirstPerson', [])
        for k, f in enumerate(fps):
            if not f.get('FirstPersonModel') and first:
                f['FirstPersonModel'] = first; note('weapon variant first-person model as its first', (ref[1], k))
            elif not f.get('FirstPersonModel') and k < len(bfp) and bfp[k].get('FirstPersonModel'):
                # none of its own (Halo Online's Power Mauler's is in Halo Online's files): the base weapon's
                f['FirstPersonModel'] = self.want(tuple(bfp[k]['FirstPersonModel']), '360:' + self.S.where[base])
                note('weapon variant first-person model as its base weapon\'s', (ref[1], k))
            if not f.get('FirstPersonAnimations') and k < len(bfp) and bfp[k].get('FirstPersonAnimations'):
                f['FirstPersonAnimations'] = self.want(tuple(bfp[k]['FirstPersonAnimations']), '360:' + self.S.where[base])
                note('weapon variant first-person animations as its base weapon\'s', (ref[1], k))

    def ho_appearance_ref(self, r):
        """a reference of a tag drawn as Halo Online draws it (the Power Mauler, the Anvil Chopper, with Halo Online's
        own resources copied out, MCC_HO_EXTRACT): its model, render model, shaders and textures Halo Online's, under
        their own name or, where the 360 or MCC has the name (Halo 3's Mauler and Chopper models), the name + _ho"""
        if r is None or r not in self.ho.index: return r
        g = r[0]
        if g in ('mode', 'bitm'):
            ok = self.ho_own_resource(r)
        elif g == 'hlmt':
            m = self.ho.read_tag(self.ho.index[r]).get('RenderModel')
            ok = bool(m) and tuple(m) in self.ho.index and self.ho_own_resource(tuple(m))
        elif g.startswith('rm') and g not in ('rmt2', 'rmdf', 'rmop'):
            ok = True
        else:
            return r
        if not ok: return r
        new = r if r not in self.S.where and r not in self.mcc.index else (g, r[1] + '_ho')
        if new != r: self.ho_alias[new] = r
        self.ho_forced.add(new); self.ho_appearance.add(new)
        if new not in self.origin:
            self.add(new, 'ho'); note('Halo Online appearance', new[1])
        return new

    def ho_own_resource(self, ref):
        """whether a Halo Online tag comes from the mod package with what it needs: a model or bitmap its resource in
        the package's own resources, any other tag the package's"""
        i = self.ho.index.get(ref)
        if i is None or self.ho_resources is None: return False
        if ref[0] not in ('mode', 'bitm'): return getattr(self.ho.tags[i], 'overlaid', False)
        if not hasattr(self, '_ho_own'): self._ho_own = {}
        if ref not in self._ho_own:
            import hores
            tree, ok = self.ho.read_tag(i), True
            ptrs = ([tree['Geometry'].get('Resource', {}).get('HaloOnlinePageableResource')] if ref[0] == 'mode' else
                    [h.get('HaloOnlinePageableResource') for h in tree.get('HardwareTextures', [])])
            data = self.ho.data(i)
            for p in ptrs:
                if not p or not self.ho_resources.has(hores.pageable(data, p)[0]): ok = False
            self._ho_own[ref] = ok and bool(ptrs)
        return self._ho_own[ref]

    def ho_variants_wanted(self):
        return (self.ho is not None and self.ho_resources is not None
                and self.scenario[1].rpartition('\\')[2] in self.HO_VARIANT_MAPS)

    def ho_variant_palettes(self, t):
        """the weapon variants appended to the sandbox weapons (marked), the two vehicles after their base vehicle"""
        weapons = t.setdefault('SandboxWeapons', [])
        name = lambda e: e['Name'] if isinstance(e['Name'], str) else self.mcc.sid_str(e['Name'])
        for tag, base, sid, text in self.HO_WEAPON_VARIANTS:
            ref = ('weap', tag)
            if ref not in self.ho.index:
                note('Halo Online weapon variant not in its tags (left out)', tag); continue
            like = next((e for e in weapons if name(e) == base), None) or (weapons[0] if weapons else
                                                                           {'MaxAllowed': 16, 'Cost': 2.0})
            e = {k: v for k, v in like.items() if k not in ('Object', 'Name')}
            e.update({'Object': ref, 'Name': sid, 'Unknown': 1})
            weapons.append(e)
            self.extra_forge_texts[sid] = [text.encode('utf8')] * forgetext.LANGS
            if ref not in self.origin: self.add(ref, 'ho')
            self.ho_forced.add(ref)
            if 'excavator' in tag: self.ho_appearance.add(ref)    # the Power Mauler: Halo Online's own model
        note('Forge weapon variants added', sum(1 for e in weapons if e.get('Unknown') == 1))
        vehicles = t.setdefault('SandboxVehicles', [])
        for src, tag, base, sid, text in self.HO_VEHICLES:
            at = next((k for k, e in enumerate(vehicles) if name(e) == base), None)
            if at is None or ('vehi', src) not in self.ho.index: continue
            ref = ('vehi', tag)
            if tag != src: self.ho_alias[ref] = ('vehi', src)
            e = {k: v for k, v in vehicles[at].items() if k not in ('Object', 'Name')}
            e.update({'Object': ref, 'Name': sid})
            vehicles.insert(at + 1, e)
            self.extra_forge_texts[sid] = [text.encode('utf8')] * forgetext.LANGS
            if ref not in self.origin: self.add(ref, 'ho')
            self.ho_forced.add(ref)
            if 'chopper' in tag: self.ho_appearance.add(ref)    # the Anvil Chopper: Halo Online's own model
            note('Forge vehicle added (Halo Online)', (text, tag))
        if any(e.get('Unknown') == 1 for e in weapons):
            self.ho_variant_category_texts()
        if os.environ.get('MCC_TEST_PLACE_VARIANTS'):
            # TEST ONLY (MCC_TEST_PLACE_VARIANTS=x,y,z,yaw): the variants in two rows ahead of there, the vehicles beyond
            cx, cy, cz, yaw = (float(v) for v in os.environ['MCC_TEST_PLACE_VARIANTS'].split(','))
            fx, fy = math.cos(yaw), math.sin(yaw)
            objs = [('weap', w[0]) for w in self.HO_WEAPON_VARIANTS] + [e['Object'] for e in vehicles
                                                                        if e['Object'] in self.ho_forced]
            only = os.environ.get('MCC_TEST_ONLY')
            if only: objs = [o for o in objs if only in o[1]]
            for k, ref in enumerate(objs):
                block, pal = ('Weapons', 'WeaponPalette') if ref[0] == 'weap' else ('Vehicles', 'VehiclePalette')
                if not t.get(block): continue
                palette = t[pal]; palette.append(dict(palette[0], Object=ref))
                if ref[0] == 'weap' and only:
                    fwd, lat = 0.6, 0.0
                elif ref[0] == 'weap':
                    fwd, lat = 2.2 + 1.3 * (k // 11), -2.25 + 0.45 * (k % 11)
                else:
                    fwd, lat = 13.0, -5.0 + 10.0 * (k - len(self.HO_WEAPON_VARIANTS))
                e = copy.deepcopy(t[block][0])
                e.update(PaletteIndex=len(palette) - 1, NameIndex=-1,
                         Position=(cx + fwd * fx + lat * fy, cy + fwd * fy - lat * fx, cz),
                         Rotation=(yaw + math.pi / 2, 0.0, 0.0), UniqueHandle=(0x7e570000 + k,))
                t[block].append(e)
            note('TEST: variants placed', len(objs))

    def ho_variant_category_texts(self):
        """the new tab's title, and the tabs' numbers (n of 7 -> n of 8) in each language: Weapon Variants is the
        second, after Weapons"""
        import re
        texts = forgetext.source_texts([p for p in self.S.order if not os.path.basename(p)[0].isdigit()])
        order = ['category_weapons', self.HO_VARIANT_CATEGORY, 'category_vehicles', 'category_equipment',
                 'category_scenery', 'category_teleporters', 'category_spawners', 'category_goals']
        renumber = lambda t, k: re.sub(rb'\(\d+(\D*?)7\)', lambda m: b'(%d%s8)' % (k, m.group(1)), t, count=1)
        weapons = texts.get('category_weapons') or [None] * forgetext.LANGS
        for k, n in enumerate(order, 1):
            if n == self.HO_VARIANT_CATEGORY:
                new = []
                for t in weapons:
                    t = t or b'WEAPONS <color argb=#55ffffff>(1 of 7)</color>'
                    title, sep, rest = t.partition(b' <color')
                    new.append(renumber(b'WEAPON VARIANTS' + sep + rest, k))
                self.extra_forge_texts[n] = new
            elif texts.get(n):
                self.forge_text_overrides[n] = [None if t is None else renumber(t, k) for t in texts[n]]

    def ho_variant_menu(self, ref, tree):
        """the Forge menu's Weapon Variants tab: the categories datasource's element after Weapons, and the creation
        menus' group for it (a copy of the Weapons group, its list reading the new category)"""
        cat = self.HO_VARIANT_CATEGORY
        if ref[0] == 'dsrc':
            els = tree['Elements']
            val = lambda e: next((v['Value'] for v in e['StringidValues'] if v['Name'] == 'name'), None)
            if any(val(e) == cat for e in els): return
            at = next((k for k, e in enumerate(els) if val(e) == 'category_weapons'), len(els) - 1)
            e = copy.deepcopy(els[at])
            for v in e['StringidValues']:
                if v['Name'] == 'name': v['Value'] = cat
            els.insert(at + 1, e)
            note('Forge menu: Weapon Variants category', ref[1]); return
        groups = tree['GroupWidgets']
        gname = lambda g: g['Definition']['GuiRenderBlock']['Name']
        src = next((g for g in groups if gname(g) == 'category_weapons'), None)
        if src is None or any(gname(g) == cat for g in groups):
            note('Forge menu without a Weapons group (no Weapon Variants group)', ref[1]); return
        g = copy.deepcopy(src)
        g['Definition']['GuiRenderBlock']['Name'] = cat
        for lw in g['Definition'].get('ListWidgets', []):
            d = lw['Definition']
            if d['GuiRenderBlock']['Name'] == 'category_weapons': d['GuiRenderBlock']['Name'] = cat
            if d.get('DataSourceName') == 'category_weapons': d['DataSourceName'] = cat
        groups.insert(groups.index(src) + 1, g)
        note('Forge menu: Weapon Variants group', ref[1])

    @staticmethod
    def ho_object_types(tree):
        """Halo Online's object type fields are ODST's enum (AlternateRealityDevice after Equipment): as Halo 3's"""
        st = [tree]
        while st:
            v = st.pop()
            if isinstance(v, dict):
                if set(v) == {'Halo3ODST'}:
                    x = v.pop('Halo3ODST')
                    v['Halo3Retail'] = x - 1 if x >= 5 else x
                    continue
                st.extend(x for x in v.values() if isinstance(x, (dict, list)))
            elif isinstance(v, list):
                st.extend(x for x in v if isinstance(x, (dict, list)))

    def ho_effects(self, t):
        """the scenario's effect scenery as Halo Online has it: MCC's Diamondback replaced every one of Halo Online's
        (drips, steam, sparks, the man cannons' trails) with other effects, some Halo Online never had (the bright
        dripping pipe). Palette and placements come from Halo Online's scenario, names and editor folders unset."""
        hs = self.ho_scenario
        if not hs or not hs.get('EffectSceneryPalette'): return
        t['EffectSceneryPalette'] = copy.deepcopy(hs['EffectSceneryPalette'])
        placed = copy.deepcopy(hs.get('EffectScenery', []))
        for e in placed:
            e['NameIndex'] = -1
            e['EditorFolder'] = -1
        self.ho_object_types(placed)
        t['EffectScenery'] = placed
        note('effect scenery from Halo Online', (len(t['EffectSceneryPalette']), len(placed)))

    def derived_tag(self, ref):
        """a DERIVED tag: its 360 base tag, with every value MCC's copy of `ref` has different from MCC's copy of the
        base (block elements matched by position; MCC's padding, not kept, is left as the 360's)"""
        src = self.DERIVED[ref]
        path = self.S.where[src]
        c = self.S.cache(path)
        tree = c.read_tag(c.index[src])
        self.restore_stripped_resources(src, path, tree)
        self.rb.remap_tree(self.source(path), tree)
        mine, base = self.mcc.read_tag(self.mcc.index[ref]), self.mcc.read_tag(self.mcc.index[src])
        changed = []

        def merge(dst, new, old, at):
            for k, v in new.items():
                if k not in dst or isinstance(v, (bytes, bytearray)): continue
                o = old.get(k) if isinstance(old, dict) else None
                if isinstance(v, dict) and isinstance(dst[k], dict):
                    merge(dst[k], v, o or {}, at + k + '.')
                elif isinstance(v, list) and isinstance(dst[k], list):
                    if len(v) != len(dst[k]): continue
                    for i, (d, nv) in enumerate(zip(dst[k], v)):
                        ov = o[i] if isinstance(o, list) and i < len(o) else None
                        if isinstance(d, dict) and isinstance(nv, dict): merge(d, nv, ov or {}, '%s%s[%d].' % (at, k, i))
                elif v != o:
                    dst[k] = v; changed.append(at + k)
        merge(tree, mine, base, '')
        note('tag built from a 360 tag (MCC variant)', (ref[1], src[1], changed))
        map_refs(tree, lambda r: self.want(r, '360:' + path))
        return tree

    @staticmethod
    def clear_undefined_blocks(ref, tree):
        """Blocks the tag layouts leave undefined (TagTool NullBlock) read as records with no fields; written with
        their count, the 360 tag got a bad block address (Burnout's 10 structure BSP weather polyhedra: the swapper
        reported 0xa). The game never reads them (weather_polyhedra is only declared), so they are emptied."""
        st = [tree]
        while st:
            v = st.pop()
            if isinstance(v, dict):
                for k, x in v.items():
                    if isinstance(x, list) and x and all(isinstance(e, dict) and not e for e in x):
                        note('undefined block emptied', (ref[0], k, len(x)))
                        v[k] = []
                    else:
                        st.append(x)
            elif isinstance(v, list):
                st.extend(v)

    def prediction_tables(self, z):
        """the zone's resource prediction tables, MCC's translated to this map: a key (a tag, and a region and
        permutation or the like) names a molecule, the molecule its atoms and resources, an atom its resources. The game
        looks a key up for what it is about to draw (a first-person weapon or arms model, an object, a BSP...) and
        loads those resources ahead, the optional (full-resolution) texture levels among them; with no tables nothing
        is predicted, and a texture only on a first-person model (the carbine's top glyphs) stays at its half-resolution
        level for good. Tags by name (a key's owner a tag datum of this map), resources by their owner tag and their
        order among its resources; a resource not in this map is dropped from its atom or molecule, a key whose tag is
        not in it never matches (keys and molecules pair by index, so it stays)."""
        mz = self.mcc.read_tag([i for i, g, n in self.mcc.tags() if g == 'zone'][0])
        if not mz.get('PredictionMoleculeKeys'): return
        by_owner = {}
        for j, e in enumerate(self.rb.entries):
            if self.rb.classes[j] is not None and e.get('ParentTag'):
                by_owner.setdefault(tuple(e['ParentTag']), []).append(j)
        res_map, seen = {}, {}
        for i, e in enumerate(mz['TagResources']):
            own = tuple(e['ParentTag']) if e.get('ParentTag') else None
            if own is None: continue
            k = seen.get(own, 0); seen[own] = k + 1
            lst = by_owner.get(own)
            if lst and k < len(lst): res_map[i] = lst[k]

        # a quantum is not a resource handle but the runtime's demand key for one (tag_resource_external_access_make_key):
        # low 16 bits the resource's index doubled, plus 1 for its required level only (0: its optional, full-resolution
        # level too); high 16 the salt inverted, bit 15 set for the optional level. The demand bit is the low 16 bits
        def handle(q):
            h = q['ResourceHandle'][0] if isinstance(q['ResourceHandle'], tuple) else q['ResourceHandle']
            j = res_map.get((h & 0xffff) >> 1) if h != 0xffffffff else None
            if j is None: return None
            if j > 0x7fff: raise ValueError('prediction tables: a resource index past 15 bits')
            optional = not (h & 1)
            high = (~self.rb.entries[j]['Salt'] & 0x7fff) | (0x8000 if optional else 0)
            return (high << 16) | (((j << 1) & 0x1fffe) + (0 if optional else 1))

        quanta = []

        def take(first, count):
            start = len(quanta)
            for q in mz['PredictionQuanta'][first:first + count]:
                h = handle(q)
                if h is not None: quanta.append({'ResourceHandle': (h,)})
            return start, len(quanta) - start

        molecules = []
        for m in mz['PredictionMolecules']:     # their own resources first: a molecule's first resource index is 16-bit
            first, count = take(m['FirstQuantumIndex'], m['QuantumCount']) if m['QuantumCount'] else (-1, 0)
            molecules.append(dict(m, FirstQuantumIndex=first if count else -1, QuantumCount=count))
        atoms = []
        for a in mz['PredictionAtoms']:
            first, count = take(a['FirstQuantumIndex'], a['QuantumCount'])
            atoms.append(dict(a, FirstQuantumIndex=first, QuantumCount=count))
        keys, unmatched = [], 0
        made_from = {src: out for out, src in self.alias.items()}
        for k in mz['PredictionMoleculeKeys']:
            d = k['Owner']
            i = d & 0xffff
            ref = None
            if i < len(self.mcc.inst) and ((self.mcc.inst[i][1] << 16) | i) == d:
                ref = (self.mcc.groups[self.mcc.inst[i][0]][0], self.mcc.name(i))
            t = self.w.tag_index.get(made_from.get(ref, ref)) if ref is not None else None
            if t is None: unmatched += 1
            keys.append(dict(k, Owner=self.w.datum(t) if t is not None else 0xffffffff))
        if os.environ.get('MCC_PRED_DIAG'):
            why = collections.Counter()
            for q in mz['PredictionQuanta']:
                h = q['ResourceHandle'][0] if isinstance(q['ResourceHandle'], tuple) else q['ResourceHandle']
                i = (h & 0xffff) >> 1
                if i in res_map: why['kept'] += 1; continue
                e = mz['TagResources'][i]; own = tuple(e['ParentTag']) if e.get('ParentTag') else None
                lst = by_owner.get(own)
                why[('no owner' if own is None else 'owner has none' if not lst else 'past owner count') + ' ' +
                    str(own[0] if own else '')] += 1
            for k, v in why.most_common(40): note('prediction diag', '%s %d' % (k, v))
        z['PredictionQuanta'] = quanta
        z['PredictionAtoms'] = atoms
        z['PredictionMoleculeAtoms'] = copy.deepcopy(mz['PredictionMoleculeAtoms'])
        z['PredictionMolecules'] = molecules
        z['PredictionMoleculeKeys'] = keys
        if max([m['FirstQuantumIndex'] for m in molecules] + [0]) > 0x7fff:
            raise ValueError('prediction tables: a molecule\'s first resource past 16 bits')
        note('prediction tables (MCC\'s, translated)', ('%d keys (%d tags not in this map), %d molecules, %d atoms, '
             '%d of %d resource uses kept' % (len(keys), unmatched, len(molecules), len(atoms), len(quanta),
                                              len(mz['PredictionQuanta']))))

    def drop_mcc_resources(self, ref, tree):
        st = [tree]
        while st:
            v = st.pop()
            if isinstance(v, dict):
                if 'Gen3ResourceID' in v and isinstance(v['Gen3ResourceID'], tuple):
                    if v['Gen3ResourceID'][0] != 0xffffffff:
                        note('MCC resource not converted: ' + ref[0], ref)
                        v['Gen3ResourceID'] = (0xffffffff,)
                    continue
                st.extend(v.values())
            elif isinstance(v, list): st.extend(v)

    # ---------------------------------------------------------------- MCC handlers
    def page(self, data, cls='required'):
        return data

    def add_converted(self, parent, type_name, dd, fx, io, root, required=b'', optional=b'', cls='required'):
        sec = -1
        if required or optional:
            rp, ro = self.rb.add_segment(required) if required else (-1, -1)
            op, oo = self.rb.add_segment(optional, 'optional') if optional else (-1, -1)
            sec = self.rb.add_section(rp, ro, op, oo)
        # as the 360's maps set them: a texture with an optional (high-res) segment has Unknown1 3, the others 1, and a
        # resource with no section (no pageable data) 0: the runtime reads bit 0 as "has pageable data" and looks its
        # section's page up, so with no section it reads before the section table and reserves a page far outside the
        # page table (Waterfall's BSP geometry resource 1106 corrupted the resource runtime data that way); the structure
        # BSP's collision resource has Flags 4, every other resource 2
        unknown1 = 3 if (type_name == 'bitmap_texture_interop_resource' and optional) else 1
        if sec == -1:
            unknown1 = 0
        flags = 4 if type_name == 'structure_bsp_tag_resources' else 2
        return self.rb.add_resource(parent, type_name, dd, fx, io, root, sec, cls, flags=flags, unknown1=unknown1)

    def first_person_weapon_bitmaps(self):
        """the bitmaps the first-person models of this map's weapons draw with (their shaders' own bitmaps). Asked for
        (2026-12-05): on converted maps these are loaded whole with the map. The game loads a large texture's top level
        (its optional level) only when it predicts the texture is needed and there is room; a converted map's own
        textures and lightmaps leave so little room that a weapon picked up after the map had been played a while kept
        its half-resolution level (the carbine's switch glyph broke into dashes), where retail maps have room to spare."""
        def read(ref):
            p = self.S.where.get(ref)
            if p is not None:
                c = self.S.cache(p)
                return c.read_tag(c.index[ref]) if ref in c.index else None
            return self.mcc.read_tag(self.mcc.index[ref]) if ref in self.mcc.index else None
        out = set()
        for ref in [k for k in self.mcc.index if k[0] == 'weap']:
            w = read(ref) or {}
            for fp in w.get('FirstPerson', []):
                model = fp.get('FirstPersonModel')
                m = read(tuple(model)) if model else None
                for mat in (m or {}).get('Materials', []):
                    rm = mat.get('RenderMethod')
                    shader = read(tuple(rm)) if rm else None
                    if shader:
                        out |= {tuple(r) for r in ref_iter(shader) if r[0] == 'bitm'}
        return out

    # {decal bitmap made here: the MCC bitmap it is made from}: a double multiply shader's decal with its alpha test
    # baked in (shaders.SHADER_TEXTURE_BITMAP draws Sky Bridge's container decal with it)
    DOUBLE_MULTIPLY_DECALS = {
        'levels\\multi\\s3d_sky_bridgenew\\bitmaps\\sbr_container_01_decal_double_multiply':
            'levels\\multi\\s3d_sky_bridgenew\\bitmaps\\sbr_container_01_decal',
    }

    def double_multiply_pixels(self, ref, src, img, mdd):
        """(MCC definition, (primary, secondary)) of decal bitmap `ref`: MCC bitmap `src`'s top level as linear
        A8R8G8B8, half its colour where its alpha passes MCC's alpha test (0.5) and 0.25 elsewhere, which a double
        multiply blend leaves as the scene (see below). Linear, so the 0.25 is exact (the decal's own colour taken from
        its sRGB texels), and uncompressed (DXT's 5:6:5 ends cannot hold it: the background would tint the crate).
        Levels from the top down, box filtered, every level primary, and the texture loaded whole with the map (not
        split): split, its top level was not loaded on Sky Bridge (little room for optional levels) and the decal drew
        as coarse light blocks where its letters are (2026-12-05)."""
        top = self.glow._top(src)
        if top is None:
            raise ValueError('double multiply decal %s: no pixels for %s' % (ref[1], src[1]))
        rgba = top[1].astype(np.float64)
        c = rgba[..., :3]
        lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
        # the scene is kept gamma 2 encoded (the 360's hdr_gamma2: the shader writes sqrt of its colour), so the blend
        # multiplies encoded values: scene' = sqrt(scene) * 2 * sqrt(texel). A texel of 0.25 leaves the scene as it is
        # (0.5, the first try, drew every decal face 1.41 times brighter: light blocks over the crate, 2026-12-05), and
        # MCC's scene * 2 * colour (linear) needs texel = colour / 2. That was too faint to read (2026-12-05: asked
        # for much lighter letters, the background still unseen): the letters' texels are their colour * 1.6, at most
        # 1 (the decal's light grey, 0.6 linear, at 0.96: the scene twice as bright, encoded, under the letters)
        out = np.where((rgba[..., 3:4] >= 0.5), np.minimum(lin * 1.6, 1.0), 0.25)
        w, h = struct.unpack_from('<hh', mdd, 0x28)
        levels = struct.unpack_from('<b', mdd, 0x2d)[0]
        def half(a):
            h0, w0 = a.shape[:2]
            fy, fx = (2 if h0 > 1 else 1), (2 if w0 > 1 else 1)
            return a[:h0 // fy * fy, :w0 // fx * fx].reshape(h0 // fy, fy, w0 // fx, fx, 3).mean((1, 3))
        data, cur = bytearray(), out
        for level in range(max(1, levels)):
            if level: cur = half(cur)
            bgra = np.concatenate([cur[..., ::-1], np.ones(cur.shape[:2] + (1,))], -1)
            data += (np.clip(bgra, 0, 1) * 255 + 0.5).astype(np.uint8).tobytes()
        img['Format'], img['Curve'] = 11, 3
        d = bytearray(mdd)
        struct.pack_into('<I', d, 0, len(data))
        struct.pack_into('<I', d, 0x14, 0)
        struct.pack_into('<B', d, 0x2f, 0)
        note('double multiply decal baked (alpha test, 0.25 outside it)', (ref[1], round(float((rgba[..., 3] >= 0.5).mean()), 3)))
        return bytes(d), (bytes(data), b'')

    def mcc_bitm(self, ref, t):
        src = self.alias.get(ref, ref)          # a bump detail variant is made from its MCC bitmap
        scale = self.bump_detail_scale.get(ref)
        hw = t.get('HardwareTextures', [])
        for k, img in enumerate(t['Images']):
            img['XboxFlags'] = 2 | 16
            img['RuntimeTagBaseAddress'] = 0
            if k >= len(hw): continue
            d = hw[k]['Gen3ResourceID'][0]
            mdd = self.mr.definition(d) if d != 0xffffffff else b''
            segs = None
            if mdd and self.mr.entry(d)['SegmentIndex'] >= 0:
                try:
                    segs = self.mr.segments(d)
                except SharedVersionMismatch:
                    note('bitmap in another build of MCC shared.map (placeholder)', ref[1])
            override = self.override_pixels(src, k, mdd, img['Format']) if mdd else None
            if override is not None:
                segs = override
                note('bitmap replaced (mcc/overrides)', ref[1])
            if segs is None:
                # the MCC map has the tag but not its pixels (Reactor's and Diamondback's painted decals, Icebox's):
                # the same bitmap from another of the MCC maps, if one has them
                other = self.other_mcc_bitmap(src, k)
                if other is not None:
                    img_other, mdd, segs = other
                    for key in ('Width', 'Height', 'Depth', 'Type', 'Format', 'Flags', 'MipmapCount', 'Curve',
                                'PixelDataSize', 'HighResPixelsSize'):
                        img[key] = img_other[key]
                    note('bitmap pixels from another MCC map', ref[1])
            if segs is None:
                # no MCC map has its pixels: Halo Online's copy of the texture, if it has one
                ho = self.halo_online_bitmap(src, k, img)
                if ho is not None:
                    mdd, segs = ho
                    note('bitmap pixels from Halo Online', ref[1])
            if segs is not None:
                sky = tuple(src) in self.sky_bitmaps
                if sky: note('sky bitmap kept up to %d' % build360.MAX_SKY_TEXTURE_SIZE, ref[1])
                cap = build360.MAX_SKY_TEXTURE_SIZE if sky else self.texture_caps.get(src[1], build360.MAX_TEXTURE_SIZE)
                if not sky and self.interface_bitmap(ref) and max(img['Width'], img['Height']) > cap:
                    cap = max(img['Width'], img['Height']); note('interface bitmap kept at its size', ref[1])
                if not sky and cap > build360.MAX_TEXTURE_SIZE: note('bitmap cap raised (texbudget)', (ref[1], cap))
                if scale is not None:
                    segs = self.scaled_bump_detail(ref, img, mdd, segs, scale)
                if ref in self.glow.masks:
                    segs = self.glow.mask_pixels(ref, img, mdd)
                if ref[1] in self.DOUBLE_MULTIPLY_DECALS:
                    mdd, segs = self.double_multiply_pixels(ref, src, img, mdd)
                # DIAGNOSTIC ONLY (MCC_DEBUG_ALPHA1=leaf,...): a DXT5 bitmap's alpha made 1 everywhere
                if img['Format'] == 16 and ref[1].rpartition('\\')[2] in os.environ.get('MCC_DEBUG_ALPHA1', '').split(','):
                    def opaque(b):
                        b = bytearray(b)
                        for o in range(0, len(b) - 15, 16): b[o] = b[o + 1] = 0xff
                        return bytes(b)
                    segs = tuple(opaque(x) for x in segs); note('DEBUG alpha made 1', ref[1])
                dd, fx, root, prim, sec, split = build360.convert_bitmap_image(img, mdd, *segs, max_size=cap,
                                                                               allow_split=tuple(ref) not in self.fp_bitmaps
                                                                               and ref[1] not in self.DOUBLE_MULTIPLY_DECALS)
            else:
                note('bitmap without data (placeholder)', ref[1])
                dd, fx, root, prim, sec, split = build360.placeholder_bitmap(img)
            if split: img['XboxFlags'] |= 32
            interop = [{'Address': (root,), 'ResourceStructureTypeIndex': self.rb.interop_index('s_tag_d3d_texture')}]
            hw[k]['Gen3ResourceID'] = (self.add_converted(ref, 'bitmap_texture_interop_resource', dd, fx, interop, root,
                                                          prim, sec),)
        t['InterleavedHardwareTextures'] = []
        return t

    @staticmethod
    def scaled_bump_detail(ref, img, mdd, segs, k):
        """MCC's bump detail pixels with x and y scaled by the shader's bump_detail_coefficient. Halo Online and MCC
        add detail.xy * bump_detail_coefficient to the bump map's normal; the 360's bump_mapping.fx adds detail.xy
        whole and has no such parameter, so the coefficient goes into this shader's own copy of the map (exact up to
        the BC5 re-encoding, and clipped to -1..1 above 1). Edge's Forerunner walls take Halo 3's sparkle noise at
        0.05: unscaled it speckled every wall."""
        if img['Format'] != 33:
            note('bump detail map not scaled (format)', (ref[1], img['Format'])); return segs
        psize = struct.unpack_from('<I', mdd, 0)[0]
        ssize = struct.unpack_from('<I', mdd, 0x14)[0]
        req, opt = segs
        prim = texconv.scale_bc5_snorm(bytes(req[:psize]), k)
        sec = texconv.scale_bc5_snorm(bytes(opt[:ssize]), k) if ssize else bytes(opt)
        if abs(k) > 1: note('bump detail map scaled above 1 (clipped)', (ref[1], k))
        return prim, sec

    def find_sky_bitmaps(self, scn):
        """every bitmap the scenario's sky objects draw with (their models, shaders and effects), as MCC names them"""
        m = self.mcc
        todo = list(ref_iter(m.read_tag(m.index[scn]).get('SkyReferences', [])))
        seen, out = set(), set()
        while todo:
            k = todo.pop()
            if k in seen or k not in m.index: continue
            seen.add(k)
            if k[0] == 'bitm':
                out.add(k); continue
            if k[0] in ('snd!', 'jmad', 'sbsp', 'scnr', 'foot', 'phmo', 'coll'): continue
            try:
                todo.extend(ref_iter(m.read_tag(m.index[k])))
            except Exception:
                continue
        return out

    def override_pixels(self, ref, image_index, mdd, fmt):
        """(primary, secondary) of a replacement for bitmap `ref`'s first image, from mcc/overrides/<tag path>.png
        (same size; DXT1, DXT3 or DXT5 images): its levels encoded in MCC's layout (the top level secondary when the
        MCC image keeps it there), or None"""
        import os, io
        if image_index != 0: return None
        path = os.path.join('/home/claude/mcc/overrides', *ref[1].split('\\')) + '.png'
        if not os.path.exists(path): return None
        from PIL import Image
        psize = struct.unpack_from('<I', mdd, 0)[0]
        ssize = struct.unpack_from('<I', mdd, 0x14)[0]
        w, h = struct.unpack_from('<hh', mdd, 0x28)
        depth, levels, typ, hires = struct.unpack_from('<BbBB', mdd, 0x2c)
        pixel = {14: 'DXT1', 15: 'DXT3', 16: 'DXT5'}.get(fmt)
        if pixel is None or typ != 0 or depth != 1:
            raise ValueError('override %s: format %d type %d not supported' % (path, fmt, typ))
        src = Image.open(path).convert('RGBA')
        if src.size != (w, h):
            raise ValueError('override %s: %dx%d, the bitmap is %dx%d' % (path, src.size[0], src.size[1], w, h))
        block = 8 if fmt == 14 else 16
        out = []
        for level in range(max(1, levels)):
            lw, lh = max(1, w >> level), max(1, h >> level)
            im = src.resize((lw, lh), Image.LANCZOS) if level else src
            if lw < 4 or lh < 4:
                im = im.resize((max(4, lw), max(4, lh)), Image.NEAREST)
            b = io.BytesIO()
            im.save(b, 'DDS', pixel_format=pixel)
            size = max(1, (lw + 3) // 4) * max(1, (lh + 3) // 4) * block
            out.append(b.getvalue()[128:128 + size])
        if ssize:
            secondary, primary = out[0], b''.join(out[1:])
        else:
            secondary, primary = b'', b''.join(out)
        if len(primary) != psize or len(secondary) != ssize:
            raise ValueError('override %s: %d + %d bytes, the bitmap has %d + %d' % (path, len(primary), len(secondary),
                                                                                     psize, ssize))
        return primary, secondary

    def halo_online_bitmap(self, ref, image_index, img):
        """(definition, (primary, secondary)) of bitmap `ref`'s first image from mcc/overrides_ho (Halo Online's
        textures, all levels, already in MCC's byte layout; see overrides_ho/manifest.json), or None. The image's
        size, format and level count fields are set to Halo Online's."""
        import os, json
        if image_index != 0: return None
        root = '/home/claude/mcc/overrides_ho'
        if not hasattr(self, 'ho_manifest'):
            path = os.path.join(root, 'manifest.json')
            self.ho_manifest = json.load(open(path)) if os.path.exists(path) else {}
        e = self.ho_manifest.get(ref[1])
        if e is None: return None
        data = open(os.path.join(root, *ref[1].split('\\')) + '.bin', 'rb').read()
        if img['Type'] != 0 or img['Depth'] != 1:
            raise ValueError('Halo Online bitmap %s: type %d depth %d not supported' % (ref[1], img['Type'], img['Depth']))
        mdd = bytearray(0x40)
        struct.pack_into('<I', mdd, 0, len(data))
        struct.pack_into('<hh', mdd, 0x28, e['w'], e['h'])
        struct.pack_into('<BbBB', mdd, 0x2c, 1, e['levels'], 0, 0)
        if img['Format'] != e['fmt'] and e['fmt'] in (14, 15, 16, 33):
            img['Flags'] |= 2  # compressed (Icebox's water_control is 32-bit in MCC, DXT5 in Halo Online)
        img['Width'], img['Height'], img['Format'], img['MipmapCount'] = e['w'], e['h'], e['fmt'], e['levels'] - 1
        return bytes(mdd), (data, b'')

    @staticmethod
    def interface_bitmap(ref):
        """a HUD or menu bitmap: drawn at its pixel size (a HUD widget is its bitmap's size times its scale), so never
        capped (Digsite's alpha elite shield bar, 640 wide, was capped to 320 and drawn half as large)"""
        n = ref[1].lower()
        return n.startswith('ui\\') or '\\ui\\' in n

    def other_mcc_bitmap(self, ref, image_index):
        """(image, definition, segments) of bitmap `ref`'s image from another MCC map beside this one that has its
        pixels, or None"""
        import glob, os
        if not hasattr(self, 'other_mcc'):
            here = os.path.realpath(self.mcc.path)
            paths = sorted(glob.glob(os.path.join(os.path.dirname(here), 's3d_*.map')))
            self.other_mcc = [p for p in paths if os.path.realpath(p) != here]
            self.other_mcc_open = {}
        for path in self.other_mcc:
            if path not in self.other_mcc_open:
                try:
                    c = Cache(path)
                    self.other_mcc_open[path] = (c, MccResources(c))
                except Exception:
                    self.other_mcc_open[path] = None
            opened = self.other_mcc_open[path]
            if opened is None: continue
            c, mr = opened
            i = c.index.get(tuple(ref))
            if i is None: continue
            t = c.read_tag(i)
            hw = t.get('HardwareTextures', [])
            if image_index >= len(hw) or image_index >= len(t['Images']): continue
            d = hw[image_index]['Gen3ResourceID'][0]
            if d == 0xffffffff: continue
            mdd = mr.definition(d)
            if not mdd or mr.entry(d)['SegmentIndex'] < 0: continue
            try:
                segs = mr.segments(d)
            except SharedVersionMismatch:
                continue
            return t['Images'][image_index], mdd, segs
        return None

    def geometry(self, ref, geo, water=None, rain=None):
        # Per-mesh part visibility (MeshClusterVisibility: MOPP codes and part reorder tables) is kept: the game only
        # draws a cluster whose parts its MOPP found (c_visibility_collection::generate_cluster_visible_parts sets flag
        # 8, which c_structure_renderer::submit_visibility requires), so without it the lightmap geometry's clusters
        # were not drawn at all (the ground of every converted map vanished in patches). Its MOPP codes are converted
        # to the 360's layout (unconverted, every query failed: "Unknown command" every frame).
        for mv in geo.get('MeshClusterVisibility', []):
            if mv['MoppCode']:
                mv['MoppCode'] = build360.convert_mopp_code_sequence(mv['MoppCode'])
        d = geo['Resource']['Gen3ResourceID'][0]
        if d == 0xffffffff: return
        e = self.mr.entry(d)
        if self.mr.types[e['ResourceTypeIndex']] != 'render_geometry_api_resource_definition' or e['SegmentIndex'] < 0:
            # no geometry to convert: no resource. (An empty structure_bsp_tag_resources resource here was registered
            # as the BSP's collision and its null root crashed collision_model_instance_list_fixup.)
            note('render geometry without an MCC geometry resource (none)', (ref, self.mr.types[e['ResourceTypeIndex']]))
            geo['Resource']['Gen3ResourceID'] = (0xffffffff,)
            return
        req, _ = self.mr.segments(d)
        if (os.path.basename(self.mcc_path), ref) in VERTEX_NUDGES:
            req = self.nudge_vertices(ref, geo, d, req, VERTEX_NUDGES[os.path.basename(self.mcc_path), ref])
        if rain is not None:
            req = self.rain_upright(ref, geo, d, req, *rain)
        dd, seg, fx, io, root = build360.convert_geometry(self.mr.definition(d), e, req, self.decorator_strips(ref, geo),
                                                          water=water)
        geo['Resource']['Gen3ResourceID'] = (self.add_converted(ref, 'render_geometry_api_resource_definition', dd, fx, io,
                                                                root, seg),)

    def nudge_vertices(self, ref, geo, d, req, nudges):
        """MCC geometry data `req` (a copy) with the positions of skinned vertices moved as VERTEX_NUDGES says: each
        (nodes, axis, low, high, to) moves the vertices of those nodes whose |coordinate| on the axis is within
        [low, high] to |to| (the sign kept). Packed (u16x4) positions, in the mesh's compression bounds."""
        import geomdef, geomconv
        req = bytearray(req)
        p = geomdef.parse(self.mr.definition(d), self.mr.entry(d), '<')
        comp = (geo.get('Compression') or [None])[0]
        moved = 0
        for me in geo['Meshes']:
            vbi = me['VertexBufferIndices'][0]
            if vbi < 0 or comp is None: continue
            vb = p['vertex'][vbi]
            kinds = geomconv.MCC.get(vb['format'])
            if not kinds or kinds[0] != 'u16x4' or 'u8x4' not in kinds: continue
            stride = sum(geomconv.SIZE[k] for k in kinds)
            node_off = sum(geomconv.SIZE[k] for k in kinds[:kinds.index('u8x4')])
            o = vb['addr'] & 0x1fffffff
            bounds = [comp['X'], comp['Y'], comp['Z']]
            for i in range(vb['count']):
                v = o + i * stride
                q = list(struct.unpack_from('<4H', req, v))
                node = req[v + node_off]
                changed = False
                for nodes, axis, low, high, to in nudges:
                    if node not in nodes: continue
                    lo, hi = bounds[axis]
                    x = lo + q[axis] / 65535.0 * (hi - lo)
                    if low <= abs(x) <= high:
                        x = math.copysign(to, x)
                        q[axis] = max(0, min(65535, round((x - lo) / (hi - lo) * 65535.0)))
                        changed = True
                if changed:
                    struct.pack_into('<4H', req, v, *q)
                    moved += 1
        note('vertices moved off faces they fought (z-fighting)', (ref[1], moved))
        return bytes(req)

    # Running rain on glass: shaders whose rain (a bump map) scrolls along the texture's V (an animated translation_y).
    # Sky Bridge's BSP has faces of these laid the other way from the rest, so the rain ran up them, in Halo Online too:
    # the top sections of the helipad skyscraper below the map (turf_skyscraper_094/096/097/098, one mesh placed four
    # times: 48 of its 72 sbr_farplane_02_c faces, at its top) and of turf_skyscraper_0104 (45 of 639), and 55 of
    # sbr_window_glass_01's 4531 faces (sbr_build_part_05, a world mesh by the bridge). Each material's faces are made to
    # run the way most of the BSP's do. Asked for (2026-12-04), a change from Halo Online: those faces' texture is
    # mirrored in V (binormal negated). (The sky model's towers were tried on 2026-12-04 and are left as they are.)
    RAIN_SCROLL_MATERIALS = {'s3d_sky_bridgenew': ('sbr_window_glass_01', 'sbr_farplane_02_c')}

    def rain_map(self):
        return any(k in self.mcc_path for k in self.RAIN_SCROLL_MATERIALS)

    def rain_scroll_signs(self, mats):
        """{material name: -1 / +1, the direction its running rain scrolls in V} for this map's rain materials"""
        names = next((v for k, v in self.RAIN_SCROLL_MATERIALS.items() if k in self.mcc_path), ())
        out = {}
        for m in mats:
            rm = m.get('RenderMethod')
            if not rm or rm[1].rpartition('\\')[2] not in names or rm not in self.mcc.index: continue
            sp = self.mcc.read_tag(self.mcc.index[rm])['ShaderProperties'][0]
            for f in sp.get('Functions', []):
                if f['Type'] != 6: continue
                a, b = struct.unpack_from('>ff', bytes(f['Function']['Data']), 4)
                if b != a:
                    out[rm[1].rpartition('\\')[2]] = 1 if b > a else -1
                    break
        return out

    def rain_upright(self, ref, geo, d, req, mats, mesh_space=None, count=None, mesh_signs=None):
        """MCC geometry data `req` (a copy) with the running rain falling down every face of a rain material
        (rain_scroll_signs): faces whose V runs against the scroll get V mirrored and the binormal negated. Vertices
        shared with a face left as it is are left alone and counted. `mesh_space` {mesh: (compression index, world z
        of the mesh's x, y, z axes)} for instanced geometry; other meshes are in world space (the map's compression 0
        for compressed ones)."""
        import geomdef, geomconv
        import numpy as np
        signs = self.rain_scroll_signs(mats)
        if not signs: return req
        if count is None:
            # the way most of each material's faces run (gz > 0: V increasing upward), made the way all run
            count = {}
            self.rain_upright(ref, geo, d, req, mats, mesh_space, count, mesh_signs)
            signs = {n: (1 if c[1] > c[0] else -1) for n, c in count.items()}
            note('running rain: faces V decreasing / increasing upward, by material', (ref[1], count))
        counting = count if count is not None and not count else None   # the first pass only counts
        req = bytearray(req)
        p = geomdef.parse(self.mr.definition(d), self.mr.entry(d), '<')
        comp = geo.get('Compression') or []
        flipped = shared = 0
        for mi, me in enumerate(geo['Meshes']):
            vbi, ibi = me['VertexBufferIndices'][0], me['IndexBufferIndices'][0]
            if vbi < 0 or ibi < 0: continue
            mine = dict(signs, **(mesh_signs or {}).get(mi, {}))
            parts = [pt for pt in me['Parts'] if 0 <= pt['MaterialIndex'] < len(mats) and mats[pt['MaterialIndex']].get(
                'RenderMethod') and mats[pt['MaterialIndex']]['RenderMethod'][1].rpartition('\\')[2] in mine]
            if not parts: continue
            ci, zaxis = (mesh_space or {}).get(mi, (0, (0.0, 0.0, 1.0)))
            if zaxis is None:
                note('rain faces left: instances of the mesh differ in orientation', (ref[1], mi)); continue
            vb, ib = p['vertex'][vbi], p['index'][ibi]
            kinds = geomconv.MCC.get(vb['format'])
            if not kinds or kinds[0] not in ('f3', 'u16x4') or kinds[1] not in ('f2', 'u16x2') or len(kinds) < 5:
                continue
            packed = kinds[0] == 'u16x4'
            cb = comp[ci] if packed and ci < len(comp) else None
            if packed and cb is None: continue
            stride = sum(geomconv.SIZE[k] for k in kinds)
            offs = list(np.cumsum([0] + [geomconv.SIZE[k] for k in kinds]))
            o, io = vb['addr'] & 0x1fffffff, ib['addr'] & 0x1fffffff
            idx = np.frombuffer(bytes(req[io:io + ib['size']]), '<u2')
            strip = me.get('IndexBufferType') == 5
            def pos(v):
                if not packed: return np.array(struct.unpack_from('<3f', req, o + v * stride))
                x = struct.unpack_from('<4H', req, o + v * stride)
                return np.array([cb[a][0] + x[i] / 65535.0 * (cb[a][1] - cb[a][0]) for i, a in enumerate('XYZ')])
            def tv(v):
                if not packed: return struct.unpack_from('<f', req, o + v * stride + offs[1] + 4)[0]
                return struct.unpack_from('<H', req, o + v * stride + offs[1] + 2)[0] / 65535.0
            wrong, right = set(), set()
            for pt in me['Parts']:
                rm = mats[pt['MaterialIndex']].get('RenderMethod') if 0 <= pt['MaterialIndex'] < len(mats) else None
                sign = mine.get(rm[1].rpartition('\\')[2]) if rm else None
                f = pt['FirstIndex'][0] if isinstance(pt['FirstIndex'], tuple) else pt['FirstIndex']
                c = pt['IndexCount'][0] if isinstance(pt['IndexCount'], tuple) else pt['IndexCount']
                ii = idx[f:f + c]
                for k in (range(c - 2) if strip else range(0, c - 2, 3)):
                    a, b, cc = int(ii[k]), int(ii[k + 1]), int(ii[k + 2])
                    if a == b or b == cc or a == cc: continue
                    if sign is None:
                        right.update((a, b, cc)); continue
                    P = np.array([pos(b) - pos(a), pos(cc) - pos(a)])
                    T = np.array([tv(b) - tv(a), tv(cc) - tv(a)])
                    g = np.linalg.lstsq(P, T, rcond=None)[0]
                    gz = float(np.dot(g, zaxis))
                    if counting is not None and abs(gz) >= 1e-6 and rm[1].rpartition('\\')[2] in signs:
                        counting.setdefault(rm[1].rpartition('\\')[2], [0, 0])[1 if gz > 0 else 0] += 1
                    if abs(gz) < 1e-6: right.update((a, b, cc))
                    elif (gz > 0) == (sign > 0): right.update((a, b, cc))
                    else: wrong.update((a, b, cc))
            if not wrong or counting is not None: continue
            vs = [v for v in wrong if v not in right]
            shared += len(wrong) - len(vs)
            if not packed and vs:
                mid = min(tv(v) for v in vs) + max(tv(v) for v in vs)
            for v in vs:
                t = o + v * stride + offs[1]
                if packed:
                    struct.pack_into('<H', req, t + 2, 65535 - struct.unpack_from('<H', req, t + 2)[0])
                else:
                    struct.pack_into('<f', req, t + 4, mid - struct.unpack_from('<f', req, t + 4)[0])
                bn = o + v * stride + offs[4]
                x, y, z, w = struct.unpack_from('<4h', req, bn)
                struct.pack_into('<4h', req, bn, min(32767, -x), min(32767, -y), min(32767, -z), w)
                flipped += 1
            note('running rain turned to fall down', (ref[1], mi, len(vs)))
        if flipped or shared:
            note('running rain turned to fall down (vertices; shared left)', (ref[1], flipped, shared))
        return bytes(req)

    # {map: {instance name part: {material: the way its rain must run (-1: V decreasing upward)}}}: instanced meshes
    # whose faces of a material all run against its scroll. Sky Bridge's red facade over the red base's central man
    # cannon (sbr_fasad_02_red): its curved window's sbr_window_02_ext (scrolling +V) runs V decreasing upward, so
    # its rain ran up it (asked for, 2026-12-04)
    RAIN_INSTANCE_SIGNS = {'s3d_sky_bridgenew': {'sbr_fasad_02_red': {'sbr_window_02_ext': 1}}}

    def rain_mesh_signs(self, sbsp_ref):
        """{Lbsp mesh: {material: sign}} for the instanced meshes RAIN_INSTANCE_SIGNS names"""
        want = next((v for k, v in self.RAIN_INSTANCE_SIGNS.items() if k in self.mcc_path), None)
        if not want: return {}
        b = self.mcc.read_tag(self.mcc.index[sbsp_ref])
        tr = self.structured(sbsp_ref, b['CollisionBspResource'], 'TagTool.Tags.Resources.StructureBspTagResources', None)
        if not tr: return {}
        igs = tr['InstancedGeometry'][2]
        out = {}
        for inst in b.get('InstancedGeometryInstances', []):
            di = inst['DefinitionIndex']
            if not 0 <= di < len(igs): continue
            for part, signs in want.items():
                if part in (inst.get('Name') or ''):
                    out.setdefault(igs[di]['MeshIndex'], {}).update(signs)
        return out

    def instanced_mesh_space(self, sbsp_ref):
        """{Lbsp mesh: (compression index, world z of the mesh's local axes)} for a BSP's instanced geometry, the axes'
        z None where its instances differ"""
        b = self.mcc.read_tag(self.mcc.index[sbsp_ref])
        tr = self.structured(sbsp_ref, b['CollisionBspResource'], 'TagTool.Tags.Resources.StructureBspTagResources', None)
        if not tr: return {}
        igs = tr['InstancedGeometry'][2]
        out = {}
        for inst in b.get('InstancedGeometryInstances', []):
            di = inst['DefinitionIndex']
            if not 0 <= di < len(igs): continue
            mi, ci = igs[di]['MeshIndex'], igs[di]['CompressionIndex']
            M = inst['Matrix']                 # its axes are unit vectors (Scale apart): only their direction counts
            z = (round(M[2], 3), round(M[5], 3), round(M[8], 3))
            if mi in out and out[mi][1] != z: z = None
            if mi not in out or out[mi][1] is not None:
                out[mi] = (ci, z)
        return out

    def decorator_strips(self, ref, geo):
        """A decorator mesh (non-indexed triangle strips, a subpart a variant) in the 360's layout: the game draws a
        variant's instances as one strip, its subpart repeated, so each subpart begins with its first vertex three
        times and ends with its last three times (degenerate triangles between instances) and has an even count
        (sidewinder's branch, snow_mound). MCC's subparts are bare strips joined by vertices outside them: drawn
        repeated, each instance's last vertex was joined to the next one's first (Reactor's and Diamondback's grass
        stretched across the map). Rebuilds those meshes' vertices; returns {vertex buffer: source vertices}."""
        order = {}
        for mi, me in enumerate(geo.get('Meshes', [])):
            if me.get('Type') != 15 or me['IndexBufferIndices'][0] != -1 or me.get('IndexBufferType') != 5:
                continue
            buffers = [i for i in me['VertexBufferIndices'] if i != -1]
            others = [i for m2, me2 in enumerate(geo['Meshes']) if m2 != mi for i in me2['VertexBufferIndices'] if i != -1]
            if not buffers or any(b in order or b in others for b in buffers):
                note('decorator mesh sharing vertex buffers (strips left as they were)', (ref, mi))
                continue
            seq, spans = [], []
            for sp in me['SubParts']:
                a, n = sp['FirstIndex'][0], sp['IndexCount'][0]
                if n == 0:
                    spans.append((len(seq), 0)); continue
                strip = [a, a] + list(range(a, a + n)) + [a + n - 1, a + n - 1]
                if len(strip) % 2: strip.append(a + n - 1)
                spans.append((len(seq), len(strip)))
                seq += strip
            for sp, (first, count) in zip(me['SubParts'], spans):
                sp['FirstIndex'] = (first,)
                sp['IndexCount'] = (count,)
            for part in me['Parts']:
                subs = spans[part['FirstSubPartIndex']:part['FirstSubPartIndex'] + part['SubPartCount']]
                if subs:
                    part['FirstIndex'] = (subs[0][0],)
                    part['IndexCount'] = (sum(c for _, c in subs),)
            for b in buffers:
                order[b] = seq
            note('decorator strips padded as on the 360', (ref, mi))
        return order

    def mcc_mode(self, ref, t):
        self.geometry(ref, t['Geometry'])
        return t

    # {map: stops more on its graded camera fx}: Reactor, asked for a little brighter again (2026-12-05) after the
    # grading's +0.54 stops outdoors
    EXPOSURE_EXTRA = {'s3d_reactor': 0.25}

    def mcc_cfxs(self, ref, t):
        """camera fx: Halo Online's colour grading (MCC draws it; the 360's camera fx have none) brightness as
        exposure. Reactor's outdoor camera fx grade brightness +0.225 (contrast 0.78), which the 360 dropped, so the
        map drew darker than MCC (asked for, 2026-12-05: slightly too dim). A brightness b lifts a mid grey (0.5) to
        0.5 + b: the auto exposure's target brightness and range are raised by log2((0.5 + b) / 0.5) stops (0.54 for
        Reactor outdoors, 0.06 indoors). Its contrast and the other grading are not drawn."""
        for bc in t.get('ColorGrading', {}).get('BrightnessContrast', []):
            b = bc.get('Brightness', 0.0)
            if not (bc.get('Flags', 0) & 1) or abs(b) < 1e-6 or 0.5 + b <= 0: continue
            stops = math.log2((0.5 + b) / 0.5) + next((v for m, v in self.EXPOSURE_EXTRA.items() if m in self.mcc_path), 0.0)
            e = t['Exposure']
            e['AutoBrightness'] += stops
            e['ExposureRange'] = [x + stops for x in e['ExposureRange']]
            note('camera fx: colour grading brightness as exposure', (ref[1], round(b, 3), round(stops, 3)))
        self.drop_mcc_resources(ref, t)
        return t

    def mcc_skya(self, ref, t):
        # DIAGNOSTIC ONLY (MCC_NO_PATCHY_FOG=1): every atmosphere setting without its patchy fog sheets
        if os.environ.get('MCC_NO_PATCHY_FOG'):
            for s in t.get('AtmosphereSettings', []):
                s['Flags'] &= ~4
            note('DEBUG patchy fog off', ref[1])
        return t

    # effects given a second copy of one of their particle systems, drawn with a copy of its particle converted for
    # the 360: (map, effect) -> (particle, the copy). (None at present: Diamondback's dripping pipe was given converted
    # falling drops beside MCC's on 2026-12-04, which made no difference that showed.)
    EFFECT_PARTICLE_TWINS = {}

    # (map, effect) whose particle systems marked "turn off near fade on enhanced graphics" have it off, as MCC draws
    # them: the 360 fades a particle out as it grows large on screen, which MCC's enhanced graphics turn off. Diamondback's
    # dripping pipe: MCC shows a bright spray of water at the top of the drip by the pipe, the 360 faded it to a small
    # glow (asked for, 2026-12-04). Done with the 360's own override: OverrideNearFade, the override 0.
    EFFECT_NEAR_FADE_OFF = {('s3d_avalanche', ('effe', 'levels\\multi\\s3d_turf\\fx\\dripping_waterpipe\\dripping_waterpipe_point_bright'))}

    # (map, effect, particle): {emitter property: how many times its range}. Diamondback's dripping pipe: MCC shows a
    # bright white puff at the top of the drip (water_spray: alpha at most 0.03 a particle, its size times a scale of
    # 0.015 to 0.012, 0.12 world units at most); the 360 drew nothing that showed, through alpha x6, near fade off, the
    # effect budgets, its event a 360 tick long and its flags kept (2026-12-04, 12-05). Alpha x20 and scale x8 showed
    # it is made (a column of white mist the whole height of the drip, 2026-12-05); MCC's is a small round puff at the
    # top: the particles live 0.3 s, not 2 (falling about 0.75 world units, not the whole drip), and grow to about 0.6
    # (scale x4), alpha x20.
    EFFECT_PARTICLE_PROPERTY_SCALE = {
        ('s3d_avalanche', ('effe', 'levels\\multi\\s3d_turf\\fx\\dripping_waterpipe\\dripping_waterpipe_point_bright'),
         ('prt3', 'levels\\solo\\010_jungle\\fx\\waterfall_stream\\particles\\water_spray')):
            {'ParticleAlpha': (20.0, 1.0), 'ParticleScale': (4.0, None), 'ParticleLifespan': (0.15, None)}}

    @staticmethod
    def scale_particle_property(em, key, k, cap):
        """an emitter property's range times k (at most cap): the function's range (CPU) and its GPU copy"""
        prop = em[key]
        m = prop.get('Mapping', prop)
        d = bytearray(m['Function']['Data'])
        lo, hi = struct.unpack_from('>ff', d, 4)
        f = (lambda x: min(cap, x * k)) if cap is not None else (lambda x: x * k)
        struct.pack_into('>ff', d, 4, f(lo), f(hi))
        m['Function']['Data'] = bytes(d)
        n = 0
        for g in em.get('RuntimeMGpu', {}).get('Functions', []):
            if abs(g['RangeMin'] - lo) < 1e-6 and abs(g['RangeMax'] - hi) < 1e-6 and (lo or hi):
                g['RangeMin'], g['RangeMax'] = f(lo), f(hi); n += 1
        if m.get('RuntimeMConstantValue'):
            m['RuntimeMConstantValue'] = f(m['RuntimeMConstantValue'])
        return lo, hi, n

    # MCC's effect flags (FlagsMCC) -> the 360's (Flags): bits 0-7 the same; MCC's 8 and 9 (heavy performance, half
    # resolution) have no 360 bit; its runtime flags from 10 up are the 360's from 8 up (TagTool's EffectFlags and
    # EffectFlagsMCC). The 360 layout has no FlagsMCC, so every converted effect had lost them: Diamondback's bright
    # dripping pipe lost force looping (set when an effect's events have no delay and no duration) and played its one
    # tick once, so its spray never showed.
    @staticmethod
    def effect_flags_360(m):
        return (m & 0xff) | ((m >> 10) << 8)

    def mcc_effe(self, ref, t):
        if 'FlagsMCC' in t:
            t['Flags'] = self.effect_flags_360(t.pop('FlagsMCC'))
        # MCC's effects run on its 60 Hz tick: an event that lasts one tick is 1/60 s. The 360 ticks at 30 Hz (its own
        # effects' shortest events are 1/30 s), so a 1/60 s event ended before the effect's first update and a
        # particle system whose emission follows its system's age (Diamondback's dripping pipe spray, the bright
        # glow at the top of the drip) never emitted, while the drops, emitting by game time, did. Such events last
        # one 360 tick (TagTool doubles MCC event durations for the same reason).
        short = 0
        for ev in t.get('Events', []):
            for key in ('DurationBounds', 'DelayBounds'):
                b = ev.get(key)
                if b and any(0 < x < 1 / 30 - 1e-6 for x in b):
                    ev[key] = [1 / 30 if 0 < x < 1 / 30 - 1e-6 else x for x in b]; short += 1
        if short: note('effect events under one 360 tick lengthened to 1/30 s', (ref[1], short))
        for (mp, eref), (pref, twin) in self.EFFECT_PARTICLE_TWINS.items():
            if mp not in self.mcc_path or eref != ref: continue
            self.alias[twin] = pref
            for ev in t.get('Events', []):
                for ps in list(ev.get('ParticleSystems', [])):
                    if ps.get('Particle') is not None and tuple(ps['Particle']) == pref:
                        q = copy.deepcopy(ps)
                        q['Particle'] = twin
                        ev['ParticleSystems'].append(q)
                        note('particle system given a converted twin', (ref[1], twin[1]))
        for (mp, eref, pref), props in self.EFFECT_PARTICLE_PROPERTY_SCALE.items():
            if mp not in self.mcc_path or eref != ref: continue
            for ev in t.get('Events', []):
                for ps in ev.get('ParticleSystems', []):
                    if ps.get('Particle') is None or tuple(ps['Particle']) != pref: continue
                    for em in ps['Emitters']:
                        for key, (k, cap) in props.items():
                            note('particle property scaled (to look as MCC draws it)',
                                 (ref[1], pref[1], key, k, self.scale_particle_property(em, key, k, cap)))
        if any(mp in self.mcc_path and eref == ref for mp, eref in self.EFFECT_NEAR_FADE_OFF):
            for ev in t.get('Events', []):
                for ps in ev.get('ParticleSystems', []):
                    if ps.get('Flags', 0) & 0x4000:
                        ps['Flags'] |= 0x800
                        ps['NearFadeOverride'] = 0.0
                        note('particle system near fade turned off (as MCC draws it)', (ref[1], ps['Particle'][1] if ps.get('Particle') else None))
        self.drop_mcc_resources(ref, t)
        return t

    def mcc_decs(self, ref, t):
        self.drop_mcc_resources(ref, t)
        return t

    def structured(self, ref, holder, cls_mcc, cls_360, transform=None):
        d = holder['Gen3ResourceID'][0]
        if d == 0xffffffff: return None
        e = self.mr.entry(d)
        req, opt = self.mr.segments(d) if e['SegmentIndex'] >= 0 else (b'', b'')
        Lm = layouts('MCC')
        tr = ResourceReader('MCC', self.mr.definition(d), e, bytes(req), bytes(opt), sid_str=self.mcc.sid_str,
                            tag_by_datum=self.mcc.tag_by_datum).read_root(struct_key(Lm, cls_mcc))
        if transform: tr = transform(tr)
        return tr

    def atmosphere_by_name(self, ref, t):
        """DIAGNOSTIC ONLY (MCC_ATMOSPHERE_BY_NAME=1): each BSP atmosphere palette entry takes the atmosphere setting of
        its name, none (no distance fog in its clusters) when no setting has that name. The stored index is kept, as Halo
        3 keeps it: by name Sky Bridge and Icebox ('rain'/'indoor', 'snow_heavy'/'snow_light' name no setting) lost
        their fog and Sky Bridge's city floor glared."""
        scn = self.mcc.read_tag(self.mcc.index[self.scenario])
        sky = scn.get('SkyParameters')
        if not sky or sky not in self.mcc.index: return
        names = [a['Name'] for a in self.mcc.read_tag(self.mcc.index[sky])['AtmosphereSettings']]
        for e in t.get('AtmospherePalette', []):
            old = e['AtmosphereSettingIndex']
            e['AtmosphereSettingIndex'] = names.index(e['Name']) if e['Name'] in names else -1
            note('atmosphere palette entry by name', (e['Name'], old, e['AtmosphereSettingIndex']))

    def mcc_sbsp(self, ref, t):
        # the collision: StructureBspTagResources (small collision BSPs only on the 360)
        def small(tr):
            if tr['LargeCollisionBsps'][2]:
                if tr['CollisionBsps'][2] or len(tr['LargeCollisionBsps'][2]) != 1:
                    raise ValueError('large collision BSP: expected one large BSP and no small one')
                tr['CollisionBsps'] = ('block', 1, [largebsp.convert(tr['LargeCollisionBsps'][2][0], t)])
                note('large collision BSP (port layout)', ref)
            return tr
        tr = self.structured(ref, t['CollisionBspResource'], 'TagTool.Tags.Resources.StructureBspTagResources',
                             'TagTool.Tags.Resources.StructureBspTagResources', small)
        if tr is not None:
            w = ResourceWriter(self.w.sids.value, self.w.ref_datum)
            # references inside the resource go through the same decisions
            map_refs(tr, lambda r: self.want(r, 'mcc'))
            key = struct_key(layouts('Original'), 'TagTool.Tags.Resources.StructureBspTagResources')
            dd, req, opt, fx, root = w.write_root(key, tr)
            t['CollisionBspResource']['Gen3ResourceID'] = (self.add_converted(ref, 'structure_bsp_tag_resources', dd, fx, [],
                                                                               root, req, opt),)
        # the BSP's MOPP: surface keys in the 360 layout (moppkeys.py)
        for mc in t['Physics']['CollisionMoppCodes']:
            data = mc['Data']
            raw = bytes((x['Value'] if isinstance(x, dict) else x) & 0xff for x in data)
            new, n = moppkeys.convert_bsp_mopp(raw)
            mc['Data'] = [({'Value': b} if isinstance(x, dict) else b) for x, b in zip(data, new)]
            note('BSP MOPP surface keys rewritten for the 360', (ref, n))
        # surfaces, seams and pathfinding: in an MCC resource, in the 360 tag
        pf = self.structured(ref, t['PathfindingResource'], 'TagTool.Tags.Resources.StructureBspCacheFileTagResources', None)
        if pf is not None:
            t['StructureSurfaces'] = pf['SurfacePlanes'][2]
            t['StructureSurfaceToTriangleMapping'] = pf['Planes'][2]
            t['EdgeToSeamEdge'] = pf['EdgeToSeams'][2]
            if pf['PathfindingData'][2]: note('sbsp pathfinding data dropped', ref)
        t['PathfindingResource'] = {'Gen3ResourceID': (0xffffffff,), 'Unused': 0}
        self.glow.add_bsp(ref, t)
        if os.environ.get('MCC_ATMOSPHERE_BY_NAME'):
            self.atmosphere_by_name(ref, t)
        self.instance_cubemaps(ref, t)
        self.geometry(ref, t['DecoratorGeometry'])
        self.geometry(ref, t['Geometry'])
        return t

    @staticmethod
    def instance_cubemaps(ref, t):
        """Each instanced-geometry instance's dynamic cube map: the cluster cube map sample nearest its bounding sphere
        centre. MCC leaves every instance's CubemapSample at 0 (its renderer picks instances' cube maps itself); the
        360's draws an instance with the one it names (render_structure: instance->cubemap_index), so every building
        block, rock and door reflected cube map 0, wherever that was taken (Diamondback's walls a green and pink sheen).
        That nearest sample is what the maps that keep their instances' cube maps name (Edge 510 of 511, Icebox 1448 of
        1451, Waterfall 1531 of 1532) and what Halo Online's Diamondback names (520 of 520). Only a BSP whose instances
        all say 0 (Diamondback, Reactor, Skybridge) is filled in; the others keep MCC's. Sky Bridge is left at 0: Halo
        Online's own Sky Bridge BSP (ElDewrito's, the same 27 cube maps) names cube map 0 for all 1146 instances.
        MCC_NO_INSTANCE_CUBEMAPS=1 (testing) fills none."""
        if ref[1].rpartition('\\')[2] in HALO_ONLINE_INSTANCE_CUBEMAP_0:
            note('instance cube maps left at 0 (as Halo Online names them)', ref); return
        if os.environ.get('MCC_NO_INSTANCE_CUBEMAPS'):
            note('TEST instance cube maps left as MCC has them', ref); return
        samples = [(cc['Position'], cc['CubemapBitmapIndex']) for cl in t.get('Clusters', [])
                   for cc in cl.get('ClusterCubemaps', []) if cc.get('CubemapBitmapIndex', -1) >= 0]
        instances = t.get('InstancedGeometryInstances', [])
        if len(set(s[1] for s in samples)) < 2: return
        if any(isinstance(i.get('CubemapSample'), dict) and i['CubemapSample'].get('BitmapIndex0', 0) != 0 for i in instances):
            return
        changed = 0
        for inst in instances:
            cs = inst.get('CubemapSample')
            if not isinstance(cs, dict) or 'BitmapIndex0' not in cs: continue
            p = inst['WorldBoundingSphereCenter']
            best = min(samples, key=lambda s: sum((a - b) ** 2 for a, b in zip(s[0], p)))[1]
            if cs['BitmapIndex0'] != best: changed += 1
            cs['BitmapIndex0'] = best
        note('instance cube maps set to the nearest cluster sample', (ref, changed))

    def water_meshes(self, lr, lb):
        """build360.halo3_water specs for the water meshes of lightmap BSP lr (its BSP's parts say which parts are water,
        a water render method, and their index ranges)"""
        sb = ('sbsp', lr[1])
        if sb not in self.mcc.index: return []
        bsp = self.mcc.read_tag(self.mcc.index[sb])
        mats = bsp['Materials']
        out = []
        for mi, me in enumerate(lb['Geometry']['Meshes']):
            vb, ib = me['VertexBufferIndices'], me['IndexBufferIndices']
            if vb[6] == -1 or vb[7] == -1 or mi >= len(bsp['Geometry']['Meshes']): continue
            parts = []
            for pt in bsp['Geometry']['Meshes'][mi]['Parts']:
                rm = mats[pt['MaterialIndex']]['RenderMethod'] if pt['MaterialIndex'] >= 0 else None
                if rm and rm[0] == 'rmw ':
                    first = pt['FirstIndex'][0] if isinstance(pt['FirstIndex'], tuple) else pt['FirstIndex']
                    count = pt['IndexCount'][0] if isinstance(pt['IndexCount'], tuple) else pt['IndexCount']
                    parts.append((first, count))
            if parts:
                out.append({'vb6': vb[6], 'vb7': vb[7], 'ib0': ib[0], 'parts': parts})
                note('water mesh rebuilt in Halo 3 layout', (lr[1], mi, parts))
        return out

    def mcc_sLdT(self, ref, t):
        maps = []
        for r in t.get('PerPixelLightmapDataReferences', []):
            lr = r.get('LightmapBspData') if isinstance(r, dict) else None
            if lr is None:
                lr = next((v for v in r.values() if isinstance(v, tuple)), None) if isinstance(r, dict) else None
            if lr is None or lr not in self.mcc.index: continue
            lb = self.mcc.read_tag(self.mcc.index[lr])
            rain = None
            if self.rain_map() and ('sbsp', lr[1]) in self.mcc.index:
                rain = (self.mcc.read_tag(self.mcc.index[('sbsp', lr[1])])['Materials'],
                        self.instanced_mesh_space(('sbsp', lr[1])), None, self.rain_mesh_signs(('sbsp', lr[1])))
            if ('sbsp', lr[1]) in self.mcc.index:
                self.glow.add_lightmap(lr, lb['Geometry'], self.mcc.read_tag(self.mcc.index[('sbsp', lr[1])])['Materials'])
            self.geometry(ref, lb['Geometry'], self.water_meshes(lr, lb), rain=rain)
            maps.append(lb)
        t['Lightmaps'] = maps
        t['PerPixelLightmapDataReferences'] = []
        t['PerVertexLightmapDataReferences'] = []
        return t

    # ---------------------------------------------------------------- scripts
    HS = None

    def hs_tables(self):
        if Converter.HS is None:
            hs = json.load(open('/home/claude/mcc/out/hs_tables.json'))
            fmap = {int(k): v for k, v in hs['Scripts']['map'].items()}
            fname = {int(k): v for k, v in hs['Scripts']['mcc_names'].items()}
            gmap = {int(k): v for k, v in hs['Globals']['map'].items()}
            h360 = {v: int(k) for k, v in hs['Scripts']['map'].items() if v is not None}
            # MCC-only functions and their 360 equivalents
            wake = next(int(k) for k, v in fname.items() if v == 'wake')
            extra = {'mp_wake_script': fmap[wake]}
            for op, name in fname.items():
                if fmap.get(op) is None and name in extra: fmap[op] = extra[name]
            Converter.HS = (fmap, fname, gmap)
        return Converter.HS

    WIDTHS = [4, 4, 4, 4, 4, 1, 4, 2, 4, 4, 2, 4, 4, 2, 2, 2, 2, 2, 4, 4, 2, 2, 2, 2, 4, 2, 2, 2, 2, 4] + [4] * 20 + \
        [2] * 15 + [4] * 5 + [4, 4, 2, 2, 2, 2, 2, 2, 2, 4, 4, 4, 4]

    def width(self, vt, flags):
        if not (flags & 1) or (flags & 4): return 4
        return self.WIDTHS[vt] if vt < len(self.WIDTHS) else 4

    # objects MCC's scenario places that Halo Online's (ElDewrito's) own scenario for the map does not have
    # effect scenery placed (created) first, in this order. Diamondback's dripping pipe and its splash, then the man
    # cannon trails: with the trails first the pipe, created among the last, showed its spray and none of its drops,
    # which it had while it came before them (2026-12-03, 12-04 morning)
    EFFECT_SCENERY_FIRST = {'s3d_avalanche': ('dripping_waterpipe_point_bright', 'waterfall_end_small', 'av_mancannon')}
    NOT_IN_HALO_ONLINE = {
        # Reactor's electric arc from the broken pipes to the man cannon (effect scenery driving a light volume):
        # ElDewrito's tags have neither this effect scenery nor its effect
        ('efsc', 'levels\\multi\\s3d_reactor\\fx\\mancannon\\mancannon'),
    }

    # MCC's object placement flags (FlagsMCC, its own bit order) -> the 360's (Flags): bit in MCC -> bit on the 360.
    # Dropped before (the 360 layout has no FlagsMCC), so every placement lost its flags: Sky Bridge's two TRAXUS crates
    # (crate_tech_semi_short, not automatically created) were created inside the red and blue Cobb crates. Not
    # automatically is kept for scenery alone: Diamondback's nine equipment placements marked so (bubble shields, power
    # drains, regenerators, a trip mine) stay created, as asked (2026-12-04).
    PLACEMENT_FLAGS_MCC = {0: 0, 1: 4, 2: 5, 3: 6, 4: 7, 5: 8, 6: 9, 8: 10}      # MCC bit 7 (pvs bound): no 360 bit
    NOT_AUTOMATICALLY_KEPT = ('Scenery',)

    def placement_flags(self, t):
        changed = collections.Counter()
        for key, block in t.items():
            if not isinstance(block, list): continue
            for v in block:
                pf = v.get('PlacementFlags') if isinstance(v, dict) else None
                if not isinstance(pf, dict) or 'FlagsMCC' not in pf: continue
                m = pf['FlagsMCC']
                if key not in self.NOT_AUTOMATICALLY_KEPT: m &= ~1
                v['PlacementFlags'] = {'Flags': sum(1 << b360 for bm, b360 in self.PLACEMENT_FLAGS_MCC.items()
                                                    if m & (1 << bm))}
                if m: changed[(key, m)] += 1
        if changed:
            note('object placement flags kept (block, MCC flags: count)', dict(changed))

    # respawn points placed in a campaign scenario made a multiplayer one (Digsite's E3 2006, High Charity prototype
    # have only their one player starting location): eight about it, a metre and a quarter out, facing its way
    RESPAWN_POINT = ('scen', 'objects\\multi\\spawning\\respawn_point')

    def campaign_respawn_points(self, t):
        if t.get('MapType') == 1 or not t.get('PlayerStartingLocations'):
            return
        import math
        pal = t.setdefault('SceneryPalette', [])
        pal.append(dict(pal[0], Object=self.RESPAWN_POINT) if pal else {'Object': self.RESPAWN_POINT})
        index = len(pal) - 1
        template = t['Scenery'][0] if t.get('Scenery') else None
        placed = []
        unique = max([e['UniqueHandle'][0] for e in t.get('Scenery', []) if e.get('UniqueHandle')] + [0x30000000]) + 1
        spots = []
        for start in t['PlayerStartingLocations']:
            x, y, z = start['Position']
            yaw = start['Facing'][0]
            for k in range(8):
                a = 2 * math.pi * k / 8
                spots.append(((x + 1.25 * math.cos(a), y + 1.25 * math.sin(a), z + 0.1) if k else (x, y, z + 0.1), yaw))
        # and where the level's own bipeds, weapons and equipment stand (on open floor): multiplayer spawns only where
        # a biped fits (game_engine_unit_can_spawn_at_location_unobstructed), which a campaign start need not. Flood
        # Tunnels' one start is against a tunnel wall, so none of its points fitted and no player ever spawned.
        for block in ('Bipeds', 'Weapons', 'Equipment'):
            for o in t.get(block) or []:
                x, y, z = o['Position']
                if len(spots) < 32:
                    spots.append(((x, y, z + 0.15), o['Rotation'][0] if o.get('Rotation') else 0.0))
        for pos, yaw in spots:
            e = self.respawn_entry(template)
            e.update(PaletteIndex=index, Position=pos, Rotation=(yaw, 0.0, 0.0), UniqueHandle=(unique + len(placed),))
            placed.append(e)
        t.setdefault('Scenery', []).extend(placed)
        note('campaign scenario: respawn points placed', len(placed))

    @staticmethod
    def respawn_entry(template):
        import copy
        mp = {'Symmetry': 0, 'EngineFlags': 0, 'Team': 8, 'SpawnOrder': 0, 'QuotaMinimum': 0, 'QuotaMaximum': 0,
              'SpawnFlags': 0, 'SpawnTime': 0, 'AbandonTime': 0, 'RemappingPolicy': 0, 'Shape': 0,
              'TeleporterChannel': 0, 'Pad0': b'',
              'MapVariantParent': {'Padding': b'', 'NameIndex': -1, 'ParentMarker': '', 'ConnectionMarker': ''},
              'BoundaryWidthRadius': 0.0, 'BoundaryBoxLength': 0.0, 'BoundaryPositiveHeight': 0.0,
              'BoundaryNegativeHeight': 0.0, 'RespawnWeight': 0.0}
        if template is not None:
            e = copy.deepcopy(template)
            e.update(NameIndex=-1, Scale=0.0, NodeOrientations=[], Variant='', ActiveChangeColors=0,
                     PathfindingReferences=[], AiSpawningSquad=-1, EditorFolder=-1 if 'EditorFolder' in e else 0,
                     UniqueHandle=(-1,), Multiplayer=dict(e.get('Multiplayer', {}), **mp))
            e['ParentId'] = {'Padding': b'', 'NameIndex': -1, 'ParentMarker': '', 'ConnectionMarker': ''}
            return e
        return {'PaletteIndex': 0, 'NameIndex': -1, 'PlacementFlags': {'FlagsMCC': 0}, 'Position': (0.0, 0.0, 0.0),
                'Rotation': (0.0, 0.0, 0.0), 'Scale': 0.0, 'NodeOrientations': [], 'TransformFlags': 0,
                'ManualBspFlags': 0, 'LightAirprobeName': '', 'UniqueHandle': (-1,), 'OriginBspIndex': 0,
                'ObjectType': {'Halo3Retail': 6}, 'Source': 1, 'BspPolicy': 0, 'EditingBoundToBsp': 0,
                'EditorFolder': -1, 'ParentId': {'Padding': b'', 'NameIndex': -1, 'ParentMarker': '',
                                                 'ConnectionMarker': ''},
                'CanAttachToBspFlags': 1, 'Padding4': b'', 'Variant': '', 'ActiveChangeColors': 0,
                'PrimaryColor': (0,), 'SecondaryColor': (0,), 'TertiaryColor': (0,), 'QuaternaryColor': (0,),
                'PathfindingPolicy': 0, 'LightmappingPolicy': 0, 'PathfindingReferences': [], 'HavokMoppIndex': 0,
                'AiSpawningSquad': -1, 'Multiplayer': mp}

    def mcc_scnr(self, ref, t):
        self.campaign_respawn_points(t)
        self.placement_flags(t)
        if self.ho_scenario is not None and os.environ.get('MCC_HO_EFFECTS'):
            # Halo Online's effect scenery in place of MCC's (MCC_HO_EFFECTS=1; MCC's is the reference, the default)
            self.ho_effects(t)
        for pal in ('EffectSceneryPalette', 'MachinePalette', 'SceneryPalette', 'CratePalette', 'ControlPalette'):
            for e in t.get(pal, []):
                # DIAGNOSTIC ONLY (MCC_DEBUG_UNPLACE=name,name): leave these objects unplaced
                if e.get('Object') and e['Object'][1].rpartition('\\')[2] in os.environ.get('MCC_DEBUG_UNPLACE', '').split(','):
                    note('DEBUG object unplaced', e['Object'][1]); e['Object'] = None; continue
                if e.get('Object') and tuple(e['Object']) in self.NOT_IN_HALO_ONLINE:
                    note('palette entry left empty (not in Halo Online)', e['Object'][1])
                    e['Object'] = None
        # effect scenery of this palette entry placed (created) first. Diamondback's man cannon trails: the first three
        # of the eight created, wherever they stand (swapping places moved the missing trails), showed no trail when
        # created after the map's 74 other effect scenery; created first, all eight do. (MCC_DEBUG_EFSC_FIRST=name: any
        # map, testing.)
        firsts = os.environ.get('MCC_DEBUG_EFSC_FIRST')
        firsts = tuple(firsts.split(',')) if firsts else self.EFFECT_SCENERY_FIRST.get(ref[1].rpartition('\\')[2], ())
        if firsts:
            pal = t.get('EffectSceneryPalette', [])
            leaf = lambda e: pal[e['PaletteIndex']]['Object'][1].rpartition('\\')[2] \
                if 0 <= e['PaletteIndex'] < len(pal) and pal[e['PaletteIndex']]['Object'] else None
            es = t.get('EffectScenery', [])
            t['EffectScenery'] = [e for f in firsts for e in es if leaf(e) == f] + [e for e in es if leaf(e) not in firsts]
            note('effect scenery placed first', [(f, sum(1 for e in es if leaf(e) == f)) for f in firsts])
        # DIAGNOSTIC ONLY (MCC_DEBUG_SWAP_EFSC=a:b,c:d): effect scenery a and b trade places (position and rotation), so
        # objects created in another order stand where the others stood
        for pair in [x for x in os.environ.get('MCC_DEBUG_SWAP_EFSC', '').split(',') if x]:
            a, b = (int(x) for x in pair.split(':'))
            es = t.get('EffectScenery', [])
            for key in ('Position', 'Rotation'):
                es[a][key], es[b][key] = es[b][key], es[a][key]
            note('DEBUG effect scenery swapped', (a, b))
        fmap, fname, gmap = self.hs_tables()
        begin_360 = fmap[next(op for op, n in fname.items() if n == 'begin')]
        self.late = []
        E = t['ScriptExpressions']
        # script calls (flag 2) carry a script index, and so does their name node
        script_names = set()
        for e in E:
            if e['Flags'] != 0xBABA and e['Flags'] & 2 and not e['Flags'] & 1:
                script_names.add(int.from_bytes(bytes(e['Data']), 'little') & 0xffff)
        # MCC's mp_wake_script names its script by a string (value type 9: a script-string address); the 360's wake,
        # which it maps to, takes a script reference (value type 10: the script's index, as retail: 0036ffff). Kept
        # as a string, wake got a string offset for a script index and Icebox's train and hornet never woke.
        wake_args = {}
        script_index = {sc['ScriptName'].split(b'\0')[0].decode('latin-1'): k for k, sc in enumerate(t['Scripts'])}
        strings = bytes(t.get('ScriptStrings') or b'')
        nxt = lambda e: (e['NextExpressionHandle'][0] if isinstance(e['NextExpressionHandle'], tuple)
                         else e['NextExpressionHandle']) & 0xffff
        for i, e in enumerate(E):
            if e['Flags'] == 0xBABA or e['Flags'] & 0x17 or fname.get(e['Opcode']) != 'mp_wake_script': continue
            fn = int.from_bytes(bytes(e['Data']), 'little') & 0xffff
            a = nxt(E[fn])
            if a == 0xffff: continue
            sa = E[a]['StringAddress']
            name = strings[sa:strings.index(b'\0', sa)].decode('latin-1') if sa is not None and 0 <= sa < len(strings) else None
            if name in script_index:
                wake_args[a] = script_index[name]
            else:
                note('mp_wake_script of an unknown script', name)
        for i, e in enumerate(E):
            f = e['Flags']
            if f == 0xBABA: continue
            if i in wake_args:
                e['ValueType'] = {'Halo3Retail': 10} if isinstance(e['ValueType'], dict) else 10
                e['Opcode'] = 10
                e['Data'] = list(wake_args[i].to_bytes(2, 'big') + b'\xff\xff')
                note('mp_wake_script argument made a script reference', wake_args[i])
                continue
            vt = e['ValueType']['Halo3Retail'] if isinstance(e['ValueType'], dict) else e['ValueType']
            if i not in script_names and ((f & 1 and vt == 2) or (f & 0x17) == 0):
                new = fmap.get(e['Opcode'])
                if new is None:
                    # made a begin (its arguments evaluated, nothing done): left as it was, MCC's opcode named
                    # another 360 function (Digsite's Shaft: camera_set_flying_cam_at_point,
                    # budget_resource_get_looping_sound in the mission scripts it carries)
                    note('script function without a 360 equivalent (made a begin)', fname.get(e['Opcode'], e['Opcode']))
                    e['Opcode'] = begin_360
                else:
                    e['Opcode'] = new
            w = self.width(vt, f)
            raw = bytes(e['Data'])
            v = int.from_bytes(raw[:w], 'little')
            if f & 4 and v & 0x8000:
                g = gmap.get(v & 0x7fff)
                if g is None: note('script engine global without a 360 equivalent', v & 0x7fff)
                else: v = 0x8000 | g
            if (f & 1) and not (f & 0x16) and 33 <= vt <= 49 and v != 0xffffffff and w == 4:
                tag = self.mcc.tag_by_datum(v)
                self.late.append((e, 'tag', self.want(tag, 'mcc') if tag else None)); continue
            if (f & 1) and not (f & 0x16) and vt == 11 and w == 4:
                self.late.append((e, 'sid', self.mcc.sid_str(v))); continue
            if (f & 1) and not (f & 0x16) and 65 <= vt <= 71 and w == 4:
                # an object-typed constant (object .. effect scenery) is two shorts, the object name index and -1
                # (retail 030_outskirts: scenery 0036ffff); taken as one long it came out ffff006e, the game read
                # name -1 and every scenery_animation_start (Icebox's hornet and train) got no scenery
                e['Data'] = list(raw[1::-1] + raw[3:1:-1] + raw[4:])
                continue
            e['Data'] = list(v.to_bytes(w, 'big') + raw[w:])
        self.forge_palette_360_only(t)
        if self.ho_variants_wanted():
            self.ho_variant_palettes(t)
        if not t.get('SandboxBudget'):
            # Skybridge's MCC scenario has a Forge budget of 0 (nothing could be placed); it takes Reactor's, whose
            # palette it shares entry for entry
            t['SandboxBudget'] = 5000.0
            note('Forge budget 0 set to 5000', self.scenario[1])
        return t

    def simulation_definition_table(self):
        """scenario.simulation_definition_table: the tags the simulation sends by index (12 bits) instead of datum
        (simulation_write/read_definition_index, a binary search with a 32-bit a - b compare). Built when a map is
        compiled, so MCC's scenario has none; empty, every Forge spawn request decoded to definition -1 and placing an
        object crashed in game_engine_sandbox_find_placement_point. Retail lists every object tag (any group
        derived from obje), effect and damage effect, sorted by datum as a signed long (sidewinder: 1523 entries)."""
        obj = {g[0] for g in self.donor.groups if 'obje' in g}
        obj |= {'obje', 'bipd', 'bloc', 'crea', 'ctrl', 'efsc', 'eqip', 'gint', 'mach', 'proj', 'scen', 'ssce', 'term',
                'vehi', 'weap', 'effe', 'jpt!'}
        signed = lambda v: v - (1 << 32) if v >= 1 << 31 else v
        datums = sorted((self.w.datum(i) for i, (g, n, tree) in enumerate(self.w.tags) if g in obj and tree is not None),
                        key=signed)
        if len(datums) >= 4095:
            raise ValueError('simulation definition table: %d tags, the simulation sends 12 bits' % len(datums))
        if datums and signed(datums[-1]) - signed(datums[0]) >= 1 << 31:
            raise ValueError('simulation definition table: datums span more than a 32-bit compare orders')
        scnr = self.w.tags[self.w.tag_index[self.scenario]][2]
        scnr['SimulationDefinitionTable'] = [{'Tag': d} for d in datums]
        note('simulation definition table', len(datums))

    def forge_palette_360_only(self, t):
        """Forge (sandbox) palettes keep only objects taken from 360 maps, once each: MCC-only objects, entries whose
        object was removed (a null object crashed Forge on entry) and duplicates left by substitutions go. Objects
        already placed in the map stay placed."""
        retail = self.retail_forge_names()
        snow_map = self.scenario[1].split('\\')[-1] in self.SNOW_MAPS
        standard_of = {v: k for k, v in self.SNOW_VEHICLES.items()}
        for key in [k for k in t if k.startswith('Sandbox') and isinstance(t[k], list)]:
            kept, seen = [], set()
            for e in t[key]:
                o = e.get('Object')
                if o and o[0] == 'vehi':
                    # one vehicle of each kind: the snow variant on a snow map, the standard one elsewhere
                    std = standard_of.get(o[1]) or self.subs.get(o[1], o[1])
                    std = standard_of.get(std, std)
                    want = self.SNOW_VEHICLES.get(std, std) if snow_map else std
                    if ('vehi', want) not in self.S.where and ('vehi', want) not in self.DERIVED: want = std
                    if want != o[1]: note('Forge palette vehicle variant', (o[1], want))
                    o = e['Object'] = ('vehi', want)
                    r = o
                else:
                    r = (o[0], self.subs.get(o[1], o[1])) if o else None
                # a DERIVED object takes the retail Forge name of the object it is a variant of
                look = ('vehi', standard_of.get(r[1], r[1])) if r and r in self.DERIVED else r
                # Digsite's own objects (the Vortex) are ported: their names come from FORGE_NAMES
                own = r is not None and r[1] in FORGE_NAMES and r in self.mcc.index
                why = ('no object' if r is None else 'removed' if r in self.removed else
                       None if own and r not in seen else
                       'MCC-only' if r not in self.S.where and r not in self.DERIVED else
                       'in no retail Forge palette' if '|'.join(look) not in retail['by_object'] else
                       'duplicate' if r in seen else None)
                if why:
                    note('Forge palette entry dropped (%s)' % why, (key, o[1] if o else None)); continue
                # the menu shows the name through the game's text: an MCC-only name shows blank, so an entry takes
                # the name retail Forge gives the object
                name = e['Name'] if isinstance(e['Name'], str) else self.mcc.sid_str(e['Name'])
                if own:
                    note('Forge palette entry ported (Digsite)', (key, r[1], name))
                elif name not in retail['names']:
                    names = retail['by_object']['|'.join(look)]
                    e['Name'] = max(names, key=names.get)
                    note('Forge palette name from retail', (name, e['Name']))
                seen.add(r); kept.append(e)
            t[key] = self.forge_order(key, kept)

    def forge_order(self, key, entries):
        """a Forge palette in the stock maps' order, Sandbox's (asked for, 2026-12-05): entries Sandbox's palette has
        (by Forge name) in its order; the others, the map's own pieces, first in Scenery (as Sandbox lists its own
        sand_ pieces before the common ones) and last in the other palettes, in the order they came"""
        if not hasattr(self, '_sandbox_forge'):
            self._sandbox_forge = {}
            path = next((p for p in self.S.order if os.path.basename(p) == 'sandbox.map'), None)
            if path is not None:
                c = self.S.cache(path)
                st = c.read_tag(c.index[[k for k in c.index if k[0] == 'scnr'][0]])
                for k in [k for k in st if k.startswith('Sandbox') and isinstance(st[k], list)]:
                    names = [e['Name'] if isinstance(e['Name'], str) else c.sid_str(e['Name']) for e in st[k]]
                    self._sandbox_forge[k] = {n: i for i, n in reversed(list(enumerate(names)))}
            else:
                note('Forge palette order: no sandbox.map among the 360 maps')
        order = self._sandbox_forge.get(key, {})
        name = lambda e: e['Name'] if isinstance(e['Name'], str) else self.mcc.sid_str(e['Name'])
        known = sorted((e for e in entries if name(e) in order), key=lambda e: order[name(e)])
        own = [e for e in entries if name(e) not in order]
        out = own + known if key == 'SandboxScenery' else known + own
        if [name(e) for e in out] != [name(e) for e in entries]:
            note('Forge palette ordered as Sandbox', (key, [name(e) for e in out]))
        return out

    def retail_forge_names(self):
        """the names retail Forge palettes give their objects (every 360 multiplayer scenario's sandbox blocks)"""
        path = '/home/claude/mcc/maps/forge_names.json'
        if os.path.exists(path):
            return json.load(open(path))
        by_object, names = {}, set()
        for p in self.S.order:
            b = os.path.basename(p)
            if b[0].isdigit(): continue
            c = self.S.cache(p)
            t = c.read_tag(c.index[[k for k in c.index if k[0] == 'scnr'][0]])
            for key in [k for k in t if k.startswith('Sandbox') and isinstance(t[k], list)]:
                for e in t[key]:
                    n = e['Name'] if isinstance(e['Name'], str) else c.sid_str(e['Name'])
                    names.add(n)
                    if e['Object']:
                        d = by_object.setdefault('|'.join(e['Object']), {})
                        d[n] = d.get(n, 0) + 1
        out = {'names': sorted(names), 'by_object': by_object}
        os.makedirs(os.path.dirname(path), exist_ok=True)
        json.dump(out, open(path, 'w'), indent=0)
        return out

    def finish_scripts(self):
        for e, kind, val in getattr(self, 'late', []):
            if kind == 'tag':
                v = self.w.ref_datum(val) if val else 0xffffffff
            else:
                v = self.w.sids.value(val) if val else 0
            e['Data'] = list(v.to_bytes(4, 'big'))

    def mcc_snd_(self, ref, t):
        return self.sounds.mcc_sound(ref, t)

    def mcc_jmad(self, ref, t):
        # the animation data: ModelAnimationTagResource, each member's codec data byte-swapped by the port's own
        # converter (animconv.py); the tag itself is written as any other
        for rg in t['ResourceGroups']:
            holder = rg['ResourceReference']
            tr = self.structured(ref, holder, 'TagTool.Tags.Resources.ModelAnimationTagResource',
                                 'TagTool.Tags.Resources.ModelAnimationTagResource')
            if tr is None: continue
            for m in tr['GroupMembers'][2]:
                kind, part, data = m['AnimationData']
                if data: m['AnimationData'] = (kind, part, animconv.to_360(m, data))
            map_refs(tr, lambda r: self.want(r, 'mcc'))
            w = ResourceWriter(self.w.sids.value, self.w.ref_datum)
            key = struct_key(layouts('Original'), 'TagTool.Tags.Resources.ModelAnimationTagResource')
            dd, req, opt, fx, root = w.write_root(key, tr)
            holder['Gen3ResourceID'] = (self.add_converted(ref, 'model_animation_tag_resource', dd, fx, [], root, req,
                                                           opt),)
            note('MCC animation converted', (ref[1], len(tr['GroupMembers'][2])))
        return t


if __name__ == '__main__':
    conv = Converter(sys.argv[1], sys.argv[3] if len(sys.argv) > 3 else 'sidewinder')
    conv.run(sys.argv[2])
