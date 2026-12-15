"""Generate native candidate models from the project's original GLB files.
Requires a separate, pinned checkout of neptunehs/BMA-BSA-BMS-Exporter.
No game content is read by this tool.
"""
import argparse
import json
from pathlib import Path
import struct
import subprocess
import sys
import tempfile

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'wotn/assets'
def pack(fmt,*values):
    return struct.pack('<'+fmt,*values)

def load(path):
    raw=path.read_bytes()
    end=20+struct.unpack_from('<I',raw,12)[0]
    return json.loads(raw[20:end]),bytearray(raw[end+8:])

def dump(target,doc,buf):
    doc['buffers'][0]['byteLength']=len(buf)
    body=json.dumps(doc,separators=(',',':')).encode()
    body+=b' '*(-len(body)%4)
    content=pack('I4s',len(body),b'JSON')+body+pack('I4s',len(buf),b'BIN\0')+buf
    target.write_bytes(pack('4sII',b'glTF',2,len(content)+12)+content)

def atlas(doc,buf,name):
    # Every material samples the centre of one flat palette tile.
    # This preserves the original Blender colours in one DXT1 diffuse material.
    palette=[]
    for mat in doc['materials']:
        rgb=mat['pbrMetallicRoughness']['baseColorFactor'][:3]
        r,g,b=[round(min(1,v)**(1/2.2)*m) for v,m in zip(rgb,(31,63,31))]
        palette.append((r<<11)|(g<<5)|b)
    assert len(palette)<=32
    palette+=[0]*(32-len(palette))
    for prim in doc['meshes'][0]['primitives']:
        slot=prim['material']
        uv=pack('ff',(slot%8+.5)/8,(slot//8+.5)/4)
        count=doc['accessors'][prim['attributes']['POSITION']]['count']
        prim['attributes']['TEXCOORD_0']=len(doc['accessors'])
        doc['accessors'].append(dict(bufferView=len(doc['bufferViews']),componentType=5126,count=count,type='VEC2'))
        doc['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=8*count,target=34962))
        buf.extend(uv*count)
    raw=pack('4s7I',b'DDS ',124,0x81007,64,128,4096,0,0)+bytes(44)
    raw+=pack('II4s',32,4,b'DXT1')+bytes(20)+pack('I',0x1000)+bytes(16)
    for y in range(16):
        for x in range(32):
            color=palette[(y//4)*8+x//4]
            raw+=pack('HHI',color,0,0)
    assert len(raw)==4224
    (OUT/(name+'_diff.dds')).write_bytes(raw)

def export(exporter,tmp,stage):
    doc,buf=load(ROOT/f'model/zharik-{stage}.glb')
    name=f'zharik_{stage}'
    atlas(doc,buf,name)
    source=tmp/(name+'.glb')
    mesh=OUT/(name+'.bma')
    animations=doc.pop('animations')
    dump(source,doc,buf)
    opts=['--game-scale','1.25']
    def convert(script,*args):
        subprocess.run([sys.executable,str(exporter/script),*args,*opts],check=True)
    convert('glb_to_bma.py',source,mesh,'--no-partition')
    assert (name+'_diff.dds').encode() in mesh.read_bytes()
    for anim in animations:
        doc['animations']=[anim]
        dump(source,doc,buf)
        clip=anim['name'].lower()
        target=tmp/(name+'_'+clip+'.bsa')
        convert('glb_to_bsa.py',source,mesh,target,'--fps','24')
        data=target.read_bytes()
        dest=OUT/('zharik_'+clip+'.bsa')
        if stage==1:
            dest.write_bytes(data)
        else:
            assert dest.read_bytes()==data, 'Forms must share a skeleton'

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('exporter',type=Path,help='Path to glb-bmabsa in the exporter checkout')
    args=parser.parse_args()
    OUT.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory() as d:
        for i in (1,3,5):
            export(args.exporter.resolve(),Path(d),i)
