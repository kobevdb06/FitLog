# Eerste kijk: volwassen, sportieve, neutrale figuur uit MPFB, met short, in egale klei.
import bpy, sys, math, os
from mathutils import Vector
out=sys.argv[sys.argv.index('--')+1]
from bl_ext.user_default.mpfb.services.humanservice import HumanService
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
m={"gender":.9,"age":.5,"muscle":1.0,"weight":.42,"proportions":.85,"height":.5,"cupsize":.5,"firmness":.5,"race":{"asian":.33,"caucasian":.33,"african":.33}}
h=HumanService.create_human(macro_detail_dict=m, scale=0.1)
from bl_ext.user_default.mpfb.services.targetservice import TargetService
from bl_ext.user_default.mpfb.services.locationservice import LocationService
T=LocationService.get_mpfb_data('targets')
W={'torso/torso-muscle-pectoral-incr':1,'torso/torso-muscle-dorsi-incr':1,'torso/torso-vshape-incr':.55,'stomach/stomach-tone-incr':1,'buttocks/buttocks-volume-incr':.4}
for k,v in {'arms/%s-upperarm-shoulder-muscle-incr':.7,'arms/%s-upperarm-muscle-incr':1,'arms/%s-lowerarm-muscle-incr':.95,'legs/%s-upperleg-muscle-incr':1,'legs/%s-lowerleg-muscle-incr':.9}.items():
    for x in 'lr': W[k%x]=v
for k,v in W.items(): TargetService.load_target(h,os.path.join(T,k+'.target.gz'),weight=v)
rig=HumanService.add_builtin_rig(h,"game_engine")
print('HOOGTE',max((h.matrix_world@v.co).z for v in h.data.vertices),'PUNTEN',len(h.data.vertices),'GROEPEN',[g.name for g in h.vertex_groups if not g.name.startswith('joint')])
for b in rig.data.bones: print('BOT',b.name,[round(x,3) for x in b.head_local],[round(x,3) for x in b.tail_local])
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out,'basis.blend'))
