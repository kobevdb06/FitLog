# Van het MakeHuman-basislichaam naar de FitLog-figuur: egaal, short, schoenen, spieren.
import bpy, bmesh, sys, math, os
import numpy as np
from mathutils import Vector, Matrix
D=os.path.dirname(os.path.abspath(__file__)); a=sys.argv[sys.argv.index('--')+1:]
out=a[0]; views=a[1].split(','); themes=a[2].split(','); W,H=[int(x) for x in a[3].split('x')]
bpy.ops.wm.open_mainfile(filepath=os.path.join(D,'basis.blend'))
h=next(o for o in bpy.data.objects if o.type=='MESH'); rig=next(o for o in bpy.data.objects if o.type=='ARMATURE')
bpy.context.view_layer.objects.active=h; h.select_set(True)
# vormen vastzetten (de lichaamsbouw staat in shape keys)
if h.data.shape_keys: bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
for m in list(h.modifiers): h.modifiers.remove(m)
gi={g.name:g.index for g in h.vertex_groups}
def member(o,name,th=.01):
    i=gi[name]; return {v.index for v in o.data.vertices for g in v.groups if g.group==i and g.weight>th}
body=member(h,'body'); hoofdhuid=member(h,'scalp')&body; tights=member(h,'helper-tights'); eyes=member(h,'helper-l-eye')|member(h,'helper-r-eye')
def part(keep,name):
    o=h.copy(); o.data=h.data.copy(); o.name=name; bpy.context.collection.objects.link(o)
    b=bmesh.new(); b.from_mesh(o.data); b.verts.ensure_lookup_table()
    bmesh.ops.delete(b,geom=[v for v in b.verts if v.index not in keep],context='VERTS'); b.to_mesh(o.data); b.free(); o.data.materials.clear(); return o
lijf=part(body,'lijf'); oog=part(eyes,'ogen'); short=part(body,'short'); schoen=part(body,'schoen'); haar=part(hoofdhuid,'haar')
lp=[h.data.vertices[i].co.copy() for i in member(h,'lips')&body]; LF=min(v.y for v in lp); LC=sum(v.z for v in lp)/len(lp)
bpy.data.objects.remove(h)
ss=lambda e0,e1,x: (lambda t:t*t*(3-2*t))(max(0,min(1,(x-e0)/(e1-e0))))
def edit(o,f):
    b=bmesh.new(); b.from_mesh(o.data); f(b); b.normal_update(); b.to_mesh(o.data); b.free(); o.data.update()
def smooth(b,vs,n,f=.5):
    for _ in range(n): bmesh.ops.smooth_vert(b,verts=vs,factor=f,use_axis_x=True,use_axis_y=True,use_axis_z=True)
# gezicht en borst rustiger: details gladgestreken
def calm(b):
    # Het gezicht zachter, zonder de oren en de schedel mee te trekken.
    face=[v for v in b.verts if v.co.z>1.50 and v.co.y<-.075]; smooth(b,face,6,.45)
    nip=[v for v in b.verts if 1.15<v.co.z<1.32 and v.co.y<-.08 and .05<abs(v.co.x)<.16]; smooth(b,nip,8,.5)
    toe=[v for v in b.verts if v.co.z<.07]; bmesh.ops.delete(b,geom=toe,context='VERTS')
edit(lijf,calm)
# de mond dicht: de opening tussen de lippen wordt gevuld
def mond(b):
    b.normal_update(); L=[v for v in b.verts if abs(v.co.z-LC)<.012 and abs(v.co.x)<.034 and v.co.y<LF+.030]
    print('MOND',LF,LC,len(L))
    bmesh.ops.create_uvsphere(b,u_segments=24,v_segments=12,radius=1,matrix=Matrix.Translation((0,LF+.0245,LC))@Matrix.Diagonal((.031,.0205,.0065,1)))
