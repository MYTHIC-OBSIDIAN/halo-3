"""The resource hash salt of the user's Halo 3 default.xex: the first 34 bytes of its XEX resource "00" (what
security_initialize_hash prepends when salted). Read the way port/sdk/kernel/xex_crypt.c reads it: XEX2, basic
(block) compression, AES-128-CBC with the session key decrypted by the public retail key. No proprietary bytes here.

usage: xexsalt.py <default.xex>   (prints the salt as hex)
"""
import struct, sys
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes

K_RETAIL_KEY = bytes([0x20, 0xB1, 0x85, 0xA5, 0x9D, 0x28, 0xFD, 0xC3, 0x40, 0x58, 0x3F, 0xBB, 0x08, 0x96, 0xBF, 0x91])
BASE = 0x82000000


def _ecb_decrypt(key, block):
    d = Cipher(algorithms.AES(key), modes.ECB()).decryptor()
    return d.update(block) + d.finalize()


def resource(xex_path, name):
    x = open(xex_path, 'rb').read()
    assert x[:4] == b'XEX2', 'not an XEX2 file'
    be = lambda o: struct.unpack_from('>I', x, o)[0]
    pe_offset, security, count = be(8), be(0x10), be(0x14)
    res_off = fmt_off = 0
    for i in range(count):
        key, val = be(0x18 + 8 * i), be(0x1c + 8 * i)
        if key == 0x2ff: res_off = val
        if key == 0x3ff: fmt_off = val
    entries = {}
    for i in range((be(res_off) - 4) // 16):
        e = x[res_off + 4 + 16 * i: res_off + 20 + 16 * i]
        entries[e[:8].split(b'\0')[0].decode()] = struct.unpack('>II', e[8:16])
    va, size = entries[name]
    fmt_size = be(fmt_off)
    encryption, compression = struct.unpack_from('>HH', x, fmt_off + 4)
    assert compression == 1, 'only basic-compressed xex supported'
    raw = x[pe_offset:pe_offset + ((len(x) - pe_offset) // 16) * 16]
    if encryption == 1:
        session = _ecb_decrypt(K_RETAIL_KEY, x[security + 0x150: security + 0x160])
        d = Cipher(algorithms.AES(session), modes.CBC(b'\0' * 16)).decryptor()
        raw = d.update(raw) + d.finalize()
    assert raw[:2] == b'MZ'
    image = bytearray()
    src = 0
    for i in range((fmt_size - 8) // 8):
        dsz, zsz = struct.unpack_from('>II', x, fmt_off + 8 + 8 * i)
        image += raw[src:src + dsz] + b'\0' * zsz
        src += dsz
    off = va - BASE
    return bytes(image[off:off + size])


def salt(xex_path):
    data = resource(xex_path, '00')
    assert len(data) == 0x138, hex(len(data))
    return data[:34]


if __name__ == '__main__':
    print(salt(sys.argv[1]).hex())
