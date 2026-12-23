"""Adds one Blender action to an existing GLB as one more animation (23 Dec 2026): meshes, textures, weights and the other
clips stay byte for byte as they are. Used by build_runs.py and build_sapling_run.py.
"""
import json, os, struct, tempfile
import bpy


def read(p):
    d = open(p, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]
    j = json.loads(d[20:20 + n]); return j, bytearray(d[20 + n + 8:20 + n + 8 + struct.unpack('<I', d[20 + n:20 + n + 4])[0]])


def add(rig, meshes, act, clip, dst, out):
    """`act` of `rig` into the GLB `dst` as animation `clip` (one of that name is replaced); written to `out`"""
    for t in list(rig.animation_data.nla_tracks): rig.animation_data.nla_tracks.remove(t)
    rig.animation_data.action = None
    tr = rig.animation_data.nla_tracks.new(); tr.name = clip; st = tr.strips.new(clip, 0, act); st.name = clip
    for o in bpy.data.objects: o.select_set(o in meshes or o == rig)
    tmp = os.path.join(tempfile.mkdtemp(), 'run.glb')
    bpy.ops.export_scene.gltf(filepath=tmp, export_format='GLB', use_selection=True, export_yup=True, export_animations=True,
                              export_animation_mode='NLA_TRACKS', export_force_sampling=True, export_frame_range=False,
                              export_image_format='NONE')
    j, b = read(dst); r, rb = read(tmp)
    os.remove(tmp)
    name = {n['name']: i for i, n in enumerate(j['nodes'])}
    for n in r['nodes']:       # the same skeleton in both, or the turns would mean something else
        m = j['nodes'][name[n['name']]]
        for k, d0 in (('translation', [0, 0, 0]), ('rotation', [0, 0, 0, 1])):
            if n['name'] not in [x['name'] for x in r['nodes'] if 'mesh' in x]:
                assert max(abs(x - y) for x, y in zip(n.get(k, d0), m.get(k, d0))) < 1e-4, (n['name'], k)
    anim = [a for a in r['animations'] if a['name'] == clip][0]
    j['animations'] = [a for a in j['animations'] if a['name'] != clip]
    got = {}

    def take(i):
        if i not in got:
            a = dict(r['accessors'][i]); v = r['bufferViews'][a['bufferView']]
            size = {5126: 4}[a['componentType']] * {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[a['type']] * a['count']
            o = v.get('byteOffset', 0) + a.pop('byteOffset', 0)
            while len(b) % 4: b.append(0)
            j['bufferViews'].append({'buffer': 0, 'byteOffset': len(b), 'byteLength': size})
            b.extend(rb[o:o + size]); a['bufferView'] = len(j['bufferViews']) - 1
            j['accessors'].append(a); got[i] = len(j['accessors']) - 1
        return got[i]

    for s in anim['samplers']: s['input'] = take(s['input']); s['output'] = take(s['output'])
    for c in anim['channels']: c['target']['node'] = name[r['nodes'][c['target']['node']]['name']]
    j['animations'].append(anim)
    while len(b) % 4: b.append(0)
    j['buffers'][0]['byteLength'] = len(b)
    js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
    open(out, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(b)) + struct.pack('<II', len(js), 0x4E4F534A) + js
                          + struct.pack('<II', len(b), 0x004E4942) + bytes(b))
    print('wrote', out, os.path.getsize(out))
