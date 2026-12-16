# Inspect exported GLBs: nodes/children/translations, material flags, bounds (Godot axes)
import json, struct, sys, os, glob
def load(p):
    b = open(p, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    return json.loads(b[20:20 + n])
out = {}
for p in sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), '*.glb'))):
    g = load(p); nm = os.path.basename(p)[:-4]
    mats = {m['name']: {'alpha': m.get('alphaMode', 'OPAQUE'), 'double': m.get('doubleSided', False),
                        'emissive': m.get('emissiveFactor'), 'ext': list(m.get('extensions', {}).keys())}
            for m in g['materials']}
    nodes = g['nodes']
    roots = g['scenes'][0]['nodes']
    tree = {nodes[i]['name']: {'t': [round(x, 3) for x in nodes[i].get('translation', [0, 0, 0])],
                               'children': [nodes[c]['name'] for c in nodes[i].get('children', [])]} for i in roots}
    # bounds from accessors of meshes on root nodes (approx, with translation)
    lo = [1e9] * 3; hi = [-1e9] * 3
    for i in roots:
        nd = nodes[i]
        if 'mesh' not in nd: continue
        t = nd.get('translation', [0, 0, 0])
        for pr in g['meshes'][nd['mesh']]['primitives']:
            a = g['accessors'][pr['attributes']['POSITION']]
            for k in range(3):
                lo[k] = min(lo[k], a['min'][k] + t[k]); hi[k] = max(hi[k], a['max'][k] + t[k])
    out[nm] = dict(materials=mats, tree=tree, bounds_min=[round(x, 2) for x in lo], bounds_max=[round(x, 2) for x in hi])
if len(sys.argv) > 1:
    print(json.dumps(out[sys.argv[1]], indent=1, ensure_ascii=False))
else:
    for k, v in out.items():
        print(k, v['bounds_min'], v['bounds_max'], len(v['tree']), 'roots')