edit(lijf,mond)
vgh=lijf.vertex_groups['head']; vgh.add([v.index for v in lijf.data.vertices if not v.groups],1,'REPLACE')
# short: een kopie van de huid, losser gemaakt en overal buiten het lichaam gehouden
from mathutils.bvhtree import BVHTree
huid=BVHTree.FromPolygons([v.co.copy() for v in lijf.data.vertices],[list(p.vertices) for p in lijf.data.polygons])
def buiten(vs,marge):
    for v in vs:
        c,n,_,_=huid.find_nearest(v.co)
        if (v.co-c).dot(n)<marge: v.co=c+n*marge
ZT,ZB=.990,.655
def golf(p): # rustige plooien in stof: een paar trage golven, geen ruis
    return math.sin(p.x*46+p.z*13+1.1)*math.sin(p.y*39-p.z*21)+.6*math.sin(p.x*23-p.y*31+p.z*34)
def shorts(b):
    for z,n in ((ZT,1),(ZB,-1)):
        bmesh.ops.bisect_plane(b,geom=b.verts[:]+b.edges[:]+b.faces[:],plane_co=(0,0,z),plane_no=(0,0,n),clear_outer=True)
    bmesh.ops.delete(b,geom=[v for v in b.verts if abs(v.co.x)>.33],context='VERTS'); b.normal_update()
    # het kruis en de bilnaad vlakker, zodat het stof wordt en geen huid
    mid=[v for v in b.verts if abs(v.co.x)<.06 and ZB+.09<v.co.z<ZT-.03 and not v.is_boundary]; smooth(b,mid,26,.5)
    inn=[v for v in b.verts if not v.is_boundary]; smooth(b,inn,5,.5); b.normal_update()
    # losser naar beneden toe; aan de binnenkant minder, anders lopen de pijpen door elkaar
    for v in b.verts:
        t=1-ss(ZB,.93,v.co.z); sx=1 if v.co.x>=0 else -1; bin=ss(.1,.8,-v.normal.x*sx) if v.co.z<.86 else 0
        o=(.0062+.019*t)*(1-bin)+.0050*bin; v.co+=v.normal*(o+.0016*t*(1-bin)*golf(v.co))
        if v.co.z<.84: v.co.x=sx*max(abs(v.co.x),.0035)
    for _ in range(3): buiten(b.verts,.0085); smooth(b,[v for v in b.verts if not v.is_boundary],1,.4)
    buiten(b.verts,.0085)
    # stof spant over de bilnaad heen in plaats van erin te vallen
    for v in b.verts:
        x=abs(v.co.x)
        if v.co.y>.01 and x<.062 and v.co.z>.80:
            q=[huid.ray_cast(Vector((k*.062,.6,v.co.z)),Vector((0,-1,0)))[0] for k in (1,-1)]
            if None not in q: v.co.y=max(v.co.y,v.co.y+(max(p.y for p in q)+.006-v.co.y)*ss(.80,.87,v.co.z)*(1-ss(.045,.062,x)))
    smooth(b,[v for v in b.verts if v.co.y>.01 and abs(v.co.x)<.08 and .82<v.co.z<ZT-.015],4,.4); buiten(b.verts,.0085)
edit(short,shorts)
m=short.modifiers.new('dik','SOLIDIFY'); m.thickness=.003; m.offset=-1
# kort kapsel: de hoofdhuid, opzij kort en bovenop langer, met lokken naar opzij gekamd
def kapsel(b):
    # de haarlijn volgt eerst de blokjes van het net: glad trekken over de huid
    for _ in range(6):
        R={v:[e.other_vert(v).co.copy() for e in v.link_edges if e.is_boundary] for v in b.verts if v.is_boundary}
        for v,q in R.items():
            if len(q)==2: v.co=huid.find_nearest(v.co*.5+(q[0]+q[1])*.25)[0]
        smooth(b,[v for v in b.verts if not v.is_boundary],1,.2)
    for _ in range(2): bmesh.ops.subdivide_edges(b,edges=b.edges[:],cuts=1,use_grid_fill=True,smooth=.6)
    b.normal_update(); rand=[v.co.copy() for v in b.verts if v.is_boundary]; top=max(v.co.z for v in b.verts)
    from mathutils.kdtree import KDTree
    k=KDTree(len(rand)); [k.insert(c,i) for i,c in enumerate(rand)]; k.balance(); nieuw=[]
    for v in b.verts:
        d=k.find(v.co)[2]; h=ss(top-.115,top-.030,v.co.z); voor=ss(.00,.10,-v.co.y)*h
        lok=math.sin((v.co.x*1.0+v.co.y*.42+.012*math.sin(v.co.y*60))*190)*.6+math.sin((v.co.x-v.co.y*.25)*118+.8)*.5
        dik=.0045+.0140*h+.0090*voor; nieuw.append(v.co+v.normal*(dik*ss(-.004,.020,d)+.0034*lok*(.35+.65*h)*ss(.004,.02,d)-.0012*(1-ss(0,.006,d))))
    for v,c in zip(b.verts,nieuw): v.co=c
