# Tideline first-person arms from the approved Tideline_MG_v16.blend. Run beside that file with Blender's bpy module,
# in order: arms.py (low meshes, finger bones), bake.py 1024, sheet.py (maps), export.py (FBX and TidelineMotion.luau).
import bpy, numpy as np, math, json, base64, struct, os, sys
from mathutils import Matrix, Vector
S=.75/28 # cm -> studs at the size of the uploaded gun
OUT='out/'; os.makedirs(OUT,exist_ok=True)
bpy.ops.wm.open_mainfile(filepath='Tideline_MG_v16.blend')
s=bpy.context.scene; O=bpy.data.objects
ARMS={'Left':('LEFT | wrist','Left | forearm swing'),'Right':('RIGHT | wrist','Right | forearm swing')}
SEG=4
s.frame_set(0)
for o in O:
    for m in o.modifiers:
        if m.type=='BEVEL' and not o.name.startswith(('Gauntlet','Metacarpal','Support knuckle','Knuckle plate')): m.segments=1
parts={}
for side,(w,f) in ARMS.items():
    parts[side]=[o for o in O if o.type=='MESH' and not o.hide_render and o.parent and o.parent.name in(w,f) and not o.name.startswith('Liner stitching')]
# --- motion: hand and forearm in camera space, fingers as rigid segments against frame 0
liners=[o for v in parts.values() for o in v if o.name.endswith('liner')]
FR=175; cam={}; rings={o.name:[] for o in liners}; wt={o.name:[] for o in liners}
body=[]; drum=[]
hands={k:[] for k in ARMS}; fores={k:[] for k in ARMS}
for f in range(FR):
    s.frame_set(f); c=s.camera.matrix_world.inverted()
    for k,(w,fo) in ARMS.items():
        hands[k].append(c@O[w].matrix_world); fores[k].append(O[w].matrix_world.inverted()@O[fo].matrix_world)
    body.append(c@O['MG | shoulders'].matrix_world); drum.append(c@O['MAG | slide down' if f>=101 else 'Spent drum'].matrix_world)
    for o in liners: wt[o.name].append([q.value for q in o.data.shape_keys.key_blocks])
s.frame_set(0)
def kab(A,B,w):
    w=w/w.sum(); ca,cb=w@A,w@B; U,_,Vt=np.linalg.svd(((A-ca)*w[:,None]).T@(B-cb)); d=np.sign(np.linalg.det(Vt.T@U.T)); R=Vt.T@np.diag([1,1,d])@U.T
    M=np.eye(4); M[:3,:3]=R; M[:3,3]=cb-R@ca; return M
fing={}
for o in liners:
    inv=np.array(O[o.parent.name].matrix_world.inverted()@o.matrix_world)
    kb=o.data.shape_keys.key_blocks; base=np.array([v.co for v in kb[0].data]); ds=np.array([[v.co for v in q.data] for q in kb])-base
    W=np.array(wt[o.name]); W[:,0]=0
    P=(base+np.einsum('fk,kvc->fvc',W,ds))@inv[:3,:3].T+inv[:3,3]
    if np.linalg.norm(P-P[0],axis=2).max()<.02: continue
    fing[o.name]=P
def weights(cuts): # ring weights: rigid inside a segment, blended over the knuckle
    x=np.arange(22.); W=np.zeros((22,SEG)); e=[-9,*cuts,99]
    up=lambda c:np.clip((x-c)/1.6+.5,0,1)
    r=[np.ones(22)]+[up(c) for c in cuts]+[np.zeros(22)]
    for i in range(SEG): W[:,i]=r[i]-r[i+1]
    return W
import itertools
skin={}
for n,P in fing.items():
    best=None
    for cuts in itertools.combinations(range(3,20),SEG-1):
        if min(np.diff(cuts))<3: continue
        W=np.repeat(weights(cuts),16,0); e=0
        for f in (72,81,90,112,132,139,147):
            if n.startswith('R'): f=max(range(FR),key=lambda q:np.linalg.norm(P[q]-P[0]))
            M=[kab(P[0],P[f],W[:,i]+1e-9) for i in range(SEG)]
            q=sum(W[:,i,None]*(P[0]@M[i][:3,:3].T+M[i][:3,3]) for i in range(SEG)); e=max(e,np.sqrt(((q-P[f])**2).sum(1).mean()))
        if best is None or e<best[0]: best=(e,cuts)
    cuts=best[1]; W=np.repeat(weights(cuts),16,0); Ms=[]; err=[]; tip=[]
    for f in range(FR):
        M=[kab(P[0],P[f],W[:,i]+1e-9) for i in range(SEG)]; Ms.append(M)
        q=sum(W[:,i,None]*(P[0]@M[i][:3,:3].T+M[i][:3,3]) for i in range(SEG)); d=np.linalg.norm(q-P[f],axis=1); err.append(d.max()); tip.append(np.median(d))
    skin[n]=(W,Ms); print(n,cuts,'max err cm %.2f (frame %d), median at worst %.2f, at grip/catch/seat %s'%(max(err),np.argmax(err),max(tip),[round(err[i],2) for i in(0,81,85,119,124,155)]))
