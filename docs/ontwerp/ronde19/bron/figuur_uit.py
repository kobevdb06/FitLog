# Haalt de FitLog-figuur uit Blender als klein bestand: driehoekjes, botten, spieren, schaduw in de plooien.
#   blender -b --python figuur_uit.py -- <uitvoermap>
import os,sys,json,struct
D=os.path.dirname(os.path.abspath(__file__)); UIT=sys.argv[sys.argv.index('--')+1]
sys.argv=[sys.argv[0],'--',UIT,'voor','donker','10x10']
bron=os.path.join(D,'figuur.py'); bron=bron if os.path.exists(bron) else os.path.join(D,'f2.py')
exec(compile(open(bron,encoding='utf-8').read().split("ACT={'quad")[0],bron,'exec'))
from mathutils.bvhtree import BVHTree
SP=['quadriceps','bil','hamstrings','kuit','onderrug','borst','triceps','schouders','biceps','onderarmen','lats','bovenrug','trapezius','buik','adductoren','abductoren']
def meer(p,n):
    o=spier(p,n); s='l' if p.x>=0 else 'r'; sx=1 if s=='l' else -1; x=p.x*sx
    A,B=J['upperarm_'+s]; t,r=ang(p,A,B); E2=J['lowerarm_'+s][1]; ax=(B-A).normalized()
    # voorkant van de bovenarm = de kant waar de onderarm heen buigt
    b=(E2-B)-ax*((E2-B).dot(ax)); b.normalize(); c=ax.cross(b); f=math.degrees(math.atan2(r.dot(c),r.dot(b)))
    if x>.13 and p.z>1.1 and r.length<.11:
        o['triceps']=ss(88,118,abs(f))*ss(.16,.32,t)*(1-ss(.84,.97,t))
        o['biceps']=(1-ss(62,92,abs(f)))*ss(.30,.46,t)*(1-ss(.86,.98,t))
        # de schouder ligt als een kap over de voor-, buiten- en achterkant; alleen de oksel blijft vrij
        bu=Vector((sx,0,.9)); bu-=ax*bu.dot(ax); g=math.degrees(r.angle(bu)) if r.length>1e-6 else 0
        o['schouders']=(1-ss(84,118,g))*ss(-.18,-.02,t)*(1-ss(.30,.46,t+.10*ss(100,150,abs(f))))*ss(.165,.19,x)
    u=(x-.088)/.088; w=(p.z-(1.283+.22*max(0,x-.10)))/(.082-.018*max(0,u)); rr=math.hypot(u,w)
    if p.y<-.015: o['borst']=(1-ss(.70,1.15,rr))*ss(.006,.016,x)*ss(.0,.35,-n.y)
    C,E=J['lowerarm_'+s]; t3,r3=ang(p,C,E)
    if x>.30 and r3.length<.09 and t3>-.1: o['onderarmen']=ss(.0,.10,t3)*(1-ss(.62,.80,t3))
    # de rug: monnikskap boven, daaronder de bovenrug, en de brede rugspier als een vleugel naar de flank
    z=p.z; ach=ss(.05,.45,n.y)
    if p.y>-.035 and x<.24: o['trapezius']=max(ach,ss(.35,.7,n.z))*ss(1.352,1.378,z)*(1-ss(1.475,1.51,z))*(1-ss(.0,.03,x-(.165-.75*max(0,z-1.41))))*ss(.0,.008,x)
    if x<.2: o['bovenrug']=ach*ss(1.205,1.235,z)*(1-ss(1.325,1.350,z))*ss(.010,.020,x)*(1-ss(.115,.145,x))
    if .9<z<1.36 and x<.24 and p.y>-.045: o['lats']=max(ach,ss(.45,.8,n.x*sx))*ss(.0,.045,z-(1.055+.35*max(0,.075-x)))*(1-ss(.0,.03,z-(1.175+.85*max(0,x-.05))))*ss(.022,.045,x)
    if p.y<-.02 and x<.12: o['buik']=ss(.995,1.02,z)*(1-ss(1.185,1.208,z))*ss(.2,.55,-n.y)*(1-ss(.058,.072,x))*ss(.001,.007,x)
    A,_=J['thigh_'+s]; K,_=J['calf_'+s]; t,r=ang(p,A,K); f=math.degrees(math.atan2(r.x*sx,-r.y))
    if x<.33 and -.12<t<1.02 and z<1.0:
        o['adductoren']=ss(-150,-128,f)*(1-ss(-62,-44,f))*ss(.03,.12,t)*(1-ss(.46,.62,t))
        o['abductoren']=ss(52,70,f)*(1-ss(112,135,f))*ss(-.13,-.06,t)*(1-ss(.13,.24,t))
    return o
