"""Script tables for ODST: the Digsite maps' MCC ODST build (Assembly's ODSTMCC_U8_Scripting.xml: Engines.xml gives it
to "Halo ODST MCC Toolset Update 7", build Sep 1 2023 10:55:15, the maps' own) against retail ODST's
(ODST_Scripting.xml). Functions, engine globals and value types are matched by name.
Writes /home/claude/mcc/out/hs_tables_odst.json in hs_tables.json's shape, with each value type's size added."""
import json, xml.etree.ElementTree as ET
F = '/home/claude/ext/asm/Assembly/src/Blamite/Formats/'


def table(path):
    r = ET.parse(path).getroot()
    out = {}
    for sect, tag in (('functions', 'function'), ('globals', 'global'), ('valueTypes', 'type')):
        node = r.find(sect)
        out[sect] = {int(e.attrib['opcode'], 0): dict(e.attrib) for e in node.iter(tag)} if node is not None else {}
    return out


mcc = table(F + 'ODSTMCC/ODSTMCC_U8_Scripting.xml')
x = table(F + 'ODST/ODST_Scripting.xml')
res = {}
for key, sect in (('Scripts', 'functions'), ('Globals', 'globals'), ('ValueTypes', 'valueTypes')):
    by_name = {}
    for op, a in x[sect].items(): by_name.setdefault(a['name'], op)
    res[key] = {'map': {str(op): by_name.get(a['name']) for op, a in mcc[sect].items()},
                'mcc_names': {str(op): a['name'] for op, a in mcc[sect].items()},
                '360_names': {str(op): a['name'] for op, a in x[sect].items()}}
res['ValueTypes']['360_sizes'] = {str(op): int(a.get('size', '4'), 0) for op, a in x['valueTypes'].items()}
json.dump(res, open('/home/claude/mcc/out/hs_tables_odst.json', 'w'), indent=0)
for k in ('Scripts', 'Globals', 'ValueTypes'):
    m = res[k]['map']
    print(k, 'mcc', len(m), 'matched', sum(1 for v in m.values() if v is not None),
          'unmatched e.g.', [res[k]['mcc_names'][o] for o, v in m.items() if v is None][:12])
same = sum(1 for o, v in res['ValueTypes']['map'].items() if v is not None and int(o) == v)
print('value types identical numbering', same, 'of', len(res['ValueTypes']['map']))