# --- low meshes, frame 0, each object keeps its own copy for the bake
dg=bpy.context.evaluated_depsgraph_get(); low=[]
for side,obs in parts.items():
    for o in obs:
        me=bpy.data.meshes.new_from_object(o.evaluated_get(dg),preserve_all_data_layers=False,depsgraph=dg)
        n=bpy.data.objects.new('LOW '+o.name,me); s.collection.objects.link(n); n.matrix_world=o.matrix_world
        glow='Ion glass' in [m.name for m in me.materials if m]
        low.append((side,o,n,glow))
bpy.context.view_layer.update()
import pickle
pickle.dump(dict(skin=skin,fores={k:[np.array(m) for m in v] for k,v in fores.items()},hands={k:[np.array(m) for m in v] for k,v in hands.items()},body=[np.array(m) for m in body],drum=[np.array(m) for m in drum]),open('motion.pkl','wb'))
# --- faces that no direction can see from outside their own rigid group are dropped (tube ends inside the next cuff)
from mathutils.bvhtree import BVHTree
import bmesh
rng=np.random.default_rng(1); D=rng.normal(size=(160,3)); D/=np.linalg.norm(D,axis=1)[:,None]; D=[Vector(d) for d in D]
cut=0
for side in ARMS:
    for fore in (True,False):
        grp=[n for sd,o,n,g in low if sd==side and o.parent.name.endswith('swing')==fore and not o.name.endswith('liner')]
        V=[];F=[]
        for n in grp:
            k=len(V); V+=[n.matrix_world@v.co for v in n.data.vertices]; F+=[[i+k for i in p.vertices] for p in n.data.polygons]
        T=BVHTree.FromPolygons(V,F)
        for n in grp:
            m=n.matrix_world; q=m.to_3x3(); kill=[]
            for p in n.data.polygons:
                N=(q@p.normal).normalized(); c=m@p.center; pts=[c]+[c.lerp(m@n.data.vertices[i].co,.8) for i in p.vertices]
                if not any(d.dot(N)>.03 and T.ray_cast(x+N*.004,d,60)[0] is None for x in pts for d in D): kill.append(p.index)
            if kill:
                bm=bmesh.new(); bm.from_mesh(n.data); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[bm.faces[i] for i in kill],context='FACES'); bm.to_mesh(n.data); bm.free(); cut+=len(kill)
print('hidden faces dropped',cut)
gone=[l for l in low if not len(l[2].data.polygons)]; low=[l for l in low if len(l[2].data.polygons)]
for l in gone: bpy.data.objects.remove(l[2])
for sd,o,n,g in low:
    me=n.data
    if me.attributes.get('custom_normal'): me.attributes.remove(me.attributes['custom_normal'])
    for p in me.polygons: p.use_smooth=True
    me.set_sharp_from_angle(angle=math.radians(38))
    at=me.attributes.new('oc','FLOAT_VECTOR','POINT'); at.data.foreach_set('vector',np.array([v.co for v in me.vertices]).ravel())
# one shared layout: pack every object together
for l in low:
    while l[2].data.uv_layers: l[2].data.uv_layers.remove(l[2].data.uv_layers[0])
    l[2].data.uv_layers.new(name='UVMap')
for o in bpy.context.view_layer.objects: o.select_set(False)
for side,o,n,g in low:
    if not g: n.select_set(True); bpy.context.view_layer.objects.active=n
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(62),island_margin=0.0,area_weight=0,scale_to_bounds=False)
bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale()
bpy.ops.uv.pack_islands(margin=.004,rotate=True,shape_method='CONCAVE')
bpy.ops.object.mode_set(mode='OBJECT')
tris={}
for side,o,n,g in low: n.data.calc_loop_triangles(); tris[side]=tris.get(side,0)+len(n.data.loop_triangles)
print('tris',tris)
for side,o,n,g in low: n['side']=side; n['src']=o.name; n['glow']=g; n['fore']=o.parent.name.endswith('swing')
bpy.ops.wm.save_as_mainfile(filepath='arms_low.blend')