def af(o,niv,ratio):
    if niv: m=o.modifiers.new('sub','SUBSURF'); m.levels=m.render_levels=niv
    if o is lijf or not niv: pass
    if ratio<1: m=o.modifiers.new('dec','DECIMATE'); m.ratio=ratio; m.use_symmetry=(o is lijf); m.symmetry_axis='X'
    dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg); o.modifiers.clear(); o.data=me
af(short,1,1); af(schoen,0,.22)
af(lijf,1,1)
# buikspieren: drie rijen blokken met een groef in het midden en aan de zijkant
def buik(b):
    b.normal_update(); G=lambda x,s: math.exp(-(x/s)**2); P=[]
    for v in b.verts:
        x=abs(v.co.x); z=v.co.z
        if v.co.y>-.02 or x>.12 or not .99<z<1.21: P.append(0); continue
        rand=ss(.99,1.03,z)*(1-ss(1.165,1.205,z))*ss(.25,.6,-v.normal.y); d=-.0036*G(x,.007)-.0030*G(x-.066,.010)
        blok=(1-ss(.050,.066,x))*ss(.004,.016,x); d+=blok*(.0022-.0050*sum(G(z-k+.10*(x-.03),.0065) for k in (1.055,1.103,1.150)))
        P.append(d*rand)
    N=[v.normal.copy() for v in b.verts]
    for v,n,d in zip(b.verts,N,P): v.co+=n*d
edit(lijf,buik)
edit(lijf,lambda b: bmesh.ops.delete(b,geom=[f for f in b.faces if all(ZB+.075<v.co.z<ZT-.010 and abs(v.co.x)<.30 for v in f.verts)],context='FACES'))
af(lijf,0,.62); af(haar,0,.85)
# plooien: hoeveel licht een punt van opzij krijgt, over 9 cm
obj=[lijf,oog,short,schoen,haar]; VV=[];TT=[]
for o in obj:
    k=len(VV); VV+=[v.co.copy() for v in o.data.vertices]; o.data.calc_loop_triangles(); TT+=[[k+i for i in t.vertices] for t in o.data.loop_triangles]
bvh=BVHTree.FromPolygons(VV,TT); rng=np.random.default_rng(3); U=rng.normal(size=(72,3)); U/=np.linalg.norm(U,axis=1)[:,None]; U=[Vector(u) for u in U]
def ao(p,n):
    h=0;c=0
    for u in U:
        d=u.dot(n)
        if d<.05: continue
        c+=d; q=bvh.ray_cast(p+n*.0025,u,.09)
        if q[0] is not None: h+=d*(1-q[3]/.09)
    return 1-h/max(c,1e-6)
bot=[b.name for b in rig.data.bones if b.name!='Root']; bot+=['schouder_l','schouder_r','polsdraai_l','polsdraai_r']; bi={n:i for i,n in enumerate(bot)}
# de draaiing van een arm wordt over zijn lengte verdeeld, anders wringt de huid
def verdeel(g,p):
    o=[]
    for b,w in g:
        if b.startswith('upperarm'): t=ang(p,*J[b])[0]; k=1-ss(.05,.85,t); o+=[(b,w*(1-k)),('schouder'+b[-2:],w*k)]
        elif b.startswith('lowerarm'): t=ang(p,*J[b])[0]; k=ss(.12,.92,t); o+=[(b,w*(1-k)),('polsdraai'+b[-2:],w*k)]
        else: o.append((b,w))
    return sorted([x for x in o if x[1]>.002],key=lambda x:-x[1])[:4]
