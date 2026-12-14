"""Generate Zharik in Blender 4.3. Run in background with -- 1, 3 or 5."""
from math import sin, cos, pi, radians
from pathlib import Path
import sys
import bpy
from mathutils import Vector as V, Euler

stage = int(sys.argv[-1])
assert stage in (1, 3, 5)
out = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 24
TAU = 2*pi
verts, faces, attrs, groups, mats = [], [], [], {}, {}

def material(name, color, glow=0, metal=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    c = tuple((int(color[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
    m.diffuse_color = c
    shader = m.node_tree.nodes.get('Principled BSDF')
    for key, value in [('Base Color', c), ('Roughness', .43), ('Metallic', metal),
                       ('Emission Color', c), ('Emission Strength', glow)]:
        shader.inputs[key].default_value = value
    mats[name] = m

for entry in [
    ('night','1c1122'),('shadow','351626'),('bark','602b27'),('twig','873d26'),
    ('wood','ba6935'),('tip','efaa51'),('clay','bc3813'),('pumpkin','f46313'),
    ('rind','ff9e1b'),('gold','ffbd49',0,.52),('bronze','bd6523',0,.48),
    ('teal','09444b'),('pine','087066'),('jade','15ad84'),('lime','a0c53a'),
    ('leaf','5aa42b'),('bone','ffdfa0'),('sun','ffb326',2.2),('flame','fff594',3.3),
    ('petal','ff5364',.16),('blush','ffaca2',.22),('aurora','50ffdf',2),
    ('iris','21a5c4',.7),('cream','fff7de',1.2)]:
    material(*entry)

def add(vs, fs, mat, smooth=False):
    base = len(verts)
    verts.extend(vs)
    groups.setdefault(part,[]).extend(range(base,len(verts)))
    for i,f in enumerate(fs):
        faces.append(tuple(base+j for j in f))
        attrs.append((mat if isinstance(mat,str) else mat(i),smooth))

def rings(rows,n,mat,smooth=True):
    fs = []
    for j in range(len(rows)-1):
        for i in range(n):
            a = j*n+i
            b = j*n+(i+1)%n
            fs.append((a,b,b+n,a+n))
    fs += [tuple(reversed(range(n))),tuple(range((len(rows)-1)*n,len(rows)*n))]
    add(sum(rows,[]),fs,mat,smooth)

def oval(center,scale,mat,rot=(0,0,0),n=10,k=7,smooth=True):
    M = Euler(rot).to_matrix()
    rows = []
    for j in range(k):
        a = (j/(k-1)-.5)*pi*.94
        rows.append([V(center)+M@V((scale[0]*cos(a)*cos(i*TAU/n),
                                    scale[1]*cos(a)*sin(i*TAU/n),scale[2]*sin(a))) for i in range(n)])
    rings(rows,n,mat,smooth)

def branch(points,radii,mat,n=8,smooth=True):
    pts = list(map(V,points))
    rows = []
    ref = V((0,1,0))
    for j,p in enumerate(pts):
        d = (pts[min(j+1,len(pts)-1)]-pts[max(j-1,0)]).normalized()
        if abs(d.dot(ref))>.96: ref = V((1,0,0))
        u = ref.cross(d).normalized()
        ref = d.cross(u)
        rows.append([p+radii[j]*(u*cos(i*TAU/n)+ref*sin(i*TAU/n)) for i in range(n)])
    rings(rows,n,mat,smooth)

def leaf(a,b,w,mat,light,normal=(0,-1,.3)):
    p,q = V(a),V(b)
    d = q-p
    s = d.cross(V(normal)).normalized()*w
    t = s.cross(d).normalized()*w
    r = p+.46*d+t*.34
    m = r+t*.47
    vs = [p,r+s,m,r-s,q,r-t*.28,p+.76*d+s*.65+t*.20,p+.76*d-s*.65+t*.20]
    add(vs,[(0,1,2),(2,1,6),(2,6,4),(0,2,3),(3,2,7),(7,2,4),
            (0,5,1),(1,5,6),(6,5,4),(0,3,5),(3,7,5),(7,4,5)],
        lambda i:light if i<3 else mat)

def flower(p,size,phase):
    x,y,z = p
    for i in range(5):
        a = i*TAU/5+phase
        oval((x+size*cos(a)*.56,y,z+size*sin(a)*.56),(size*.6,size*.29,size*.36),
             'blush' if stage==3 else 'aurora',(0,-a,0),7,5)
    oval((x,y-size*.29,z),(size*.39,)*3,'sun',n=8,k=5)

# Rind cup with individually curved segments and a lantern seed suspended in a bezel.
part = 'Chest'
oval((0,0,.84),(.55,.465,.52),'clay',n=16,k=10)
for j in range(12):
    a=j*TAU/12
    x,y=sin(a),-cos(a)
    oval((x*.39,y*.335,.83),(.202,.208,.458),'pumpkin' if j%3 else 'rind',(0,0,a),10,9)
    if stage==5:
        branch([(x*r,y*r*.92,z) for r,z in [(.39,.455),(.53,.6),(.60,.82),(.56,1.05),(.46,1.18)]],
               [.008,.019,.023,.019,.006],'aurora',6)
for i in [-1,1]:
    for j in range(3):
        x=i*(.32+.061*j)
        oval((x,-.475+.04*j,.705+.076*(j%2)),(.022,.022,.035),'sun',n=6,k=4)
oval((0,-.52,.849),(.234,.089,.294),'shadow')
oval((0,-.565,.854),(.182,.068,.241),'bronze')
oval((0,-.60,.854),(.144,.057,.207),'night')
branch([(0,-.637,.70),(0,-.65,.76),(0,-.65,.853),(.024,-.65,.94),(.015,-.64,1.04)],
       [.02,.099,.108,.068,.006],'aurora' if stage==5 else 'sun',10)
oval((-.016,-.745,.811),(.044,.018,.076),'flame',(0,-.2,0))
for i in (-1,1):
    branch([(i*.008,-.66,.594),(i*.143,-.63,.69),(i*.203,-.598,.85),(i*.158,-.598,.985)],
           [.026,.034,.023,.003],'gold')
    for j in range(2):
        leaf((i*.094,-.608,.645),(i*(.25+.152*j),-.523,.54+.095*j),.052,'teal','jade')
# Layered mantle and side knot.
for j in range(14):
    a=j*TAU/14
    x,y=sin(a),-cos(a)
    leaf((x*.26,y*.265,1.37),(x*(.79 if j%2 else .65),y*.663,1.00+.107*cos(a*3)),
         .176,'teal','pine' if j%3 else 'jade',(x,y,1))
oval((0,0,1.338),(.603,.555,.178),'teal')
oval((0,-.021,1.371),(.60,.57,.125),'pine',(0,.115,0))
oval((-.433,-.364,1.309),(.146,.119,.13),'gold')
oval((-.46,-.437,1.324),(.098,.08,.096),'jade')
for j in range(2):
    leaf((-.455,-.39,1.27),(-.831+.232*j,-.461,.975-.106*j),.112,'pine','jade')
part='Head'
oval((0,0,1.765),(.537,.462,.476),'bark',n=18,k=11)
oval((0,-.188,1.753),(.502,.372,.393),'shadow',n=18,k=10)
for s in (-1,1):
    # Pointed ears, inset eyes with vertical pupils, curled cheek markings.
    leaf((s*.39,-.06,1.71),(s*.79,.01,1.934),.136,'twig','wood')
    leaf((s*.45,-.145,1.72),(s*.725,-.054,1.893),.071,'clay','rind')
    eye=(0,-s*.245,s*.37)
    for yy,ww,hh,mm in [(-.484,.181,.164,'twig'),(-.504,.166,.147,'night'),(-.534,.123,.119,'sun')]:
        oval((s*.213,yy,1.748),(ww,.059,hh),mm,eye,12,8)
    oval((s*.209,-.591,1.747),(.049,.021,.086),'night',eye)
    oval((s*.206-.021,-.612,1.80),(.026,.015,.029),'cream',n=7,k=5)
    branch([(s*.037,-.567,1.876),(s*.178,-.569,1.927),(s*.37,-.484,1.971),(s*.507,-.32,2.025)],
           [.022,.062,.047,.006],'rind')
    for j in range(3):
        oval((s*(.225+j*.058),-.495+j*.035,1.562+.028*j),(.014,.019,.025),'rind',eye,6,4)
    branch([(s*.354,-.4,1.568),(s*.412,-.338,1.623),(s*.483,-.25,1.734)],
           [.007,.026,.004],'gold')
branch([(-.139,-.493,1.557),(-.05,-.516,1.538),(.055,-.521,1.547),(.15,-.504,1.59)],
       [.007,.014,.014,.004],'night')
oval((0,-.562,1.652),(.047,.031,.029),'twig',n=8,k=5)
branch([(.088,-.514,1.573),(.09,-.524,1.513)],[.024,.003],'bone')
# Scalloped pumpkin hood.
for j in range(10):
    a=j*TAU/10
    x,y=sin(a),-cos(a)
    oval((x*.282,y*.257,2.011+.083*cos(a)),(.222,.313,.208),'pumpkin' if j%2 else 'clay',
         (-.26,0,a),10,7)
    leaf((0,0,2.264),(x*.49,y*.446,2.046+.079*cos(a)),.105,'pine','leaf' if j%2 else 'jade',(x,y,1))
leaf((0,-.48,2.194),(0,-.604,1.933),.082,'bronze','gold')
oval((0,-.602,2.046),(.044,.026,.062),'aurora' if stage==5 else 'flame')
part='Bud'
branch([(0,0,2.21),(0,.017,2.339),(-.051,.02,2.451),(-.013,.014,2.545)],
       [.104,.072,.045,.02],'leaf')
leaf((-.032,.02,2.401),(.327,-.02,2.612),.113,'leaf','lime')
leaf((-.035,.013,2.446),(-.293,-.042,2.555),.092,'pine','jade')
if stage>1: flower((-.026,-.048,2.54),.103,0)
part='Head'
for s in [-1,1]:
    def horn(points,r):
        branch([(s*x,y,z) for x,y,z in points],r,'twig',9)
        x,y,z=points[-1]
        oval((s*x,y,z),(.031,.029,.045),'tip',n=7,k=5)
    shift=.025*s
    horn([(.374,0,2.01),(.511,0,2.236),(.73,.03,2.335),(.812,.078,2.539+shift),(.80,.094,2.69+shift)],
         [.129,.112,.087,.057,.023])
    horn([(.55,0,2.244),(.555,.007,2.491),(.482,0,2.655)],[.084,.055,.022])
    horn([(.744,.053,2.367),(.952,.032,2.401), (1.048,.024,2.52-shift)],[.066,.045,.022])
    branch([(s*.421,0,2.088),(s*.457,0,2.15)],[.139,.134],'gold',10)
    leaf((s*.527,.032,2.411),(s*.345,0,2.513),.064,'pine','lime')
    leaf((s*.865,.043,2.395),(s*1.12,-.019,2.286),.087,'leaf','lime')
    if stage>=3:
        for i,(x,y,z,size) in enumerate([(.53,-.05,2.53,.1),(.812,-.012,2.657+shift,.128),(.983,-.03,2.421,.089)]):
            flower((s*x,y,z),size,i)
        leaf((s*.79,.04,2.58),(s*1.03,.05,2.738),.079,'pine','jade')
        leaf((s*.767,.04,2.54),(s*.637,.038,2.817),.069,'leaf','lime')
    if stage==5:
        for x,y,z in [(.475,0,2.68),(.828,.04,2.796),(1.064,.04,2.547)]:
            branch([(s*x,y,z),(s*(x+.021),y,z+.077),(s*(x-.033),y,z+.166)],
                   [.008,.038,.002],'aurora',6)
    # Bent sapling arms, bracers and root hands.
    part='Arm'+str(s)
    branch([(s*.484,0,1.197),(s*.692,-.009,1.067),(s*.78,-.079,.934)],
           [.131,.112,.109],'bark')
    oval((s*.614,-.025,1.154),(.169,.192,.183),'teal')
    leaf((s*.49,-.103,1.314),(s*.873,-.135,1.069),.153,'pine','jade',(s*.4,-1,1))
    part='Hand'+str(s)
    branch([(s*.748,-.055,.986),(s*.787,-.137,.873),(s*.815,-.258,.721)],
           [.115,.131,.105],'wood')
    for t,mat in [(0,'bronze'),(.055,'gold')]:
        branch([(s*.792,-.164-t,.846-t),(s*.8,-.211-t,.803-t)],
               [.155,.148],mat,9,False)
    oval((s*.819,-.282,.666),(.162,.168,.156),'twig')
    for j in [-1,0,1]:
        a=s*(.818+j*.089)
        branch([(a,-.338,.665),(a,-.397,.575+j*.015),(a-.024*s,-.418,.52+j*.02)],
               [.066,.054,.017],'wood',7)
    oval((s*.697,-.398,.687),(.071,.077,.102),'wood',(0,-s*.55,0),8,5)
    part='Foot'+str(s)
    branch([(s*.215,0,.568),(s*.312,-.008,.303),(s*.343,-.061,.111)],[.14,.135,.137],'bark')
    oval((s*.34,-.106,.151),(.204,.289,.148),'twig',(0,0,s*.175))
    for j in [-1,0,1]:
        oval((s*(.372+.107*j),-.31+.038*j,.104),(.083,.143,.095),'wood',(0,0,s*.21),8,5)
    leaf((s*.288,-.119,.392),(s*.568,-.246,.209),.092,'teal','jade')
    part='Head'

# Rigid skinning. The common local axes make the clips equally usable on all three meshes.
mesh = bpy.data.meshes.new('Zharik')
mesh.from_pydata(verts,[],faces)
mesh.update()
obj=bpy.data.objects.new('Zharik_%d'%stage,mesh)
scene.collection.objects.link(obj)
for m in mats.values(): mesh.materials.append(m)
indices = {name:i for i,name in enumerate(mats)}
for poly,(mat,smooth) in zip(mesh.polygons,attrs):
    poly.material_index=indices[mat]
    poly.use_smooth=smooth
rig=bpy.data.objects.new('ZharikRig',bpy.data.armatures.new('Sprig'))
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active=rig
bpy.ops.object.mode_set(mode='EDIT')
def bone(name,parent,p):
    b=rig.data.edit_bones.new(name)
    b.head=p
    b.tail=V(p)+V((0,.18,0))
    if parent: b.parent=rig.data.edit_bones[parent]
bone('Root',None,(0,0,.03))
bone('Chest','Root',(0,0,.55))
bone('Head','Chest',(0,0,1.4))
bone('Bud','Head',(0,0,2.22))
for s in [-1,1]:
    bone('Arm'+str(s),'Chest',(s*.496,0,1.175))
    bone('Hand'+str(s),'Arm'+str(s),(s*.763,-.081,.945))
    bone('Foot'+str(s),'Root',(s*.241,0,.469))
bpy.ops.object.mode_set(mode='OBJECT')
for key,ids in groups.items():
    obj.vertex_groups.new(name=key).add(ids,1,'REPLACE')
obj.parent=rig
obj.modifiers.new('Skin','ARMATURE').object=rig
rig.animation_data_create()
poses=rig.pose.bones
for b in poses: b.rotation_mode='XYZ'

for name,duration in [('Idle',72),('Run',20),('Strike',24),('Shoot',26),('Cast',36),
                      ('Guard',32),('Hurt',14),('Fall',32)]:
    act=bpy.data.actions.new(name)
    act.use_fake_user=True
    rig.animation_data.action=act
    for f in range(duration+1):
        for b in poses:
            b.rotation_euler=(0,0,0)
            b.location=(0,0,0)
        t=f/duration
        a=sin(TAU*t)
        p=sin(pi*t)**2
        def rot(key,x=0,y=0,z=0):
            poses[key].rotation_euler=tuple(map(radians,(x,y,z)))
        def move(key,x=0,y=0,z=0):
            poses[key].location=(x,y,z)
        rot('Bud',a*6,7*sin(TAU*t*2))
        if name=='Idle':
            move('Chest',z=p*.036)
            rot('Head',-3*a,4*a,6*p)
            for s in [-1,1]: rot('Arm'+str(s),a*4,-s*6*p)
        if name=='Run':
            move('Chest',z=.076*a*a)
            rot('Chest',12,3*a,-10*a)
            rot('Head',-8,0,9*a)
            for s in [-1,1]:
                rot('Arm'+str(s),s*44*a,-s*9)
                rot('Hand'+str(s),-29)
                rot('Foot'+str(s),-s*31*a)
                move('Foot'+str(s),z=.142*max(s*cos(TAU*t),0))
        if name=='Strike':
            k=max(0,1-abs(t-.59)*3)**2
            rot('Chest',-13*p+34*k,0,-36*p+71*k)
            rot('Arm-1',45*p-132*k,30*p,-4)
            rot('Arm1',-22*p+42*k,-12*p)
            rot('Head',6*p-12*k,0,27*p-51*k)
            move('Chest',y=-.18*k)
        if name=='Shoot':
            k=max(0,1-abs(t-.59)*4)
            rot('Head',-16*p+31*k,0,4*p)
            rot('Chest',-10*p+20*k)
            for s in [-1,1]: rot('Arm'+str(s),-49*p,-s*15*p,-s*26*p)
        if name=='Cast':
            rot('Chest',-12*p)
            rot('Head',9*a)
            for s in [-1,1]:
                rot('Arm'+str(s),-117*p,-s*28*p)
                rot('Hand'+str(s),-22*p,s*a*21)
        if name=='Guard':
            rot('Chest',16*p)
            move('Chest',z=-.094*p)
            rot('Head',7*p)
            for s in [-1,1]:
                rot('Arm'+str(s),-63*p,s*28*p,-s*28*p)
                rot('Hand'+str(s),-45*p,s*9*p,-s*33*p)
        if name=='Hurt':
            rot('Chest',-28*p,12*p,5*p)
            rot('Head',18*p)
            for s in [-1,1]: rot('Arm'+str(s),-34*p,-s*24*p)
        if name=='Fall':
            k=min(1,(t/.72)**2)
            bounce=max(0,sin((t-.72)*pi/.28)) if t>.72 else 0
            rot('Root',-90*k+7*bounce)
            move('Root',y=-.34*k,z=.54*k+.055*bounce)
            rot('Head',10*k,-13*k)
            for s in [-1,1]: rot('Arm'+str(s),-8*k,-s*56*k)
        for b in poses:
            b.keyframe_insert('rotation_euler',frame=f+1)
            b.keyframe_insert('location',frame=f+1)
rig.animation_data.action=bpy.data.actions['Idle']
scene.frame_start,scene.frame_end=1,73
scene.frame_set(1)
bpy.ops.export_scene.gltf(filepath=str(out/f'zharik-{stage}.glb'),export_format='GLB',
    export_animation_mode='ACTIONS',export_force_sampling=True,export_frame_range=False,
    export_optimize_animation_size=True,export_optimize_animation_keep_anim_armature=False)
print('Mesh',len(verts),'vertices',len(faces),'polygons')
def aim(obj,p):
    obj.rotation_euler=(V(p)-obj.location).to_track_quat('-Z','Y').to_euler()
def lamp(name,xyz,col,energy,size):
    data=bpy.data.lights.new(name,'AREA')
    data.shape='DISK'
    data.color=col
    data.energy=energy
    data.size=size
    o=bpy.data.objects.new(name,data)
    scene.collection.objects.link(o)
    o.location=xyz
    aim(o,(0,0,1.32))
lamp('Honey',(-3,-4,5.5),(1,.81,.56),520,3.8)
lamp('Snow',(3,-2,2.6),(.48,.71,1),250,2.7)
lamp('Rim',(1.3,2,3.65),(.46,1,.92),540,2.1)
lamp('Amber',(-2.2,1.4,2.3),(1,.38,.09),310,2.1)
world=bpy.data.worlds.new('Woods')
scene.world=world
world.color=(.075,.095,.15)
camera=bpy.data.cameras.new('Portrait')
cam=bpy.data.objects.new('Portrait',camera)
scene.collection.objects.link(cam)
scene.camera=cam
cam.location=(2.65,-9,3.62)
camera.type='ORTHO'
camera.ortho_scale=3.24
aim(cam,(0,0,1.414))
scene.render.engine='CYCLES'
scene.cycles.samples=96
scene.cycles.max_bounces=2
scene.cycles.sample_clamp_indirect=1.5
scene.cycles.use_denoising=False
scene.render.film_transparent=True
scene.render.resolution_x=scene.render.resolution_y=820
scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.view_settings.view_transform='AgX'
scene.view_settings.look='AgX - Medium High Contrast'
scene.render.filepath='//zharik-%d.png'%stage
if stage==5:
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'zharik.blend'),compress=True)
scene.render.filepath=str(out/f'zharik-{stage}.png')
bpy.ops.render.render(write_still=True)
