#!/usr/bin/env python3
"""Encode local HD map icons to deterministic WebP + SHA-256 stamp for release bundling."""
import glob
import hashlib
import os
import sys
from PIL import Image


def main() -> int:
    if len(sys.argv) != 3:
        print(f"Usage: {sys.argv[0]} SRC_DIR DST_DIR", file=sys.stderr)
        return 2
    src_dir, dst_dir = sys.argv[1], sys.argv[2]
    if not os.path.isdir(src_dir):
        return 0
    files = sorted(
        p for p in glob.glob(os.path.join(src_dir, "*"))
        if os.path.isfile(p) and os.path.splitext(p)[1].lower() in (".jpg", ".jpeg", ".png", ".webp")
    )
    if not files:
        return 0
    os.makedirs(dst_dir, exist_ok=True)
    manifest = []
    for p in files:
        stem = os.path.splitext(os.path.basename(p))[0]
        if not stem or len(stem) >= 115 or not all(c.isalnum() or c in "_-" for c in stem):
            continue
        out_path = os.path.join(dst_dir, stem + ".webp")
        if p.lower().endswith(".webp"):
            with open(p, "rb") as src_f, open(out_path, "wb") as dst_f:
                dst_f.write(src_f.read())
        else:
            with Image.open(p) as im:
                im.convert("RGB").save(out_path, "WEBP", quality=85, method=6)
        with open(out_path, "rb") as f:
            digest = hashlib.sha256(f.read()).hexdigest()
        manifest.append(f"{stem}.webp {digest}\n")
    if not manifest:
        return 0
    bundle_sha = hashlib.sha256("".join(manifest).encode("utf-8")).hexdigest()
    with open(os.path.join(dst_dir, "hd_map_icons.sha256"), "w", encoding="utf-8") as f:
        f.write(bundle_sha + "\n")
    total_bytes = sum(os.path.getsize(os.path.join(dst_dir, m.split()[0])) for m in manifest)
    print(f"    [ok] encoded {len(manifest)} HD map icons as WebP ({total_bytes / (1024 * 1024):.2f} MiB, sha256={bundle_sha[:12]})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
