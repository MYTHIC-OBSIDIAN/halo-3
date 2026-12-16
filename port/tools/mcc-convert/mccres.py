"""Read an MCC map's resources: control data and segment bytes (pages are raw deflate; shared pages live in MCC's
shared.map, uploaded as sharedmcc.map)."""
import mmap, os, struct, sys, zlib
sys.path.insert(0, '/home/claude/mcc/conv')

SHARED = {'maps\\shared.map': '/home/claude/h3maps/req/sharedmcc.map'}
# the builds of MCC's shared.map we have: the maps were saved against one or the other (Edge, Icebox and Waterfall
# against the May 2025 one; Diamondback, Burnout, Reactor and Skybridge against the newer one)
SHARED_BUILDS = {'maps\\shared.map': ['/home/claude/h3maps/req/sharedmcc.map', '/home/claude/h3maps/req/sharedmcc_2026.map',
                                      # the Digsite maps' (built with the mod tools, June 2023)
                                      '/home/claude/h3maps/req/sharedmcc_digsite.map'],
                 # MCC ODST's campaign.map (the user's, 2026-12-16): three Digsite tags' resources
                 'maps\\campaign.map': ['/home/claude/h3maps/req/campaignmcc_digsite.map']}


class SharedVersionMismatch(Exception):
    """a page in an MCC shared map of another build than the copy we have"""


class MccResources:
    def __init__(self, cache):
        self.c = cache
        self.zone = cache.read_tag(cache.index[[k for k in cache.index if k[0] == 'zone'][0]])
        plays = [k for k in cache.index if k[0] == 'play']
        self.play = cache.read_tag(cache.index[plays[0]]) if plays else None
        if not self.play or not self.play.get('Pages'):
            # no play tag (its instance null): the layout table kept in the zone tag, as Digsite's E3 2006 and High
            # Charity prototype have it (their resources all in the map, no shared files)
            self.play = self.zone['LayoutTable']
            self.page_base = 0          # their pages' addresses are file offsets (0x4000 is the resource section's)
        else:
            self.page_base = None       # pages' addresses from the resource section
        self.types = [t['Name'] for t in self.zone['ResourceDefinitions']]
        self.shared_paths = [sf['MapPath'].split(b'\0')[0].decode() for sf in self.play['SharedFiles']]
        self.files = {}
        self.cache = {}
        # MCC maps were saved against different builds of MCC's shared.map: file_res takes the build whose pages
        # decompress where the map says, and a shared file none of ours matches is a mismatch (its offsets would read
        # the wrong bytes)
        self.shared_mismatch = set()

    def file_res(self, shared_index):
        if shared_index == -1:
            return self.c.m, self.c.sec_file[1] if self.page_base is None else self.page_base
        path = self.shared_paths[shared_index]
        if path not in self.files:
            candidates = [c for c in (SHARED_BUILDS.get(path) or [SHARED[path]]) if os.path.exists(c)]
            pages = sorted((pg for pg in self.play['Pages'] if pg['SharedCacheIndex'] == shared_index
                            and pg['CompressionCodecIndex'] != -1), key=lambda pg: pg['BlockAddress'])
            pages = pages[::max(1, len(pages) // 16)] + pages[-4:]  # spread over the file (the builds share a start)
            chosen = None
            for candidate in candidates:
                f = open(candidate, 'rb')
                m = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
                masks = struct.unpack_from('<4I', m, 0x4cc)
                addr = struct.unpack_from('<I', m, 0x4dc + 8)[0]
                off = (addr + masks[1]) & 0xffffffff
                try:  # the build whose pages decompress where this map says they are
                    for pg in pages:
                        data = zlib.decompress(bytes(m[off + pg['BlockAddress']:off + pg['BlockAddress'] +
                                                       pg['CompressedBlockSize']]), -15)
                        if len(data) != pg['UncompressedBlockSize']:
                            raise ValueError('size')
                    chosen = (m, off)
                    break
                except (zlib.error, ValueError):
                    continue
            if chosen is None:
                self.shared_mismatch.add(shared_index)
                raise SharedVersionMismatch(path)
            self.files[path] = chosen
        return self.files[path]

    def page(self, i):
        if i in self.cache: return self.cache[i]
        p = self.play['Pages'][i]
        if p['SharedCacheIndex'] in self.shared_mismatch:
            raise SharedVersionMismatch(self.shared_paths[p['SharedCacheIndex']])
        m, off = self.file_res(p['SharedCacheIndex'])
        blob = bytes(m[off + p['BlockAddress']:off + p['BlockAddress'] + p['CompressedBlockSize']])
        data = blob if p['CompressionCodecIndex'] == -1 else zlib.decompress(blob, -15)
        if len(self.cache) > 8: self.cache.clear()
        self.cache[i] = data
        return data

    def entry(self, datum):
        return self.zone['TagResources'][datum & 0xffff]

    def definition(self, datum):
        e = self.entry(datum)
        o = e['DefinitionDataOffset']
        return self.zone['DefinitionData'][o:o + e['DefinitionDataLength']]

    def segments(self, datum):
        """(required segment bytes from its offset, optional segment bytes from its offset) — callers slice"""
        e = self.entry(datum)
        if e['SegmentIndex'] < 0: return b'', b''
        s = self.play['Sections'][e['SegmentIndex']]
        req = opt = b''
        if s['RequiredPageIndex'] >= 0:
            req = memoryview(self.page(s['RequiredPageIndex']))[s['RequiredSegmentOffset']:]
        if s['OptionalPageIndex'] >= 0:
            opt = memoryview(self.page(s['OptionalPageIndex']))[s['OptionalSegmentOffset']:]
        return req, opt
