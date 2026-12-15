"""Build a map's resource tables (zone 'cache_file_resource_gestalt' and play 'cache_file_resource_layout_table') and
its resource section from resources copied out of 360 maps and resources made by the converter.

Every resource keeps the class it had in its source map's zone set manifest (required / optional / streamed) and is
listed in the new map's global and zone-set manifests; the usage sizes are recomputed from the pages.
"""
import os, copy, struct, sys
sys.path.insert(0, '/home/claude/mcc/conv')


def bits(vec):
    out = set()
    for k, w in enumerate(vec['Words']):
        v = w['Value'] & 0xffffffff
        b = 0
        while v:
            if v & 1: out.add(32 * k + b)
            v >>= 1; b += 1
    return out


def bitvec(indices, count):
    words = [0] * ((count + 31) // 32)
    for i in indices: words[i >> 5] |= 1 << (i & 31)
    return {'Words': [{'Value': w - (1 << 32) if w >= 1 << 31 else w} for w in words]}


_SALT = None


def page_hashes(data):
    """a page's hash fields as the 360's pages have them (XboxFlags bit 0: the game checks them when it reads the
    page, tag_resource_page_compute_hash): salted SHA-1 of the whole uncompressed page, of its first and of its last
    0x400 bytes. The salt is the first 34 bytes of default.xex's resource "00" (xexsalt.py; MCC_XEX names the file)."""
    global _SALT
    import hashlib, os, xexsalt
    if _SALT is None:
        if os.environ.get('MCC_GAME') == 'odst':
            # ODST's salt: found in the user's decrypted ODST image (scripts/digsite/findsalt.py: the 34 bytes whose
            # hash with retail sc100's pages gives their stored hashes), kept locally
            _SALT = open(os.environ.get('MCC_ODST_SALT', '/home/claude/scratch/odst_salt.bin'), 'rb').read()
        else:
            _SALT = xexsalt.salt(os.environ.get('MCC_XEX', '/home/claude/retail/default.xex'))
    h = lambda b: list(hashlib.sha1(_SALT + b).digest())
    c = min(0x400, len(data))
    return {'XboxFlags': 1, 'CrcChecksum': -1, 'EntireBufferHash': h(data), 'FirstChunkHash': h(data[:c]),
            'LastChunkHash': h(data[len(data) - c:])}


class Source:
    """One 360 map's resource tables."""
    def __init__(self, cache):
        self.c = cache
        zk = [k for k in cache.index if k[0] == 'zone'][0]
        pk = [k for k in cache.index if k[0] == 'play'][0]
        self.zone = cache.read_tag(cache.index[zk])
        self.play = cache.read_tag(cache.index[pk])
        u = lambda o: struct.unpack_from('>I', cache.m, o)[0]
        self.res_off = (u(0x47c + 8) + u(0x46c + 4)) & 0xffffffff
        # what the map loads in any of its zone sets or zones (a campaign map's resources are spread over several, and
        # its designer zones' and BSP zones' resources are only in their own manifests: Skybridge's sparks sounds, from
        # a campaign map, were classed as loaded by none and crashed the game when an effect played them; a resource
        # in none, such as another language's dialogue, is not loaded)
        self.req, self.opt, self.stream = set(), set(), set()
        manifests = [zs for key in ('GlobalZoneManifests', 'UnattachedDesignerZoneManifests', 'DesignerZoneManifests',
                                    'DefaultBspZoneManifests', 'StaticBspZoneManifests', 'DynamicBspZoneManifests',
                                    'CinematicZoneManifests', 'ZonesOnlyZoneSetManifests')
                     for zs in self.zone.get(key, [])]
        for zs in manifests:
            self.req |= set(bits(zs['RequiredResourcesBitVector']))
            self.opt |= set(bits(zs['OptionalResourcesBitVector']))
            self.stream |= set(bits(zs['StreamedResourcesBitVector']))
        self.opt -= self.req
        self.stream -= self.req | self.opt
        self.shared_paths = [sf['MapPath'].split(b'\0')[0].decode() for sf in self.play['SharedFiles']]


# the shared maps a multiplayer map's pages may live in (loaded with every multiplayer map); a resource a campaign map
# keeps in campaign.map has to be copied into the converted map, from a copy of campaign.map (SHARED_COPIES)
MULTIPLAYER_SHARED = {'maps\\mainmenu.map', 'maps\\shared.map'}
SHARED_COPIES = {'maps\\campaign.map': ['/home/claude/h3maps/camp/campaign.map', '/home/claude/h3maps/req/campaign.map']}
if os.environ.get('MCC_GAME') == 'odst':
    # an ODST campaign map loads shared.map and campaign.map: their pages are referenced, as retail's are
    MULTIPLAYER_SHARED = {'maps\\mainmenu.map', 'maps\\shared.map', 'maps\\campaign.map'}
    SHARED_COPIES = {}


def inflate_page(blob, codec):
    """a page's data: stored (codec -1) or raw deflate. ODST's mainmenu pages are a run of deflate streams one after
    another (zero padding between some); the others are one stream."""
    import zlib
    if codec == -1: return blob
    out = bytearray(); pos = 0
    while pos < len(blob):
        d = zlib.decompressobj(-15)
        r = d.decompress(blob[pos:])
        out += r
        if not d.eof or not d.unused_data: break
        rest = d.unused_data
        pos = len(blob) - len(rest)
        z = len(rest) - len(rest.lstrip(b'\0'))
        if z == len(rest): break
        pos += z
    return bytes(out)


class SharedFileSource:
    """a shared map's pages read as a source's own (BlockAddress is relative to its resource section)"""
    def __init__(self, path):
        import mmap
        self.path = path
        f = open(path, 'rb')
        self.m = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
        u = lambda o: struct.unpack_from('>I', self.m, o)[0]
        self.res_off = (u(0x47c + 8) + u(0x46c + 4)) & 0xffffffff

    def page(self, p):
        import zlib
        a = self.res_off + p['BlockAddress']
        blob = bytes(self.m[a:a + p['CompressedBlockSize']])
        return inflate_page(blob, p['CompressionCodecIndex'])


class ResourceBuilder:
    def __init__(self, writer, donor_source):
        self.w = writer
        d = donor_source
        self.donor = d
        self.zone_template = d.zone
        self.types = copy.deepcopy(d.zone['ResourceDefinitions'])
        self.type_index = {t['Name']: k for k, t in enumerate(self.types)}
        self.interops = copy.deepcopy(d.zone['InteropDefinitions'])
        self.codecs = copy.deepcopy(d.play['CodecDefinitions'])
        self.shared = copy.deepcopy(d.play['SharedFiles'])
        self.shared_index = {p: k for k, p in enumerate(d.shared_paths)}
        self.entries = []          # TagResources
        self.classes = []          # 'required' / 'optional' / 'streamed' / None
        self.defdata = bytearray()
        self.pages, self.subpages, self.sections = [], [], []
        self.page_map, self.sub_map = {}, {}
        self.copied = {}           # (source path, resource index) -> new datum

    def interop_index(self, name):
        for k, d in enumerate(self.interops):
            if d['Name'] == name: return k
        raise KeyError(name)

    # -------- pages
    def copy_page(self, src, i):
        key = (src.c.path, i)
        if key in self.page_map: return self.page_map[key]
        p = copy.deepcopy(src.play['Pages'][i])
        if p['SharedCacheIndex'] == -1:
            a = src.res_off + p['BlockAddress']
            p['BlockAddress'] = self.stash(len(self.pages), bytes(src.c.m[a:a + p['CompressedBlockSize']]))
        else:
            path = src.shared_paths[p['SharedCacheIndex']]
            if path not in self.shared_index:
                self.shared_index[path] = len(self.shared)
                self.shared.append(copy.deepcopy(src.play['SharedFiles'][p['SharedCacheIndex']]))
            p['SharedCacheIndex'] = self.shared_index[path]
        # the global page index: a shared page keeps its source's (an index into the shared map's precached pages,
        # the same in every map built against that shared map); a local page has none
        if p['SharedCacheIndex'] == -1: p['Unknown0'] = -1
        self.page_map[key] = len(self.pages)
        self.pages.append(p)
        return self.page_map[key]

    def copy_subpage(self, src, i):
        if i < 0: return i
        key = (src.c.path, i)
        if key not in self.sub_map:
            self.sub_map[key] = len(self.subpages)
            self.subpages.append(copy.deepcopy(src.play['SubpageTables'][i]))
        return self.sub_map[key]

    PAGE_LIMIT = 4 << 20
    STORED_PAGE_LIMIT = 8 << 20

    def add_segment(self, data, kind='required', align=0x1000):
        """put a segment into a page: (page index, offset). As in the 360's maps, required segments share pages (a page
        is loaded whole, with the map) and each optional segment has a page of its own (streamed in when needed), so
        no required page carries optional data."""
        if not hasattr(self, 'open_pages'): self.open_pages = {}
        if kind == 'stored':
            # sound data: the game streams it straight out of the page by offset while a sound plays, so, as in every
            # retail map, its page is never compressed (deflated pages left Icebox silent). Sounds share stored pages,
            # as retail's do (one page each made Playground's required pages more than the header's table of 320)
            o = self.open_pages.get(('stored',))
            if o is None or len(o[1]) + len(data) > self.STORED_PAGE_LIMIT:
                self.close_page(('stored',), store=True)
                o = self.open_pages[('stored',)] = [len(self.pages), bytearray()]
                self.pages.append(None)
            b = o[1]
            b.extend(b'\0' * ((-len(b)) % align))
            off = len(b)
            b.extend(data)
            return o[0], off
        if kind != 'required':
            self.open_pages[('single',)] = [len(self.pages), bytearray(data)]
            self.pages.append(None)
            i = self.open_pages[('single',)][0]
            self.close_page(('single',))
            return i, 0
        o = self.open_pages.get(kind)
        if o is None or len(o[1]) + len(data) > self.PAGE_LIMIT:
            self.close_page(kind)
            o = self.open_pages[kind] = [len(self.pages), bytearray()]
            self.pages.append(None)
        b = o[1]
        b.extend(b'\0' * ((-len(b)) % align))
        off = len(b)
        b.extend(data)
        return o[0], off

    def close_page(self, kind=None, store=False):
        import zlib
        kinds = [kind] if kind is not None else list(getattr(self, 'open_pages', {}))
        for k in kinds:
            o = getattr(self, 'open_pages', {}).pop(k, None)
            if o is None: continue
            i, data = o[0], bytes(o[1])
            stored = store or k == ('stored',)
            co = zlib.compressobj(6, zlib.DEFLATED, -15)
            comp = co.compress(data) + co.flush() if not stored else data
            # as the 360's maps: a page that deflate does not shrink (an empty one too) is stored (codec -1); the
            # game's inflater reads its input a dword at a time and fails on the 2-byte stream of an empty page
            codec = 0
            if stored or len(comp) >= len(data):
                comp, codec = data, -1
            self.pages[i] = dict({'Salt': 0, 'CompressionCodecIndex': codec, 'SharedCacheIndex': -1,
                                  'Unknown0': -1, 'BlockAddress': self.stash(i, comp),
                                  'CompressedBlockSize': len(comp), 'UncompressedBlockSize': len(data), 'UnknownSize': 0},
                                 **page_hashes(data))

    def source_page(self, src, i):
        import zlib
        key = (src.c.path, i)
        if getattr(self, '_sp_key', None) != key:
            p = src.play['Pages'][i]
            a = src.res_off + p['BlockAddress']
            blob = bytes(src.c.m[a:a + p['CompressedBlockSize']])
            self._sp = inflate_page(blob, p['CompressionCodecIndex'])
            self._sp_key = key
        return self._sp

    def segment_extent(self, src, page, offset):
        """a segment's end: the next segment of that page in the source map, else the page's end"""
        if not hasattr(src, 'offsets'):
            src.offsets = {}
            for s in src.play['Sections']:
                for pk, ok in (('RequiredPageIndex', 'RequiredSegmentOffset'), ('OptionalPageIndex', 'OptionalSegmentOffset')):
                    if s[pk] >= 0: src.offsets.setdefault(s[pk], set()).add(s[ok])
            src.offsets = {k: sorted(v) for k, v in src.offsets.items()}
        import bisect
        offs = src.offsets.get(page, [])
        j = bisect.bisect_right(offs, offset)
        return offs[j] if j < len(offs) else src.play['Pages'][page]['UncompressedBlockSize']

    def copy_segment(self, src, page, offset, kind='required', size_index=-1):
        """a local page's segment cut out and put into a new page; shared pages are referenced. A segment with a
        subpage table is its TotalSize long (its subpages' offsets are from the segment's start)."""
        p = src.play['Pages'][page]
        if p['SharedCacheIndex'] != -1 and src.shared_paths[p['SharedCacheIndex']] in MULTIPLAYER_SHARED:
            return self.copy_page(src, page), offset
        key = (src.c.path, page, offset)
        if not hasattr(self, 'seg_map'): self.seg_map = {}
        if key not in self.seg_map:
            total = src.play['SubpageTables'][size_index]['TotalSize'] if size_index >= 0 else 0
            if total > 0:
                end = offset + total
            else:
                end = self.segment_extent(src, page, offset)
            if p['SharedCacheIndex'] != -1:
                data = self.shared_copy(src.shared_paths[p['SharedCacheIndex']]).page(p)[offset:end]
            else:
                data = self.source_page(src, page)[offset:end]
            self.seg_map[key] = self.add_segment(data, kind)
        return self.seg_map[key]

    def add_page(self, uncompressed, compressed, flags=3):
        """a page this converter made: deflate data, hashed as a retail page is"""
        codec = 0
        if len(compressed) >= len(uncompressed):
            compressed, codec = uncompressed, -1
        p = dict({'Salt': 0, 'CompressionCodecIndex': codec, 'SharedCacheIndex': -1,
                  'Unknown0': -1, 'BlockAddress': self.stash(len(self.pages), compressed),
                  'CompressedBlockSize': len(compressed), 'UncompressedBlockSize': len(uncompressed), 'UnknownSize': 0},
                 **page_hashes(uncompressed))
        self.pages.append(p)
        return len(self.pages) - 1

    def add_section(self, required_page, required_offset, optional_page=-1, optional_offset=-1):
        self.sections.append({'RequiredPageIndex': required_page, 'OptionalPageIndex': optional_page,
                              'RequiredSegmentOffset': required_offset, 'OptionalSegmentOffset': optional_offset,
                              'RequiredSizeIndex': -1, 'OptionalSizeIndex': -1})
        return len(self.sections) - 1

    # -------- resources
    def shared_copy(self, path):
        """a local copy of a shared map a multiplayer map does not load, or None"""
        import os
        if not hasattr(self, 'shared_copies'): self.shared_copies = {}
        if path not in self.shared_copies:
            found = [f for f in SHARED_COPIES.get(path, []) if os.path.exists(f)]
            self.shared_copies[path] = SharedFileSource(found[0]) if found else None
        return self.shared_copies[path]

    def resource_available(self, src, index):
        """False when a resource's pages are in a shared map multiplayer maps do not load and there is no copy of it"""
        e = src.zone['TagResources'][index]
        if e['SegmentIndex'] < 0: return True
        sec = src.play['Sections'][e['SegmentIndex']]
        for k in ('RequiredPageIndex', 'OptionalPageIndex'):
            if sec[k] < 0: continue
            sh = src.play['Pages'][sec[k]]['SharedCacheIndex']
            if sh != -1 and src.shared_paths[sh] not in MULTIPLAYER_SHARED and self.shared_copy(src.shared_paths[sh]) is None:
                return False
        return True

    def copy_resource(self, src, index):
        """a 360 map's resource (by TagResources index); returns its datum in the new map"""
        key = (src.c.path, index)
        if key in self.copied: return self.copied[key]
        if not self.resource_available(src, index):
            if not hasattr(self, 'unavailable'): self.unavailable = []
            self.unavailable.append((src.c.path, tuple(src.zone['TagResources'][index]['ParentTag'])))
            return 0xffffffff
        e = copy.deepcopy(src.zone['TagResources'][index])
        tname = src.zone['ResourceDefinitions'][e['ResourceTypeIndex']]['Name'] if e['ResourceTypeIndex'] >= 0 else None
        if tname is not None and tname not in self.type_index:
            self.type_index[tname] = len(self.types)
            self.types.append(copy.deepcopy(src.zone['ResourceDefinitions'][e['ResourceTypeIndex']]))
        if tname == 'bitmap_texture_interop_resource' and e.get('ParentTag') and \
                tuple(e['ParentTag']) in getattr(self, 'unsplit_owners', ()):
            d = self.copy_unsplit_texture(src, index, e)
            if d is not None:
                self.copied[key] = d
                return d
        e['ResourceTypeIndex'] = self.type_index[tname] if tname is not None else -1
        o, n = e['DefinitionDataOffset'], e['DefinitionDataLength']
        new_off = len(self.defdata)
        self.defdata += src.zone['DefinitionData'][o:o + n]
        while len(self.defdata) % 4: self.defdata.append(0)
        e['DefinitionDataOffset'] = new_off if n else 0
        if e['SegmentIndex'] >= 0:
            s = copy.deepcopy(src.play['Sections'][e['SegmentIndex']])
            sound = tname == 'sound_resource_definition'
            if s['RequiredPageIndex'] >= 0:
                s['RequiredPageIndex'], s['RequiredSegmentOffset'] = self.copy_segment(
                    src, s['RequiredPageIndex'], s['RequiredSegmentOffset'], 'stored' if sound else 'required',
                    s['RequiredSizeIndex'])
            if s['OptionalPageIndex'] >= 0:
                s['OptionalPageIndex'], s['OptionalSegmentOffset'] = self.copy_segment(
                    src, s['OptionalPageIndex'], s['OptionalSegmentOffset'], 'stored' if sound else 'optional',
                    s['OptionalSizeIndex'])
            s['RequiredSizeIndex'] = self.copy_subpage(src, s['RequiredSizeIndex'])
            s['OptionalSizeIndex'] = self.copy_subpage(src, s['OptionalSizeIndex'])
            self.sections.append(s)
            e['SegmentIndex'] = len(self.sections) - 1
        cls = 'required' if index in src.req else 'optional' if index in src.opt else 'streamed' if index in src.stream else None
        return self._add(e, cls, key)

    def segment_bytes(self, src, page, offset, size):
        """`size` bytes of a source map's segment, its page local or in a shared map"""
        p = src.play['Pages'][page]
        if p['SharedCacheIndex'] == -1:
            return self.source_page(src, page)[offset:offset + size]
        path = src.shared_paths[p['SharedCacheIndex']]
        if not hasattr(self, 'shared_files'): self.shared_files = {}
        if path not in self.shared_files:
            import glob as _glob
            name = path.split('\\')[-1]
            found = [f for f in SHARED_COPIES.get(path, []) if os.path.exists(f)] + \
                (['/home/claude/odst360/' + name] if os.environ.get('MCC_GAME') == 'odst' else
                 sorted(_glob.glob('/home/claude/h3maps/*/' + name)))
            self.shared_files[path] = SharedFileSource(found[0])
        return self.shared_files[path].page(p)[offset:offset + size]

    def copy_unsplit_texture(self, src, index, e):
        """a 360 texture resource whose level 0 is kept apart (the optional segment, loaded only when the game predicts
        it is needed and there is room) made into one required allocation, so every level is loaded with the map. None
        when it is not split. For first-person weapons' textures on converted maps (unsplit_owners): a converted map
        leaves so little room for the optional levels that the carbine's switch glyph, drawn from the top level only,
        never got it once the map had been played for a while."""
        import struct, texconv, build360
        if e['SegmentIndex'] < 0: return None
        s = src.play['Sections'][e['SegmentIndex']]
        if s['OptionalPageIndex'] < 0 or s['RequiredPageIndex'] < 0: return None
        o, n = e['DefinitionDataOffset'], e['DefinitionDataLength']
        dd = bytes(src.zone['DefinitionData'][o:o + n])
        if n != 64: return None
        mip_size, base_size = struct.unpack_from('>I', dd, 0)[0], struct.unpack_from('>I', dd, 0x14)[0]
        w, h, depth, levels, typ, split, fmtv = struct.unpack_from('>hhBbBBI', dd, 0x28)
        if not split or typ not in (0, 2): return None
        mips = self.segment_bytes(src, s['RequiredPageIndex'], s['RequiredSegmentOffset'], mip_size)
        base = self.segment_bytes(src, s['OptionalPageIndex'], s['OptionalSegmentOffset'], base_size)
        whole = texconv.join_split(fmtv, typ, w, h, depth, levels, mips, base)
        dd2, fx, root = build360.bitmap_definition(w, h, depth, levels, typ, False, fmtv, len(whole), 0)
        rp, ro = self.add_segment(whole)
        sec = self.add_section(rp, ro)
        cls = 'required' if index in src.req else 'optional' if index in src.opt else 'streamed' if index in src.stream else None
        interop = [{'Address': (root,), 'ResourceStructureTypeIndex': self.interop_index('s_tag_d3d_texture')}]
        new = {'ParentTag': e['ParentTag'], 'Salt': 0, 'ResourceTypeIndex': self.type_index['bitmap_texture_interop_resource'],
               'Flags': 2, 'DefinitionDataOffset': len(self.defdata), 'DefinitionDataLength': len(dd2),
               'SecondaryFixupInformationOffset': -1, 'Unknown1': 1, 'SegmentIndex': sec,
               'DefinitionAddress': (root,), 'FixupLocations': fx, 'InteropLocations': interop}
        self.defdata += dd2
        while len(self.defdata) % 4: self.defdata.append(0)
        if not hasattr(self, 'unsplit'): self.unsplit = set()
        d = self._add(new, cls, None)
        self.unsplit.add(d)
        return d

    def add_resource(self, parent, type_name, definition, fixups, interops, definition_address, section, cls='required',
                     flags=2, unknown1=1):
        """a resource the converter made: definition = its control data (big-endian), fixups/interops as the zone
        lists them (addresses already encoded), section = add_section(...) index"""
        e = {'ParentTag': parent, 'Salt': 0, 'ResourceTypeIndex': self.type_index[type_name], 'Flags': flags,
             'DefinitionDataOffset': len(self.defdata), 'DefinitionDataLength': len(definition),
             'SecondaryFixupInformationOffset': -1, 'Unknown1': unknown1, 'SegmentIndex': section,
             'DefinitionAddress': (definition_address,), 'FixupLocations': fixups, 'InteropLocations': interops}
        self.defdata += definition
        while len(self.defdata) % 4: self.defdata.append(0)
        return self._add(e, cls, None)

    def _add(self, e, cls, key):
        i = len(self.entries)
        e['Salt'] = 0xE000 + (i % 0x1fff)
        self.entries.append(e)
        self.classes.append(cls)
        d = (e['Salt'] << 16) | i
        if key is not None: self.copied[key] = d
        return d

    def remap_tree(self, src, tree):
        """every TagResourceReference in a 360 tag tree pointed at this map's copy of its resource"""
        st = [tree]
        while st:
            v = st.pop()
            if isinstance(v, dict):
                if 'Gen3ResourceID' in v and isinstance(v['Gen3ResourceID'], tuple):
                    if v.pop('_restored', False): continue      # already this map's (convert.restore_stripped_resources)
                    d = v['Gen3ResourceID'][0]
                    if d != 0xffffffff:
                        v['Gen3ResourceID'] = (self.copy_resource(src, d & 0xffff),)
                    continue
                st.extend(v.values())
            elif isinstance(v, list):
                st.extend(v)

    # -------- the tags
    def page_size(self, i):
        if self.pages[i] is None: return 0
        return self.pages[i]['UncompressedBlockSize']

    def usage(self, indices):
        req, opt, stream = set(), set(), set()
        for i in indices:
            e = self.entries[i]
            if e['SegmentIndex'] < 0: continue
            s = self.sections[e['SegmentIndex']]
            target = {'required': req, 'optional': opt, 'streamed': stream}.get(self.classes[i])
            if target is None: continue
            if s['RequiredPageIndex'] >= 0: target.add(s['RequiredPageIndex'])
            if s['OptionalPageIndex'] >= 0: opt.add(s['OptionalPageIndex'])
        size = lambda ps: sum((self.page_size(p) + 0xfff) & ~0xfff for p in ps)
        r, o, s = size(req), size(opt - req), size(stream - req - opt)
        return {'RequiredPageableSize': r, 'DeferredRequiredSize': 0, 'OptionalMemorySize': o, 'StreamedSize': s,
                'DvdMemorySize': r + o}

    def stash(self, i, data):
        """a local page's (compressed) data, written to the resource section by layout_pages"""
        if not hasattr(self, 'blobs'): self.blobs = {}
        self.blobs[i] = data
        return 0

    def layout_pages(self):
        """the resource section as the 360's maps lay it out: the pages the map requires first, contiguous from offset 0
        in the order of the header's precache table (their global page index), then the rest. Returns that table's
        content: (required pages, shared global page indices the map requires)."""
        assert len(self.w.pages) == 0
        local = [i for i, p in enumerate(self.pages) if p['SharedCacheIndex'] == -1]
        used = set(e['SegmentIndex'] for k, e in enumerate(self.entries) if self.classes[k] is not None and e['SegmentIndex'] >= 0)
        required = sorted({self.sections[k]['RequiredPageIndex'] for k in used if self.sections[k]['RequiredPageIndex'] >= 0})
        req_local = [i for i in required if self.pages[i]['SharedCacheIndex'] == -1]
        if len(req_local) > 320:
            import collections
            sz = collections.Counter(min(self.page_size(i) >> 20, 8) for i in req_local)
            raise AssertionError('%d required local pages (MB: count %s)' % (len(req_local), sorted(sz.items())))
        shared = sorted({self.pages[i]['Unknown0'] for i in required
                         if self.pages[i]['SharedCacheIndex'] != -1 and self.pages[i]['Unknown0'] != -1})
        for k, i in enumerate(req_local): self.pages[i]['Unknown0'] = k
        rest = [i for i in local if i not in set(req_local)]
        for i in req_local + rest:
            self.pages[i]['BlockAddress'] = self.w.add_page(self.blobs.pop(i))
        self.precache = ([self.pages[i] for i in req_local], shared)
        return self.precache

    def precache_header_patch(self, hdr):
        """the cache file header's resource precache table (s_cache_file_tag_resource_file_header at 0x49c, which
        game_state_xenon_try_and_get_data returns): its pages (compressed size << 2, size, the page's hash) and the
        zone's required local pages and shared global pages. The 16 bytes before it, the shared page count and the
        key stay the donor's (the same in every multiplayer map)."""
        import struct
        pages, shared = self.precache
        o = 0x49c
        hdr[0x142] = 1                                          # saved_game_data: the table is present
        struct.pack_into('>HHI', hdr, o + 16, struct.unpack_from('>H', hdr, o + 16)[0], len(pages), 0)
        table = bytearray(28 * 320)
        for k, p in enumerate(pages):
            struct.pack_into('>II', table, 28 * k, p['CompressedBlockSize'] << 2, p['UncompressedBlockSize'])
            table[28 * k + 8:28 * k + 28] = bytes(p['EntireBufferHash'])
        hdr[o + 0x28:o + 0x28 + len(table)] = table
        usage = bytearray(0xac)
        usage[0] = 0                                            # initial zone set
        sw, lw = [0] * 32, [0] * 10
        for g in shared: sw[g >> 5] |= 1 << (g & 31)
        for k in range(len(pages)): lw[k >> 5] |= 1 << (k & 31)
        struct.pack_into('>32I', usage, 4, *sw)
        struct.pack_into('>10I', usage, 4 + 128, *lw)
        hdr[o + 0x2328] = 1                                     # zone count
        hdr[o + 0x2329:o + 0x232c] = b'\0\0\0'
        hdr[o + 0x232c:o + 0x232c + 0xac] = usage
        hdr[o + 0x232c + 0xac:0x2ffc] = bytes(0x2ffc - (o + 0x232c + 0xac))

    def page_reference_counts(self):
        """each page's last word (s_cache_file_tag_resource_element first_handle, shared_page_index): the number of
        sections that use the page, and 0xffff (a page of this map's own page table)"""
        uses = [0] * len(self.pages)
        for sec in self.sections:
            for k in ('RequiredPageIndex', 'OptionalPageIndex'):
                if sec[k] >= 0: uses[sec[k]] += 1
        for i, p in enumerate(self.pages):
            p['UnknownSize'] = (uses[i] << 16) | 0xffff

    def build_tags(self, tag_count, bsp_refs, zone_set_name):
        self.close_page()
        self.page_reference_counts()
        self.layout_pages()
        n = len(self.entries)
        used = [i for i in range(n) if self.classes[i] is not None]
        all_tags = range(tag_count)
        z = copy.deepcopy(self.zone_template)
        z['ResourceDefinitions'] = self.types
        z['InteropDefinitions'] = self.interops
        z['TagResources'] = self.entries
        z['DefinitionData'] = bytes(self.defdata)
        for k in ('PredictionQuanta', 'PredictionAtoms', 'PredictionMoleculeAtoms', 'PredictionMolecules',
                  'PredictionMoleculeKeys', 'DesignerZoneManifests', 'HsZoneManifests', 'CinematicZoneManifests',
                  'ExpectedZoneManifests', 'FullyPopulatedZoneManifests', 'TagReferences', 'ModelVariantUsages',
                  'CharacterUsages'):
            z[k] = []
        z['Unused'] = b'\0' * 96
        req = [i for i in used if self.classes[i] == 'required']
        opt = [i for i in used if self.classes[i] == 'optional']
        stm = [i for i in used if self.classes[i] == 'streamed']
        total = self.usage(used)
        per_type = []
        for t in range(len(self.types)):
            per_type.append(self.usage([i for i in used if self.entries[i]['ResourceTypeIndex'] == t]))

        def manifest(template, name, members, owners):
            m = copy.deepcopy(template)
            m['Name'] = name
            m['RequiredResourcesBitVector'] = bitvec([i for i in members if self.classes[i] == 'required'], n)
            m['OptionalResourcesBitVector'] = bitvec([i for i in members if self.classes[i] == 'optional'], n)
            m['StreamedResourcesBitVector'] = bitvec([i for i in members if self.classes[i] == 'streamed'], n)
            m['UnusedResourcesBitVector'] = {'Words': []}
            m['ActiveResourceOwners'] = bitvec(owners, tag_count)
            m['TopLevelResourceOwners'] = bitvec(owners, tag_count)
            m['OverallUsage'] = self.usage(members) if members else {k: 0 for k in total}
            m['ResourceUsage'] = [self.usage([i for i in members if self.entries[i]['ResourceTypeIndex'] == t])
                                  for t in range(len(self.types))] if template['ResourceUsage'] else []
            m['VisitationHeirarchy'] = []
            return m

        for key in ('GlobalZoneManifests', 'UnattachedDesignerZoneManifests', 'DvdForbiddenZoneManifests',
                    'DvdAlwaysStreamingZoneManifests', 'DefaultBspZoneManifests', 'StaticBspZoneManifests',
                    'DynamicBspZoneManifests', 'ZonesOnlyZoneSetManifests'):
            if not z[key]: continue
            tmpl = z[key][0]
            if key == 'GlobalZoneManifests':
                z[key] = [manifest(tmpl, tmpl['Name'], used, all_tags)]
            elif key == 'ZonesOnlyZoneSetManifests':
                z[key] = [manifest(tmpl, zone_set_name, used, all_tags)]
            elif key in ('DefaultBspZoneManifests', 'StaticBspZoneManifests', 'DynamicBspZoneManifests'):
                z[key] = [manifest(tmpl, zone_set_name.split('\\')[-1], [], [])]
            else:
                z[key] = [manifest(tmpl, tmpl['Name'], [], [])]
        z['BspReferences'] = bsp_refs
        for zu in z['ZoneSetZoneUsages']: zu['Name'] = zone_set_name
        z['GlobalResourceUsage'] = per_type
        z['MinimumCompletePageableDataSize'] = total['RequiredPageableSize'] + total['OptionalMemorySize'] + total['StreamedSize']
        z['MinimumRequiredPageableDataSize'] = total['RequiredPageableSize']
        print('resource memory: required %.1f MB, optional %.1f MB, streamed %.1f MB' % (
            total['RequiredPageableSize'] / 2**20, total['OptionalMemorySize'] / 2**20, total['StreamedSize'] / 2**20))
        z['MinimumRequiredDvdDataSize'] = total['DvdMemorySize']
        z['GlobalPageableDataSize'] = z['MinimumCompletePageableDataSize']
        p = {'CodecDefinitions': self.codecs, 'SharedFiles': self.shared, 'Pages': self.pages,
             'SubpageTables': self.subpages, 'Sections': self.sections}
        return z, p
