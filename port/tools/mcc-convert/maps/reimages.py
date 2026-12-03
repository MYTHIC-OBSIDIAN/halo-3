"""Rewrite each packaged zip's map images (<scenario>.blf, _sm, _variant, _film, _clip) from maps.json's pictures
(package.map_images), the map and .mapinfo untouched; the out/pkg copies too.  usage: reimages.py"""
import json, os, shutil, sys, zipfile
sys.path.insert(0, '/home/claude/mcc/conv')
import package
ROOT = '/home/claude/mcc'
maps = json.load(open(os.path.join(ROOT, 'maps', 'maps.json')))
for m in maps:
    zpath = os.path.join(ROOT, 'out', '%s-Halo-Online-Maps.zip' % m['name'])
    folder = 'dlc/Halo Online Maps/'
    images = {folder + m['scenario'] + suffix: package.image_blf(data)
              for suffix, data in package.map_images(m['picture']).items()}
    for name, blf in images.items():
        assert len(blf) < package.IMAGE_FILE_LIMIT, (name, len(blf))
    tmp = zpath + '.tmp'
    with zipfile.ZipFile(zpath) as zin, zipfile.ZipFile(tmp, 'w', zipfile.ZIP_DEFLATED) as zout:
        names = zin.namelist()
        assert all(n in names for n in images), m['scenario']
        for info in zin.infolist():
            if info.filename in images:
                zout.writestr(info.filename, images[info.filename])
            else:
                with zin.open(info) as s, zout.open(info.filename, 'w', force_zip64=True) as d:
                    shutil.copyfileobj(s, d, 1 << 20)
    os.replace(tmp, zpath)
    pkg = os.path.join(ROOT, 'out', 'pkg', m['scenario'])
    for name, blf in images.items():
        path = os.path.join(pkg, name)
        if os.path.isdir(os.path.dirname(path)):
            with open(path, 'wb') as f:
                f.write(blf)
    print(zpath, os.path.getsize(zpath))
