import bpy, bmesh, numpy as np, pickle, math, struct, base64, re, json
from mathutils import Matrix, Vector, Quaternion
S=.75/28; OUT='out/'
bpy.ops.wm.open_mainfile(filepath='arms_low.blend'); M=pickle.load(open('motion.pkl','rb')); s=bpy.context.scene
s.unit_settings.system='METRIC'; s.unit_settings.scale_length=1
O=bpy.data.objects; W={'Left':'LEFT | wrist','Right':'RIGHT | wrist'}
unit=lambda m:Matrix(m).normalized() if False else Matrix(m)
def rigid(m):
    q=Matrix(m).to_quaternion().normalized(); return q.to_matrix().to_4x4(), Matrix(m).translation.copy()
SEG=len(next(iter(M['skin'].values()))[1][0])
short=lambda n:n.split('|')[0].strip().split(' ')[1] # L Index | seamless liner -> Index
arm={}; info={}; mat=bpy.data.materials.new('TidelineArms'); glowm=bpy.data.materials.new('TidelineGlow')
lows={q:[o for o in O if o.name.startswith('LOW ') and o['side']==q] for q in W}; exp=[]
A=bpy.data.armatures.new('TidelineRig'); ao=bpy.data.objects.new('TidelineRig',A); s.collection.objects.link(ao)
for side in W:
    k=side[0]; H0=Matrix(M['hands'][side][0]); R0,h0=rigid(H0); inv=O[W[side]].matrix_world.inverted()
    # mesh space = camera axes, wrist at the origin, studs; stored (x,-z,y) because the exporter turns Z up into Y up
    toM=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))@Matrix.Scale(S,4)@R0@inv
    for x in bpy.context.view_layer.objects: x.select_set(False)
    ao.select_set(True); bpy.context.view_layer.objects.active=ao
    bpy.ops.object.mode_set(mode='EDIT')
    def bone(n,at,parent=None):
        b=A.edit_bones.new(n); b.head=at; b.tail=at+Vector((0,.05,0)); b.parent=parent; return b
    base=A.edit_bones.get('Root') or bone('Root',Vector((0,0,0)))
    root=bone(k+'Hand',Vector((0,0,0)),base)
    fk='Left | forearm swing' if side=='Left' else 'Right | forearm swing'
    bone(k+'Fore',(toM@O[fk].matrix_world).translation,root)
    mine=lows[side]
    # the game's view is wider than the Blender camera: run each sleeve's open end 22 cm further back, out of frame
    for o in mine:
        if o['src'].startswith('Cuff') and max(o.dimensions)>25:
            bm=bmesh.new(); bm.from_mesh(o.data); uv=bm.loops.layers.uv.active; z=lambda v:v.co.z
            back=O[fk].matrix_world.inverted()@o.matrix_world; far=max((back@v.co).length for v in bm.verts)
            rim=[e for e in bm.edges if all((back@v.co).length>far-3.5 for v in e.verts)]; dirn=(back.inverted().to_3x3()@back.translation.normalized())
            ends={v for e in rim for v in e.verts}; cap=[f for f in bm.faces if all(v in ends for v in f.verts)]
            loop=[e for e in rim if sum(f not in cap for f in e.link_faces)==1 and (len(e.link_faces)==1 or any(f in cap for f in e.link_faces))]
            src={}
            for e in loop:
                f=next(f for f in e.link_faces if f not in cap)
                for l in f.loops:
                    if l.vert in e.verts:
                        n=next(x for x in (l.link_loop_next,l.link_loop_prev) if x.vert not in e.verts); src[(e,l.vert)]=(l[uv].uv.copy(),l[uv].uv.lerp(n[uv].uv,.71),f)
            new={v:bm.verts.new(v.co+dirn*22) for v in {v for e in loop for v in e.verts}}
            for e in loop:
                a,b=e.verts; f=src[(e,a)][2]; order=[l.vert for l in f.loops]; i=order.index(a); fwd=order[(i+1)%len(order)]==b
                vs=[b,a,new[a],new[b]] if fwd else [a,b,new[b],new[a]]
                q=bm.faces.new(vs); q.smooth=True; back_of={new[a]:a,new[b]:b}
                for l in q.loops: l[uv].uv=src[(e,l.vert)][0] if l.vert in(a,b) else src[(e,back_of[l.vert])][1]
            bmesh.ops.delete(bm,geom=cap,context='FACES_ONLY'); bm.to_mesh(o.data); bm.free(); print('sleeve',o['src'],len(loop),'sides, cap faces dropped',len(cap))
    for o in mine:
        if o['src'] in M['skin']:
            w=M['skin'][o['src']][0]; P=np.array([(toM@o.matrix_world@v.co)[:] for v in o.data.vertices])
            for i in range(SEG): bone(k+short(o['src'])+str(i),Vector((w[:,i]@P)/w[:,i].sum()),root)
    bpy.ops.object.mode_set(mode='OBJECT')
    two=[(q,[o for o in mine if bool(o['glow'])==q]) for q in (False,True)]
    for glow,g in two:
        for o in g:
            nm=k+('Fore' if o['fore'] else 'Hand')
            if o['src'] in M['skin']:
                w=M['skin'][o['src']][0]
                assert len(o.data.vertices)==len(w)
                for i in range(SEG):
                    vg=o.vertex_groups.new(name=k+short(o['src'])+str(i))
                    for v in range(len(w)):
                        if w[v,i]>.001: vg.add([v],float(w[v,i]),'REPLACE')
            elif not glow: o.vertex_groups.new(name=nm).add(list(range(len(o.data.vertices))),1,'REPLACE')
            me=o.data; me.transform(toM@o.matrix_world); o.parent=None; o.matrix_world=Matrix()
            me.materials.clear(); me.materials.append(glowm if glow else mat); me.polygons.foreach_set('material_index',[0]*len(me.polygons))
            if me.attributes.get('oc'): me.attributes.remove(me.attributes['oc'])
        for x in bpy.context.view_layer.objects: x.select_set(False)
        for o in g: o.select_set(True)
        bpy.context.view_layer.objects.active=g[0]
        if len(g)>1: bpy.ops.object.join()
        j=bpy.context.view_layer.objects.active; j.name=j.data.name=('Glow_' if glow else 'Arm_')+side; j.data.update()
        if not glow:
            j.parent=ao; m=j.modifiers.new('Rig','ARMATURE'); m.object=ao
        V=np.array([v.co[:] for v in j.data.vertices]); V=np.stack([V[:,0],V[:,2],-V[:,1]],1); lo,hi=V.min(0),V.max(0)
        j.data.calc_loop_triangles(); info[j.name]=dict(centre=((lo+hi)/2).round(5).tolist(),size=(hi-lo).round(4).tolist(),tris=len(j.data.loop_triangles)); exp.append(j.name); print(j.name,info[j.name])
