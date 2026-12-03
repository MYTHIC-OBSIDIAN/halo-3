"""Rewrite each packaged zip's <scenario>.mapinfo from maps.json (name, description, players), the map and images
untouched; a zip named for a map's old name is renamed.  usage: remapinfo.py [old-name=scenario ...]"""
import glob, json, os, shutil, sys, zipfile
sys.path.insert(0, '/home/claude/mcc/conv')
import package
ROOT = '/home/claude/mcc'
maps = json.load(open(os.path.join(ROOT, 'maps', 'maps.json')))
for m in maps:
    zpath = os.path.join(ROOT, 'out', '%s-Halo-Online-Maps.zip' % m['name'])
    src = zpath
    if not os.path.exists(src):
        # the zip of the same scenario under another name
        for z in glob.glob(os.path.join(ROOT, 'out', '*-Halo-Online-Maps.zip')):
            with zipfile.ZipFile(z) as zf:
                if 'dlc/Halo Online Maps/%s.mapinfo' % m['scenario'] in zf.namelist():
                    src = z
                    break
    info_name = 'dlc/Halo Online Maps/%s.mapinfo' % m['scenario']
    data = package.mapinfo(m['map_id'], m['name'], m['description'], m['scenario'], m['scenario'], 0,
                           m['min_players'], m['max_players'])
    tmp = zpath + '.tmp'
    with zipfile.ZipFile(src) as zin, zipfile.ZipFile(tmp, 'w', zipfile.ZIP_DEFLATED) as zout:
        for info in zin.infolist():
            if info.filename == info_name:
                zout.writestr(info.filename, data)
            else:
                with zin.open(info) as s, zout.open(info.filename, 'w', force_zip64=True) as d:
                    shutil.copyfileobj(s, d, 1 << 20)
    os.replace(tmp, zpath)
    if src != zpath:
        os.remove(src)
    print(zpath, os.path.getsize(zpath))
