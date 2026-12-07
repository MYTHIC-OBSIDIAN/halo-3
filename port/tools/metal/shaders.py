#!/usr/bin/env python3
"""Compile the presentation shaders, HLSL helpers and H3SP v3 SPIR-V modules for Metal 3."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import zlib

D3D = Path(__file__).resolve().parents[2] / "sdk" / "d3d"
STAGES = {0: "vert", 1: "tesc", 2: "tese", 3: "geom", 4: "frag", 5: "comp"}
HELPERS = ("depth_gather", "depth_pack", "display_gamma", "edram_7e3", "edram_decode_7e3",
           "pwl_convert", "resolve_downscale", "resolve_scale")


def modules(path, selection):
    data = path.read_bytes()
    h = struct.unpack_from("<22I", data)
    if (h[0], h[1]) != (0x50533348, 3):
        raise ValueError("expected an H3SP v3 SPIR-V pack (rebuild DXIL packs as SPIR-V)")
    header, length, count, table, blob = h[2], h[3], h[5], h[6], h[20]
    if length != len(data) or not (88 <= header <= table <= table + count * 24 <= blob <= length):
        raise ValueError("invalid pack offsets")
    if h[19] != length - blob or zlib.crc32(memoryview(data)[header:blob]) != h[21]:
        raise ValueError("invalid pack table CRC or blob length")
    for i in range(count) if selection is None else dict.fromkeys(selection):
        if not 0 <= i < count:
            raise ValueError(f"module {i} outside 0..{count - 1}")
        start, compressed, size, crc, lo, hi = struct.unpack_from("<6I", data, table + i * 24)
        if start + compressed > length - blob:
            raise ValueError(f"module {i} exceeds pack")
        spv = zlib.decompress(data[blob + start:blob + start + compressed])
        if len(spv) != size or zlib.crc32(spv) != crc or spv[:4] != b'\x03\x02\x23\x07':
            raise ValueError(f"invalid SPIR-V module {i}")
        yield i, (hi << 32) | lo, spv


def entry_point(spv):
    words = memoryview(spv).cast("B")
    offset = 20
    while offset + 4 <= len(words):
        word, = struct.unpack_from("<I", words, offset)
        end = offset + (word >> 16) * 4
        if not offset < end <= len(words):
            break
        if word & 0xffff == 15:  # OpEntryPoint
            model, = struct.unpack_from("<I", words, offset + 4)
            name = bytes(words[offset + 12:end]).split(b'\0', 1)[0].decode()
            return STAGES[model], name
        offset = end
    raise ValueError("SPIR-V has no supported entry point")


def build(args, work):
    sources = [D3D / "metal_rect.metal"]
    # Keep source names stable for GPU captures and newFunctionWithName.
    def translate(spv, name):
        stage, original = entry_point(spv)
        if stage == "geom":
            return False  # Metal rectangle expansion uses vertex_id; point sprites need a separate variant.
        source = work / f"{name}.metal"
        bytecode = work / "module.spv"
        bytecode.write_bytes(spv)
        subprocess.run([args.spirv_cross, str(bytecode), "--msl", "--msl-version", "30000",
                        "--msl-argument-buffers", "--msl-argument-buffer-tier", "1",
                        "--msl-decoration-binding", "--rename-entry-point", original, name, stage,
                        "--output", str(source)], check=True)
        sources.append(source)
        return True

    if args.helpers:
        helpers = [(name, ()) for name in HELPERS]
        helpers.append(("resolve_scale", ("RESOLVE_SCALE_ANY_FORMAT",)))
        helpers.extend(("aa_post", (f"AA_PASS_{variant}",))
                       for variant in ("FXAA", "SMAA_EDGE", "SMAA_WEIGHT", "SMAA_BLEND"))
        for helper, defines in helpers:
            spv = work / "helper.spv"
            subprocess.run([args.dxc, "-spirv", "-T", "cs_6_0", "-E", "main", "-fspv-target-env=vulkan1.3",
                            "-O3", *("-D" + d for d in defines), str(D3D / f"{helper}.hlsl"), "-Fo", str(spv)],
                           check=True)
            translate(spv.read_bytes(), "_".join(("h3", helper, *defines)))
    skipped = []
    if args.pack:
        for index, key, spv in modules(args.pack, args.module):
            if not translate(spv, f"h3_module_{key:016x}"):
                skipped.append(index)
    if skipped:
        print(f"Skipped {len(skipped)} geometry modules (no Metal geometry stage): {skipped}", file=sys.stderr)
    if args.msl_only:
        import shutil
        args.output.mkdir(parents=True, exist_ok=True)
        for src in sources:
            shutil.copyfile(src, args.output / src.name)
    else:
        def compile_air(src):
            obj = work / (src.stem + ".air")
            subprocess.run(["xcrun", "-sdk", "macosx", "metal", "-std=metal3.0", "-mmacosx-version-min=13.0",
                            "-c", str(src), "-o", str(obj)], check=True)
            return obj.name

        with ThreadPoolExecutor(max_workers=max(1,min(8,os.cpu_count() or 1))) as pool:
            air = list(pool.map(compile_air, sources))
        archive = work / "halo3.metalar"
        for start in range(0, len(air), 128):
            subprocess.run(["xcrun", "-sdk", "macosx", "metal-ar", "rcs", str(archive),
                            *air[start:start+128]], cwd=work, check=True)
        # Keep a previous good library intact on a compiler/linker failure.
        subprocess.run(["xcrun", "-sdk", "macosx", "metallib", str(archive), "-o", str(work / "halo3.metallib")], check=True)
        os.replace(work / "halo3.metallib", args.output)
    print(f"{len(sources)} Metal sources; {args.output}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--msl-only", action="store_true", help="write sources into an output directory")
    parser.add_argument("--helpers", action="store_true", help="translate the renderer HLSL compute passes")
    parser.add_argument("--pack", type=Path, help="translate Xenos shader modules from an H3SP v3 pack")
    parser.add_argument("--module", type=int, action="append", help="select a module index; repeatable (default: all)")
    parser.add_argument("--spirv-cross", default="spirv-cross")
    parser.add_argument("--dxc", default="dxc")
    args = parser.parse_args()
    if args.module and not args.pack:
        parser.error("--module requires --pack")
    args.output = args.output.resolve()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=args.output.parent) as work:
        build(args, Path(work))


if __name__ == "__main__":
    main()
