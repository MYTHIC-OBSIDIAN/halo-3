"""Rewrite the main and small images (<scenario>.blf, <scenario>_sm.blf) inside the packaged zips from maps.json's
pictures with package.py's current banner, the maps themselves untouched.  usage: rebanner.py [scenario ...]"""
import json, os, shutil, sys, zipfile
sys.path.insert(0, '/home/claude/mcc/conv')
import package
ROOT = '/home/claude/mcc'
maps = json.load(open(os.path.join(ROOT, 'maps', 'maps.json')))
for m in maps:
    if sys.argv[1:] and m['scenario'] not in sys.argv[1:]: continue
    zpath = os.path.join(ROOT, 'out', '%s-Halo-Online-Maps.zip' % m['name'])
    banner = package.image_blf(package.jpeg_of(m['picture'], 0, marked=True, banner=True))
    assert len(banner) < package.IMAGE_FILE_LIMIT
    replace = {'dlc/Halo Online Maps/%s.blf' % m['scenario']: banner, 'dlc/Halo Online Maps/%s_sm.blf' % m['scenario']: banner}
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