edit(haar,kapsel)
# schoenen: voet omhuld, glad en met een vlakke zool
def shoes(b):
    bmesh.ops.delete(b,geom=[v for v in b.verts if v.co.z>.105],context='VERTS'); b.normal_update()
    for v in b.verts: v.co+=v.normal*.010
    e=[x for x in b.edges if x.is_boundary]; bmesh.ops.holes_fill(b,edges=e,sides=0)
edit(schoen,shoes)
bpy.context.view_layer.objects.active=schoen
r=schoen.modifiers.new('r','REMESH'); r.mode='VOXEL'; r.voxel_size=.0045
q=schoen.modifiers.new('s','SMOOTH'); q.iterations=14; q.factor=.6
dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(schoen.evaluated_get(dg)); schoen.modifiers.clear(); schoen.data=me
schoen.vertex_groups.clear(); fg={s:schoen.vertex_groups.new(name='foot_'+s) for s in 'lr'}; bg={s:schoen.vertex_groups.new(name='ball_'+s) for s in 'lr'}
for v in schoen.data.vertices:
    v.co.z=max(v.co.z,.0); 
    s='l' if v.co.x>0 else 'r'; t=ss(-.115,-.155,v.co.y) if False else ss(.115,.155,-v.co.y); fg[s].add([v.index],1-t,'REPLACE'); bg[s].add([v.index],t,'REPLACE')
# --------------------------------------------------- spieren, in de ruststand
J={b.name:(b.head_local.copy(),b.tail_local.copy()) for b in rig.data.bones}
ang=lambda p,A,B:(lambda ax,t:(t,(p-A-ax*((p-A).dot(ax)))))((B-A).normalized(),(p-A).dot(B-A)/(B-A).length_squared)
def spier(p,n):
    s='l' if p.x>=0 else 'r'; sx=1 if s=='l' else -1; x=p.x*sx; o={}
    A,_=J['thigh_'+s]; K,_=J['calf_'+s]; t,r=ang(p,A,K); f=math.degrees(math.atan2(r.x*sx,-r.y)) # 0 voor, + buiten
    if x<.33 and -.12<t<1.02 and p.z<1.0:
        o['quadriceps']=ss(-66,-46,f)*(1-ss(66,92,f))*ss(.02,.2,t)*(1-ss(-.05,.05,t-(.80+.085*math.exp(-((f+34)/22)**2)+.045*math.exp(-((f-40)/22)**2))))
        b=abs(f)>90; g=180-abs(f)
        o['hamstrings']=(1-ss(48,72,g))*ss(.27,.36,t)*(1-ss(.78,.92,t))
        o['bil']=(1-ss(60,92,g))*ss(-.13,-.02,t)*(1-ss(.14,.25,t))*ss(.004,.03,x)
    An,_=J['foot_'+s]; t2,r2=ang(p,K,An); f2=math.degrees(math.atan2(r2.x*sx,-r2.y))
    if -.03<t2<.8: o['kuit']=(1-ss(68,96,180-abs(f2)))*ss(.02,.12,t2)*(1-ss(.40,.54,t2+.0009*abs(180-abs(f2)-25)))
    o['onderrug']=ss(.012,.022,x)*(1-ss(.045,.07,x))*ss(.98,1.02,p.z)*(1-ss(1.13,1.22,p.z))*ss(.03,.06,p.y)
    return o