exp.append(ao.name)
for x in bpy.context.view_layer.objects: x.select_set(x.name in exp)
bpy.ops.export_scene.fbx(filepath=OUT+'TidelineArms.fbx',use_selection=True,object_types={'MESH','ARMATURE'},global_scale=1,apply_unit_scale=True,apply_scale_options='FBX_SCALE_UNITS',axis_forward='-Z',axis_up='Y',mesh_smooth_type='FACE',use_triangles=True,add_leaf_bones=False,use_armature_deform_only=False,bake_anim=False,path_mode='STRIP',primary_bone_axis='Y',secondary_bone_axis='X')
# --- motion tables: camera space, studs, 50 frames a second
def pack(ms):
    b=bytearray(); prev=None
    for m in ms:
        q=m.to_quaternion().normalized()
        if prev and prev.dot(q)<0: q=-q
        prev=q; p=m.translation; assert max(abs(x) for x in p)<4.09
        b+=struct.pack('<hhhhhhh',*[round(x*8000) for x in p],*[round(x*32767) for x in (q.x,q.y,q.z,q.w)])
    return base64.b64encode(b).decode()
def cf(R,t): m=R.copy(); m.translation=t; return m
T={}
centre=Vector((41.0365,0.0008,-6.5079)) # middle of the gun body the uploaded gun was cut from, in the 'MG | shoulders' frame
off=Vector((-.78,0,.24))*28; B=Matrix(((0,0,-1),(-1,0,0),(0,1,0))).to_4x4(); gun=[]
for m in M['body']:
    R,t=rigid(m); gun.append(cf(R@B,(t+R@(centre+off))*S))
T['Gun']=pack(gun)
drum=[]; d0=rigid(M['drum'][0]); D0=cf(d0[0],d0[1]*S)
for m in M['drum']:
    R,t=rigid(m); drum.append(gun[len(drum)].inverted()@(cf(R,t*S)@D0.inverted()@gun[0]))
T['Drum']=pack(drum) # in the gun's frame: how far the drum has moved from its seat
for side in W:
    R0,h0=rigid(M['hands'][side][0]); G=R0@Matrix.Scale(S,4)
    ms=[]
    for m in M['hands'][side]:
        R,t=rigid(m); ms.append(cf(R@R0.inverted(),t*S))
    T[side+'Hand']=pack(ms)
    f0=Matrix(M['fores'][side][0]).inverted()
    rel=lambda x:(lambda R,t:cf(R0@R@R0.inverted(),R0@(t*S)))(*rigid(x))
    T[side+'Fore']=pack([rel(Matrix(m)@f0) for m in M['fores'][side]])
    for n,(w,Ms) in M['skin'].items():
        if n.startswith(side[0]+' '):
            for i in range(SEG): T[side+short(n)+str(i)]=pack([rel(Matrix(x[i])) for x in Ms])
out='--!strict\n-- Tideline MG first-person motion, baked from Assets/Plasma MG v16/Tideline_MG_v16.blend by tools/arms/export.py.\n-- 175 frames at 50 a second; each is a position (1/8000 stud) and a rotation. Gun, hands: camera space. Drum: from its\n-- seat, in the gun\'s frame. Fore and fingers: from their rest, in the hand\'s frame. Fire 10, 27, 44; reload 65 to 155.\nreturn {\n'+''.join(f'\t{k} = "{v}",\n' for k,v in T.items())+'}\n'
open(OUT+'TidelineMotion.luau','w').write(out); json.dump(info,open(OUT+'info.json','w'),indent=1); print(len(out),len(T),[round(x,3) for x in gun[0].translation],gun[0].to_euler())
