"""Rewrite every map image (<scenario>.blf, _sm, _variant, _film, _clip) inside the packaged zips from maps.json's
pictures as package.py makes them now, the maps themselves untouched.  usage: rebanner.py [scenario ...]"""
import json, os, shutil, sys, zipfile
sys.path.insert(0, '/home/claude/mcc/conv')
import package
ROOT = '/home/claude/mcc'
maps = json.load(open(os.path.join(ROOT, 'maps', 'maps.json')))
for m in maps:
    if sys.argv[1:] and m['scenario'] not in sys.argv[1:]: continue
    zpath = os.path.join(ROOT, 'out', '%s-Halo-Online-Maps.zip' % m['name'])
    replace = {'dlc/Halo Online Maps/%s%s' % (m['scenario'], suffix): package.image_blf(jpeg)
               for suffix, jpeg in package.map_images(m['picture']).items()}
    assert all(len(b) < package.IMAGE_FILE_LIMIT for b in replace.values())
    tmp = zpath + '.tmp'
    with zipfile.ZipFile(zpath) as zin, zipfile.ZipFile(tmp, 'w', zipfile.ZIP_DEFLATED) as zout:
        for info in zin.infolist():
            if info.filename in replace:
                zout.writestr(info.filename, replace[info.filename])
            else:
                with zin.open(info) as src, zout.open(info.filename, 'w', force_zip64=True) as dst:
                    shutil.copyfileobj(src, dst, 1 << 20)
    os.replace(tmp, zpath)
    print(zpath, os.path.getsize(zpath))