ACT={'quadriceps':1,'bil':.36,'hamstrings':.36,'kuit':.36,'onderrug':.36}
def paint(o):
    c=o.data.color_attributes.new('spier','FLOAT_COLOR','POINT'); n=len(o.data.vertices)
    k=np.array([max((ACT[m]*w for m,w in spier(v.co,v.normal).items()),default=0) for v in o.data.vertices])*(.42 if o is short else 1)
    e=np.empty(len(o.data.edges)*2,int); o.data.edges.foreach_get('vertices',e); e=e.reshape(-1,2)
    d=np.maximum(np.bincount(e.ravel(),minlength=n),1)
    for _ in range(14): k=.5*k+.5*(np.bincount(e[:,0],k[e[:,1]],n)+np.bincount(e[:,1],k[e[:,0]],n))/d
    c.data.foreach_set('color',np.stack([k,k,k,np.ones(n)],1).ravel().astype('f'))
for o in (lijf,short): 
    s=o.modifiers.new('sub','SUBSURF'); s.levels=s.render_levels=2
    dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg); 
    vg=[g.name for g in o.vertex_groups]; o.modifiers.clear(); o.data=me
    if o is lijf:
        edit(o,lambda b: bmesh.ops.delete(b,geom=[f for f in b.faces if all(ZB+.075<v.co.z<ZT-.007 and abs(v.co.x)<.30 for v in f.verts)],context='FACES'))
    paint(o)
print('DRIEHOEKEN',{o.name:sum(len(p.vertices)-2 for p in o.data.polygons) for o in(lijf,oog,short,schoen)})
for o in (lijf,oog,short,schoen):
    o.parent=rig; m=o.modifiers.new('rig','ARMATURE'); m.object=rig; m.use_deform_preserve_volume=True
    for p in o.data.polygons: p.use_smooth=True
if oog:
    s=oog.vertex_groups; g=s.get('head') or s.new(name='head'); g.add(range(len(oog.data.vertices)),1,'REPLACE')
# --------------------------------------------------- houding: ontspannen staan
def turn(b,axis,deg):
    p=rig.pose.bones[b]; bpy.context.view_layer.update(); R=Matrix.Rotation(math.radians(deg),4,axis); hd=p.head.copy()
    p.matrix=Matrix.Translation(hd)@R@Matrix.Translation(-hd)@p.matrix; bpy.context.view_layer.update()
for s,k in (('l',1),('r',-1)):
    turn('upperarm_'+s,'Y',27*k); turn('lowerarm_'+s,'X',36); turn('lowerarm_'+s,'Y',9*k)
    turn('thigh_'+s,'Y',3*k); turn('foot_'+s,'Y',-3*k)
if len(a)>4 and a[4]=='diep':
    an0=(rig.pose.bones['foot_l'].head).copy()
    turn('pelvis','X',36)
    for s,k in (('l',1),('r',-1)):
        turn('thigh_'+s,'X',-36-91); turn('calf_'+s,'X',91+31); turn('foot_'+s,'X',-31); turn('thigh_'+s,'Z',20*k)
        turn('upperarm_'+s,'X',-36-70); turn('lowerarm_'+s,'X',-16)
    turn('neck_01','X',-22)
    rig.location+=an0-rig.pose.bones['foot_l'].head; rig.location.x=0
# --------------------------------------------------- ruimte en licht
srgb=lambda hx,al=1:[((int(hx[i:i+2],16)/255+.055)/1.055)**2.4 if int(hx[i:i+2],16)>10 else int(hx[i:i+2],16)/255/12.92 for i in(1,3,5)]+[al]
TH={'donker':dict(bg='#1A202B',disc='#1C222D',body='#98A1B1',cloth='#454F62',shoe='#333C4C',sole='#7C869A',mus='#6E9BFF',key=125,fill=.26,rim=120),
    'licht':dict(bg='#FFFFFF',disc='#EEF1F6',body='#C3CAD6',cloth='#79849A',shoe='#4A546A',sole='#E3E7EE',mus='#2563EB',key=115,fill=.62,rim=25)}
def mat(n):
    m=bpy.data.materials.new(n); m.use_nodes=True; return m
