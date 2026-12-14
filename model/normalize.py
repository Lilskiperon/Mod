"""Blender makes the skinned mesh a child of an identity node.
Move it directly to the scene to follow the glTF skin recommendation."""
from pathlib import Path
import struct
import json

for path in Path(__file__).parent.glob('zharik-*.glb'):
    data=path.read_bytes()
    size=struct.unpack_from('<I',data,12)[0]
    doc=json.loads(data[20:20+size])
    root=doc['scenes'][0]['nodes']
    rig=doc['nodes'][root[0]]
    mesh=next(i for i,node in enumerate(doc['nodes']) if 'skin' in node)
    if mesh in root:
        continue
    assert set(rig)=={'name','children'} and rig['name']=='ZharikRig'
    rig['children'].remove(mesh)
    root.append(mesh)
    body=json.dumps(doc,separators=(',',':')).encode()
    body+=b' '*(-len(body)%4)
    chunk=struct.pack('<I4s',len(body),b'JSON')+body+data[20+size:]
    path.write_bytes(data[:8]+struct.pack('<I',len(chunk)+12)+chunk)
