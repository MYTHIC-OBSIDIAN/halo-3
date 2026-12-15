"""Sounds of a converted map.

Every 360 map has one sound gestalt ('ugh!') its sounds index into. The converted map keeps the donor's gestalt;
a sound taken from another 360 map has its gestalt entries (codec, playback parameters, scale, promotion, custom
playback, extra info, pitch ranges with their import names, parameters, permutations and permutation chunks, and its
runtime permutation flag bits) appended to it and its indices rewritten.

MCC's own sounds (level ambience) are not converted yet: references to them are dropped.
"""
import copy, os


class SoundMerger:
    def __init__(self, conv):
        self.conv = conv
        d = conv.donor
        self.ugh_key = [k for k in d.index if k[0] == 'ugh!'][0]
        self.ugh = d.read_tag(d.index[self.ugh_key])
        self.src = {}
        self.cache = {}
        self.flag_bits = len(self.ugh['RuntimePermutationFlags']) * 8
        self.merged = 0

    def source_ugh(self, path):
        if path not in self.src:
            c = self.conv.S.cache(path)
            self.src[path] = c.read_tag(c.index[[k for k in c.index if k[0] == 'ugh!'][0]])
        return self.src[path]

    def append(self, block, value, path, idx, dedupe=True):
        """index of `value` in the donor gestalt's `block`, appending it once per source entry"""
        if idx < 0: return idx
        key = (block, path, idx)
        if key in self.cache: return self.cache[key]
        lst = self.ugh[block]
        if dedupe:
            for k, v in enumerate(lst):
                if v == value:
                    self.cache[key] = k
                    return k
        lst.append(copy.deepcopy(value))
        self.cache[key] = len(lst) - 1
        return len(lst) - 1

    def merge(self, path, snd):
        su = self.source_ugh(path)
        r = snd['SoundReference']
        g = lambda block, i: su[block][i]
        for field, block in (('PlatformCodecIndex', 'PlatformCodecs'), ('PlaybackParameterIndex', 'PlaybackParameters'),
                             ('ScaleIndex', 'Scales'), ('PromotionIndex', 'Promotions'),
                             ('CustomPlaybackIndex', 'CustomPlaybacks'), ('ExtraInfoIndex', 'ExtraInfo')):
            i = r[field]
            if i is not None and i >= 0:
                r[field] = self.append(block, g(block, i), path, i, dedupe=block in ('PlatformCodecs', 'PlaybackParameters', 'Scales'))
        if r.get('LanguageIndex', -1) not in (-1, None) and self.ugh.get('Languages') and \
                os.environ.get('MCC_GAME') == 'odst':
            # each language's durations of this sound's pitch ranges and their permutations (dialogue timing, ODST's
            # 12 languages): appended to every language of the gestalt, which all keep the same lengths
            li, n = r['LanguageIndex'], r['PitchRangeCount']
            src_langs = {l['Language']: l for l in su.get('Languages', [])}
            new_li = len(self.ugh['Languages'][0]['PitchRangeDurations'])
            for lang in self.ugh['Languages']:
                sl = src_langs.get(lang['Language'])
                for k in range(n):
                    e = sl['PitchRangeDurations'][li + k] if sl and li + k < len(sl['PitchRangeDurations']) else None
                    start = len(lang['PermutationDurations'])
                    if e:
                        lang['PermutationDurations'].extend(copy.deepcopy(
                            sl['PermutationDurations'][e['PermutationStartIndex']:e['PermutationStartIndex'] + e['PermutationCount']]))
                    lang['PitchRangeDurations'].append({'PermutationStartIndex': start,
                                                        'PermutationCount': e['PermutationCount'] if e else 0})
            r['LanguageIndex'] = new_li
            self.languages_merged = getattr(self, 'languages_merged', 0) + 1
        elif r.get('LanguageIndex', -1) not in (-1, None):
            self.conv_note('sound language data dropped', snd)
            r['LanguageIndex'] = -1
        first = r['PitchRangeIndex']
        if first is None or first < 0: return
        new_first = len(self.ugh['PitchRanges'])
        for pi in range(first, first + r['PitchRangeCount']):
            pr = copy.deepcopy(su['PitchRanges'][pi])
            pr['ImportNameIndex'] = self.append('ImportNames', su['ImportNames'][pr['ImportNameIndex']], path,
                                                pr['ImportNameIndex']) if pr['ImportNameIndex'] >= 0 else -1
            if pr['PitchRangeParametersIndex'] >= 0:
                pr['PitchRangeParametersIndex'] = self.append('PitchRangeParameters',
                                                              su['PitchRangeParameters'][pr['PitchRangeParametersIndex']],
                                                              path, pr['PitchRangeParametersIndex'])
            count = (pr['EncodedPermutationCount'] >> 4) & 63
            pf = pr['FirstPermutationIndex']
            pr['FirstPermutationIndex'] = len(self.ugh['Permutations'])
            for k in range(count):
                p = copy.deepcopy(su['Permutations'][pf + k])
                if p['ImportNameIndex'] >= 0:
                    p['ImportNameIndex'] = self.append('ImportNames', su['ImportNames'][p['ImportNameIndex']], path,
                                                       p['ImportNameIndex'])
                c0, cn = p['FirstPermutationChunkIndex'], p['PermutationChunkCount']
                p['FirstPermutationChunkIndex'] = len(self.ugh['PermutationChunks'])
                self.ugh['PermutationChunks'].extend(copy.deepcopy(su['PermutationChunks'][c0:c0 + cn]))
                self.ugh['Permutations'].append(p)
            # runtime flags: one bit a permutation
            pr['EncodedRuntimePermutationFlagIndex'] = self.flag_bits
            self.flag_bits += count
            while len(self.ugh['RuntimePermutationFlags']) * 8 < self.flag_bits:
                self.ugh['RuntimePermutationFlags'].append(0)
            self.ugh['PitchRanges'].append(pr)
        r['PitchRangeIndex'] = new_first
        self.merged += 1

    def conv_note(self, kind, detail):
        from shaders import _note; note = _note()
        note(kind, detail)

    def mcc_sound(self, ref, t):
        return None

    def finish(self):
        w = self.conv.w
        k = w.tag_index.get(self.ugh_key)
        if k is not None:
            w.tags[k][2] = self.ugh
        from shaders import _note; note = _note()
        if self.merged: note('sounds merged from other 360 maps', self.merged)
        if getattr(self, 'languages_merged', 0): note('sound language durations merged', self.languages_merged)