M={n:mat(n) for n in('lijf','stof','schoen','zool','vloer')}
def link(m,base,rough,mus=None):
    nt=m.node_tree; nt.nodes.clear(); o=nt.nodes.new('ShaderNodeOutputMaterial'); p=nt.nodes.new('ShaderNodeBsdfPrincipled'); nt.links.new(p.outputs[0],o.inputs[0]); p.inputs['Base Color'].default_value=base; p.inputs['Roughness'].default_value=rough
    if mus:
        at=nt.nodes.new('ShaderNodeVertexColor'); at.layer_name='spier'; mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'
        ci=[i for i in mx.inputs if i.type=='RGBA']; nt.links.new(at.outputs['Color'],mx.inputs[0]); ci[0].default_value=base; ci[1].default_value=mus
        nt.links.new([x for x in mx.outputs if x.type=='RGBA'][0],p.inputs['Base Color']); p.inputs['Emission Color'].default_value=mus
        ml=nt.nodes.new('ShaderNodeMath'); ml.operation='MULTIPLY'; ml.inputs[1].default_value=.08; nt.links.new(at.outputs['Color'],ml.inputs[0]); nt.links.new(ml.outputs[0],p.inputs['Emission Strength'])
for o,m in((lijf,'lijf'),(oog,'lijf'),(short,'stof'),(schoen,'schoen')): o.data.materials.append(M[m])
schoen.data.materials.append(M['zool'])
for f in schoen.data.polygons: f.material_index=int(sum(schoen.data.vertices[i].co.z for i in f.vertices)/len(f.vertices)<.020)
bpy.ops.mesh.primitive_cylinder_add(vertices=160,radius=.62,depth=.02,location=(0,0,-.0105)); disc=bpy.context.object; disc.data.materials.append(M['vloer'])
def area(loc,size,at=(0,0,1)):
    l=bpy.data.lights.new('l','AREA'); l.size=size; o=bpy.data.objects.new('l',l); bpy.context.collection.objects.link(o); o.location=loc; o.rotation_euler=(Vector(at)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); return l
cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); bpy.context.collection.objects.link(co); sc=bpy.context.scene; sc.camera=co
key=area((2.7,-1.5,3.0),1.0); rim=area((-1.6,2.4,2.6),1.4)
w=sc.world or bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True
sc.render.engine='CYCLES'; sc.cycles.samples=24; sc.cycles.use_denoising=True; sc.cycles.device='CPU'
sc.render.resolution_x,sc.render.resolution_y=W,H; sc.render.film_transparent=True; sc.view_settings.view_transform='Standard'; sc.render.image_settings.file_format='PNG'
V={'voor':(28,6,1.0),'achter':(152,8,1.0),'zij':(90,5,1.0),'recht':(0,4,1.0),'gezicht':(28,4,.22),'hand':(60,5,.24),'pijp':(28,20,.34)}
for v in views:
    yaw,pit,z=V[v]; yaw,pit=math.radians(yaw),math.radians(pit); at=Vector((0,0,.86)); 
    if v=='gezicht': at=Vector((0,-.05,1.52))
    if v=='pijp': at=(rig.matrix_world@rig.pose.bones['thigh_l'].head+rig.matrix_world@rig.pose.bones['thigh_l'].tail)/2
    if v=='hand': at=rig.matrix_world@rig.pose.bones['hand_l'].tail
    d=Vector((math.sin(yaw)*math.cos(pit),-math.cos(yaw)*math.cos(pit),math.sin(pit))); cam.angle=math.radians(22); co.location=at+d*5.2*z; co.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
    for th in themes:
        T=TH[th]; link(M['lijf'],srgb(T['body']),.62,srgb(T['mus'])); link(M['stof'],srgb(T['cloth']),.85,srgb(T['mus'])); link(M['schoen'],srgb(T['shoe']),.6); link(M['vloer'],srgb(T['disc']),1); link(M['zool'],srgb(T['sole']),.7)
        key.energy=T['key']; rim.energy=T['rim']; bgn=w.node_tree.nodes['Background']; bgn.inputs[0].default_value=(.8,.87,1,1); bgn.inputs[1].default_value=T['fill']
        sc.render.filepath=os.path.join(out,f'{v}-{th}.png'); bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out,'figuur.blend'))
