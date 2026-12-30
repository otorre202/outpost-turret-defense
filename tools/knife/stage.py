import bpy,numpy as np,sys
from mathutils import Matrix
from rig import *
S=1/280
B=np.array([[1,0,0,0],[0,0,-1,0],[0,1,0,0],[0,0,0,1]],float) # studs, Roblox -> Blender
COL={'A':{'plate':(.42,.45,.5),'steel':(.5,.5,.52),'olive':(.12,.13,.07),'cloth':(.24,.26,.3),'dark':(.03,.03,.035),'slate':(.09,.1,.12),'glow':(0,.8,1),'visor':(1,.35,.02),'boot':(.06,.05,.045),'canvas':(.2,.19,.13),'amber':(1,.4,0)},
     'B':{'plate':(.16,.14,.14),'steel':(.3,.3,.32),'dark':(.02,.02,.022),'glow':(1,.03,.01)}}
def mat(who,n):
    k=who+n; m=bpy.data.materials.get(k)
    if not m:
        m=bpy.data.materials.new(k); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; c=COL[who].get(n,(.2,.18,.18) if who=='B' else (.3,.3,.3))
        b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=.5; b.inputs['Metallic'].default_value=.3 if n in('steel','plate') else 0; m.diffuse_color=(*c,1)
        if n in('glow','visor','amber'): b.inputs['Emission Color'].default_value=(*c,1); b.inputs['Emission Strength'].default_value=2.5
    return m
def load(who,path,prefix):
    with bpy.data.libraries.load(path) as (a,b): b.objects=[n for n in a.objects]
    groups={}
    for o in b.objects:
        if o is None or o.type!='MESH': continue
        n=o.name.split('|')
        if prefix:
            if n[0]!=prefix or len(n)<3: continue
            n=n[1:]
        if len(n)<2: continue
        groups.setdefault(n[0].replace('Glow_',''),[]).append(o)
    bpy.context.view_layer.update()
    out={}
    def mesh(limb,objs,mir):
        V=[];F=[];M=[];mats=[]
        for o in objs:
            mw=np.array(o.matrix_basis); me=o.data; off=len(V)
            if o.modifiers:
                bpy.context.scene.collection.objects.link(o); dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); bpy.context.scene.collection.objects.unlink(o)
            co=np.array([v.co for v in me.vertices]); co=(mw[:3,:3]@co.T).T+mw[:3,3]
            if mir: co[:,0]*=-1
            V+=[tuple(c*S) for c in co]
            for p in me.polygons:
                f=[off+i for i in p.vertices]; F.append(f[::-1] if mir else f)
                nm=me.materials[p.material_index].name.split('.')[0] if me.materials else 'plate'
                if nm not in mats: mats.append(nm)
                M.append(mats.index(nm))
        m=bpy.data.meshes.new(who+limb); m.from_pydata(V,[],F); m.polygons.foreach_set('material_index',M)
        for n in mats: m.materials.append(mat(who,n))
        return m
    for limb,objs in list(groups.items()):
        out[limb]=mesh(limb,objs,False)
        if limb.startswith('Right') and limb.replace('Right','Left') not in groups: out[limb.replace('Right','Left')]=mesh(limb.replace('Right','Left'),objs,True)
    res={}
    for limb,m in out.items():
        base=REST.get(limb)
        if base is not None: m.transform(Matrix((B@inv(base)@np.linalg.inv(B)).tolist()))
        o=bpy.data.objects.new(who+'_'+limb,m); o.rotation_mode='QUATERNION'; bpy.context.scene.collection.objects.link(o); res[limb]=o
    return res
def put(o,m,frame=None):
    M=Matrix((B@m@np.linalg.inv(B)).tolist()); o.matrix_world=M
    if frame is not None:
        o.keyframe_insert('location',frame=frame); o.keyframe_insert('rotation_quaternion',frame=frame)
def scene(res=(480,300)):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
    A=load('A','/mnt/user-data/outputs/TidelineSoldier/Tideline_Soldier_v01_low.blend','S'); R=load('B','/mnt/user-data/outputs/trooper/trooper.blend',None)
    # knife from its pieces: blade along +Y of its own frame, handle at the origin
    def box(n,s,c,col,em=0):
        me=bpy.data.meshes.new(n); x,y,z=[v/2 for v in s]; vs=[(a*x+c[0],b*y+c[1],d*z+c[2]) for a in(-1,1) for b in(-1,1) for d in(-1,1)]
        me.from_pydata([tuple((B[:3,:3]@np.array(v))) for v in vs],[],[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]); m=bpy.data.materials.new(n); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*col,1); m.diffuse_color=(*col,1)
        if em: b.inputs['Emission Color'].default_value=(*col,1); b.inputs['Emission Strength'].default_value=em
        me.materials.append(m); o=bpy.data.objects.new(n,me); o.rotation_mode='QUATERNION'; sc.collection.objects.link(o); return o
    K=[box('kh',(.15,.55,.2),(0,0,0),(.05,.05,.05)),box('kb',(.1,1.25,.24),(0,.85,0),(.5,.5,.55)),box('ke',(.11,1.1,.06),(0,.85,-.13),(0,.9,1),4)]
    bpy.ops.mesh.primitive_plane_add(size=60); fl=bpy.context.object; m=bpy.data.materials.new('f'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.16,.13,.1,1); m.diffuse_color=(.3,.26,.22,1); fl.data.materials.append(m)
    cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); co.rotation_mode='QUATERNION'; sc.collection.objects.link(co); sc.camera=co; cam.sensor_fit='VERTICAL'
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.42,.4,.38,1); w.node_tree.nodes['Background'].inputs[1].default_value=.7
    for e,rot,c in((3.5,(.9,.2,.7),(1,.86,.7)),(1.2,(1.0,-.3,-2.2),(.7,.85,1))):
        l=bpy.data.lights.new('s','SUN'); l.energy=e; l.color=c; l.angle=.1; lo=bpy.data.objects.new('s',l); lo.rotation_euler=rot; sc.collection.objects.link(lo)
    sc.render.resolution_x,sc.render.resolution_y=res; sc.render.fps=30; sc.view_settings.view_transform='Standard'
    return sc,A,R,K,co
def look(co,eye,at,fov=70,roll=0):
    import mathutils
    e=B[:3,:3]@np.array(eye,float); a=B[:3,:3]@np.array(at,float); d=mathutils.Vector(a-e); q=d.to_track_quat('-Z','Y'); 
    if roll: q=q@mathutils.Quaternion((0,0,1),np.radians(roll))
    co.matrix_world=mathutils.Matrix.Translation(e)@q.to_matrix().to_4x4(); co.data.angle=np.radians(fov) if False else co.data.angle; co.data.sensor_height=24; co.data.lens=12/np.tan(np.radians(fov/2))
