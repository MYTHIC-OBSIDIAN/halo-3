"""Package converted maps for the game's DLC folder, one zip a map: <data>/dlc/Halo Online Maps/<scenario>.map with its
.mapinfo and images. Metadata (display name, map id, description, picture, players) from maps.json.

usage: package_all.py <scenario> [<scenario> ...]
"""
import json, os, shutil, subprocess, sys, zipfile

ROOT = '/home/claude/mcc'
META = {m['scenario']: m for m in json.load(open(os.path.join(ROOT, 'maps', 'maps.json')))}

for scenario in sys.argv[1:]:
    m = META[scenario]
    stage = os.path.join(ROOT, 'out', 'pkg', scenario)
    shutil.rmtree(stage, ignore_errors=True)
    folder = os.path.join(stage, 'dlc', 'Halo Online Maps')
    subprocess.run([sys.executable, '-I', os.path.join(ROOT, 'conv', 'package.py'), folder,
                    os.path.join(ROOT, 'out', scenario + '.map'), scenario, str(m['map_id']), m['name'],
                    m['description'], m['picture'], '0', str(m['min_players']), str(m['max_players'])], check=True)
    zpath = os.path.join(ROOT, 'out', '%s-Halo-Online-Maps.zip' % m['name'].replace(' ', ''))  # no spaces in file names
    if os.path.exists(zpath): os.remove(zpath)
    with zipfile.ZipFile(zpath, 'w', zipfile.ZIP_DEFLATED) as z:
        for f in sorted(os.listdir(folder)):
            z.write(os.path.join(folder, f), os.path.join('dlc', 'Halo Online Maps', f))
    os.remove(os.path.join(folder, scenario + '.map'))       # the staged map (the zip holds it)
    print(zpath, os.path.getsize(zpath))
