"""Decide, for an MCC map, where every tag of the converted map comes from: a 360 map (with that map's dependencies)
or the MCC map (converted). Substitutions (mcc/substitutions.json) redirect references first.

plan(mcc_path, donor_name) -> dict (group, name) -> ('360', map name) | ('mcc', None)
"""
import json, os, sys, glob, collections
sys.path.insert(0, '/home/claude/mcc/conv')
from caches import Cache

H3_DIRS = ['/home/claude/h3maps/nf', '/home/claude/h3maps/req']
# MCC_GAME=odst: the retail ODST 360 maps (h100, sc100, sc110 and mainmenu; shared and campaign hold no tags)
ODST = os.environ.get('MCC_GAME') == 'odst'
ODST_DIR = '/home/claude/odst360'
ODST_ORDER = ['h100', 'sc100', 'sc110', 'mainmenu']
# retail maps read only for the tags ODST_PREFER names (and what those tags reference)
ODST_EXTRA = ['l200']
# global tags every map has; always the donor's. Not camera fx settings (cfxs): a map's own (the scenario's default
# camera fx: its exposure, bloom and self-illumination scale) is its look; the donor's made Lockup two stops and Sky
# Bridge one stop brighter than Halo Online. Both games' global default (globals\default, what a field flagged
# use-default falls back to) is the same.
DONOR_ONLY = {'matg', 'mulg', 'ugh!', 'zone', 'play', 'draw', 'rasg', 'gpdt', 'gldf', 'wgtz', 'wigl', 'sncl', 'snmx',
              'sfx+', 'pdm!', 'vmdx', 'perf', 'scnr'}
NEVER_FROM_MCC = {'cmpu', 'rsod'} if os.environ.get('MCC_GAME') == 'odst' else {'cmpu', 'rsod', 'Lbsp'}


def load_subs():
    s = json.load(open('/home/claude/mcc/substitutions_odst.json' if os.environ.get('MCC_GAME') == 'odst' else '/home/claude/mcc/substitutions.json'))
    out = {}
    for g in ('weap', 'vehi'):
        for a, b in s.get(g, {}).items():
            out[a] = b.split(' (')[0]
    # sounds by (group, name): sound scenery (ssce) objects share their looping sound's name and stay; particles
    # by (group, name) as well (Mombasa Streets' MCC-only rolling fire given stock ODST's)
    for g in ('lsnd', 'snd!', 'prt3'):
        for a, b in s.get(g, {}).items():
            out[(g, a)] = b
    return out


def ref_iter(tree):
    """every (group, name) reference in a tag tree"""
    st = [tree]
    while st:
        v = st.pop()
        if isinstance(v, dict): st.extend(v.values())
        elif isinstance(v, list): st.extend(v)
        elif isinstance(v, tuple) and len(v) == 2 and isinstance(v[0], str) and isinstance(v[1], str) and len(v[0]) == 4:
            yield v


class Sources:
    def __init__(self, donor):
        if ODST:
            names = [donor] + [n for n in ODST_ORDER if n != donor]
            self.order = [os.path.join(ODST_DIR, n + '.map') for n in names]
            extra = [os.path.join(ODST_DIR, n + '.map') for n in ODST_EXTRA if os.path.exists(os.path.join(ODST_DIR, n + '.map'))]
            self.caches = {}
            self.where = {}
            for p in self.order:
                for i, g, n in self.cache(p).tags():
                    self.where.setdefault((g, n), p)
            for ref, name in ODST_PREFER.items():
                p = os.path.join(ODST_DIR, name + '.map')
                if (p in self.order or p in extra) and ref in self.cache(p).index:
                    self.where[ref] = p
            self.order += extra
            return
        paths = []
        for d in H3_DIRS:
            paths += sorted(glob.glob(os.path.join(d, '*.map')))
        paths = [p for p in paths if not os.path.basename(p).startswith('sharedmcc') and not p.endswith(('shared.map', 'mainmenu.map'))]
        donor_path = [p for p in paths if os.path.basename(p) == donor + '.map'][0]
        mp = [p for p in paths if not os.path.basename(p)[0].isdigit() and p != donor_path]
        sp = [p for p in paths if os.path.basename(p)[0].isdigit()]
        self.order = [donor_path] + mp + sp
        self.caches = {}
        self.where = {}
        for p in self.order:
            c = self.cache(p)
            for i, g, n in c.tags():
                self.where.setdefault((g, n), p)

    def cache(self, p):
        if p not in self.caches: self.caches[p] = Cache(p)
        return self.caches[p]