V=[];I=[];tel={}
for mi,o in enumerate(obj):
    me=o.data; n=len(me.vertices); W=np.zeros((n,len(SP)))
    if o in (lijf,short):
        for i,v in enumerate(me.vertices):
            for k,w in meer(v.co,v.normal).items(): W[i,SP.index(k)]=w
        e=np.empty(len(me.edges)*2,int); me.edges.foreach_get('vertices',e); e=e.reshape(-1,2); d=np.maximum(np.bincount(e.ravel(),minlength=n),1)[:,None]
        for _ in range(3):
            q=np.zeros_like(W); np.add.at(q,e[:,0],W[e[:,1]]); np.add.at(q,e[:,1],W[e[:,0]]); W=.5*W+.5*q/d
    A=np.array([ao(v.co,v.normal) for v in me.vertices]); base=len(V); gn={g.index:g.name for g in o.vertex_groups}
    for i,v in enumerate(me.vertices):
        g=[('head',1.)] if o in (oog,haar) else sorted([(gn[x.group],x.weight) for x in v.groups if gn[x.group] in bi and x.weight>.002],key=lambda x:-x[1])[:4]
        g=verdeel(g,v.co)
        assert g,(o.name,i,tuple(v.co)); s=sum(x[1] for x in g); g=[(bi[a],round(b/s*255)) for a,b in g]; g+=[(0,0)]*(4-len(g))
        g[0]=(g[0][0],g[0][1]+255-sum(x[1] for x in g)); m=np.argsort(-W[i])[:2]
        no=v.normal; mat={0:0,1:0,2:1,3:2,4:7}[mi]
        if mi==3 and v.co.z<.018: mat=3
        V.append(struct.pack('<3h2x3bx4B4B4B2B2x',*[round(c*16000) for c in (v.co.x,v.co.z,-v.co.y)],*[round(c*127) for c in (no.x,no.z,-no.y)],*[x[0] for x in g],*[x[1] for x in g],m[0],m[1],round(255*min(1,W[i][m[0]])),round(255*min(1,W[i][m[1]])),round(255*A[i]),mat))
    me.calc_loop_triangles(); tr=[base+j for t in me.loop_triangles for j in t.vertices]; I+=tr; tel[o.name]=len(tr)//3
vb=b''.join(V); assert len(V)<65536; ib=struct.pack('<%dH'%len(I),*I); open(os.path.join(UIT,'figuur.bin'),'wb').write(vb+ib)
cv=lambda c:[round(c.x,5),round(c.z,5),round(-c.y,5)]
# waar rug, borst en billen precies zitten: nodig om de stang en de bank te laten raken
P=np.array([cv(v) for v in VV]); f=lambda c:P[c]
m=dict(rug=float(f((abs(P[:,0])<.13)&(P[:,1]>1.20)&(P[:,1]<1.36))[:,2].min()),bil=float(f((abs(P[:,0])<.15)&(P[:,1]>.80)&(P[:,1]<.95))[:,2].min()),hoofd=float(f(P[:,1]>1.52)[:,2].min()),
 nek=[[y/100,float(f((abs(P[:,0])<.12)&(abs(P[:,1]-y/100)<.006))[:,2].min())] for y in range(134,148,2)],borst=[[y/100,float(f((abs(P[:,0])<.12)&(abs(P[:,1]-y/100)<.008))[:,2].max())] for y in range(116,136,2)])
json.dump(dict(punten=len(V),stap=len(V[0]),index=len(I),spieren=SP,bot=bot,rust={**{a+x:[cv(e) for e in J[c+x]] for a,c in(('schouder','upperarm'),('polsdraai','lowerarm')) for x in('_l','_r')},**{b.name:[cv(b.head_local),cv(b.tail_local)] for b in rig.data.bones if b.name!='Root'}},ouder={**{a+x:c+x for a,c in(('schouder','clavicle'),('polsdraai','lowerarm')) for x in('_l','_r')},**{b.name:(b.parent.name if b.parent and b.parent.name!='Root' else None) for b in rig.data.bones if b.name!='Root'}},maten=m),open(os.path.join(UIT,'figuur.json'),'w'))
print('UIT',tel,'driehoekjes',len(I)//3,'punten',len(V),'bytes',len(vb)+len(ib),m)
