"""Read an MCC map's resources: control data and segment bytes (pages are raw deflate; shared pages live in MCC's
shared.map, uploaded as sharedmcc.map)."""
import mmap, struct, sys, zlib
sys.path.insert(0, '/home/claude/mcc/conv')

SHARED = {'maps\\shared.map': '/home/claude/h3maps/req/sharedmcc.map'}


class SharedVersionMismatch(Exception):
    """a page in an MCC shared map of another build than the copy we have"""


class MccResources:
    def __init__(self, cache):
        self.c = cache
        self.zone = cache.read_tag(cache.index[[k for k in cache.index if k[0] == 'zone'][0]])
        self.play = cache.read_tag(cache.index[[k for k in cache.index if k[0] == 'play'][0]])
        self.types = [t['Name'] for t in self.zone['ResourceDefinitions']]
        self.shared_paths = [sf['MapPath'].split(b'\0')[0].decode() for sf in self.play['SharedFiles']]
        self.files = {}
        self.cache = {}
        # MCC maps were saved against different builds of MCC's shared.map: one whose pages run past the end of the
        # copy we have was saved against another build, and its offsets would read the wrong bytes
        self.shared_mismatch = set()
        import os
        for si, path in enumerate(self.shared_paths):
            if path not in SHARED or not os.path.exists(SHARED[path]): continue
            end = max([pg['BlockAddress'] + pg['CompressedBlockSize'] for pg in self.play['Pages']
                       if pg['SharedCacheIndex'] == si] or [0])
            mm, off = self.file_res(si)
            if off + end > len(mm): self.shared_mismatch.add(si)

    def file_res(self, shared_index):
        if shared_index == -1:
            return self.c.m, self.c.sec_file[1]
        path = self.shared_paths[shared_index]
        if path not in self.files:
            f = open(SHARED[path], 'rb')
            m = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
            masks = struct.unpack_from('<4I', m, 0x4cc)
            addr = struct.unpack_from('<I', m, 0x4dc + 8)[0]
            self.files[path] = (m, (addr + masks[1]) & 0xffffffff)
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