# ODST tags taken from a given retail map although another (earlier) has them: each retail map carries its own cut of
# a shared animation graph. The player's (and the graph inheriting from it: a child's modes index its parent's
# animations, so both come from one map) from Data Hive (l200), whose cut has the flamethrower's (weapon type ftt);
# h100's and sc100's have none, and Digsite's flamethrower had no third-person animations (asked for, 2026-12-15:
# the flamethrower's animations and HUD from Data Hive). MCC's own graphs left the player unable to spawn.
# (2026-12-15: with Data Hive's player graphs Underground crashed placing its squads, in
# animation_codec_decompress_static, although the graph and its data are Data Hive's byte for byte; they are left
# out until that is understood, and the flamethrower has no third-person animations again)
ODST_PREFER = {# the flamethrower itself (its HUD, model, effects) as Data Hive has it
               ('weap', 'objects\\weapons\\turret\\flamethrower\\flamethrower'): 'l200'}
CAMPAIGN_RESPAWN_TAGS = [('scen', 'objects\\multi\\spawning\\respawn_point')]


def plan(mcc_path, donor):
    subs = load_subs()
    S = Sources(donor)
    m = Cache(mcc_path)
    donor_path = S.order[0]
    decided = {}
    todo = collections.deque()
    scn = [(g, n) for i, g, n in m.tags() if g == 'scnr'][0]
    decided[scn] = ('mcc', None)
    todo.append(('mcc', scn))
    # a campaign scenario (Digsite's E3 2006, High Charity prototype) has no multiplayer respawn points: the converter
    # places some (convert.py: campaign_respawn_points), the 360 maps' respawn point
    if m.read_tag(m.index[scn]).get('MapType') != 1:
        for ref in CAMPAIGN_RESPAWN_TAGS:
            p = S.where.get(ref)
            if p is not None and ref not in decided:
                decided[ref] = ('360', p); todo.append((p, ref))
    # the donor's global tags
    dc = S.cache(donor_path)
    for i, g, n in dc.tags():
        if g in DONOR_ONLY and g != 'scnr':
            decided[(g, n)] = ('360', donor_path); todo.append((donor_path, (g, n)))
    while todo:
        src, key = todo.popleft()
        c = m if src == 'mcc' else S.cache(src)
        i = c.index.get(key)
        if i is None: continue
        t = c.read_tag(i)
        if t is None: continue
        for ref in ref_iter(t):
            g, n = ref
            if src == 'mcc' and ref in subs: n = subs[ref]; ref = (g, n)
            elif src == 'mcc' and n in subs: n = subs[n]; ref = (g, n)
            if ref in decided or g in NEVER_FROM_MCC: continue
            if g in DONOR_ONLY:
                continue                      # the donor's own (already decided) or dropped
            if src != 'mcc':
                decided[ref] = ('360', src); todo.append((src, ref)); continue
            p = S.where.get(ref)
            if p is not None:
                decided[ref] = ('360', p); todo.append((p, ref))
            else:
                decided[ref] = ('mcc', None); todo.append(('mcc', ref))
    return decided, S, m


if __name__ == '__main__':
    d, S, m = plan(sys.argv[1], sys.argv[2])
    c = collections.Counter((v[0], os.path.basename(v[1]) if v[1] else '') for v in d.values())
    print(len(d), 'tags'); print(c.most_common())
    g = collections.Counter(k[0] for k, v in d.items() if v[0] == 'mcc')
    print('from MCC by group', g.most_common())
    json.dump({'%s|%s' % k: v for k, v in d.items()}, open('/home/claude/mcc/out/plan_%s.json' % os.path.basename(sys.argv[1])[:-4], 'w'), indent=0)
