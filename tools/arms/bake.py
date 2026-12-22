import bpy, sys, numpy as np
R=int(sys.argv[1]) if len(sys.argv)>1 else 1024
bpy.ops.wm.open_mainfile(filepath='arms_low.blend')
s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.use_denoising=False; s.cycles.samples=32; s.render.bake.margin=8; s.render.bake.use_clear=False
low=[o for o in bpy.data.objects if o.name.startswith('LOW ')]; tex=[o for o in low if not o['glow']]
for o in bpy.data.objects:
    if o not in low: o.hide_render=True
for o in bpy.context.view_layer.objects: o.select_set(False)
for o in tex: o.select_set(True)
bpy.context.view_layer.objects.active=tex[0]; bpy.ops.object.join(); tex=[tex[0]]
mats={m for o in tex for m in o.data.materials if m}
WEAR={'Black oxide':.5,'Slate ceramic':.9,'Titanium':.7,'Machined edges':.5,'Ochre':.8}
info={}
for m in mats:
    nt=m.node_tree; N=nt.nodes; L=nt.links; P=next(n for n in N if n.type=='BSDF_PRINCIPLED'); base=m.name.split('.')[0]
    def src(sock,kind):
        if sock.is_linked: return sock.links[0].from_socket
        n=N.new('ShaderNodeRGB' if kind=='c' else 'ShaderNodeValue'); n.outputs[0].default_value=sock.default_value; return n.outputs[0]
    col,rou,met=src(P.inputs['Base Color'],'c'),src(P.inputs['Roughness'],'v'),src(P.inputs['Metallic'],'v')
    if base in WEAR:
        # edge mask: bevelled normal vs true normal, broken up by noise
        bv=N.new('ShaderNodeBevel'); bv.samples=8; bv.inputs['Radius'].default_value=.2
        g=N.new('ShaderNodeNewGeometry'); dot=N.new('ShaderNodeVectorMath'); dot.operation='DOT_PRODUCT'; L.new(bv.outputs[0],dot.inputs[0]); L.new(g.outputs['Normal'],dot.inputs[1])
        tc=N.new('ShaderNodeTexCoord'); nz=N.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=1.9; nz.inputs['Detail'].default_value=6; L.new(tc.outputs['Object'],nz.inputs['Vector'])
        e=N.new('ShaderNodeMapRange'); e.inputs['From Min'].default_value=.985; e.inputs['From Max'].default_value=.93; L.new(dot.outputs['Value'],e.inputs['Value'])
        b=N.new('ShaderNodeMapRange'); b.inputs['From Min'].default_value=.42; b.inputs['From Max'].default_value=.60; L.new(nz.outputs[0],b.inputs['Value'])
        mu=N.new('ShaderNodeMath'); mu.operation='MULTIPLY'; L.new(e.outputs[0],mu.inputs[0]); L.new(b.outputs[0],mu.inputs[1])
        k=N.new('ShaderNodeMath'); k.operation='MULTIPLY'; k.inputs[1].default_value=WEAR[base]; L.new(mu.outputs[0],k.inputs[0])
        def mix(a,bval,t):
            x=N.new('ShaderNodeMix'); x.data_type=t; i=6 if t=='RGBA' else 2; L.new(k.outputs[0],x.inputs[0]); L.new(a,x.inputs[i]); x.inputs[i+1].default_value=bval; return x.outputs[2 if t=='RGBA' else 0]
        col=mix(col,(.42,.45,.48,1),'RGBA'); rou=mix(rou,.3,'FLOAT'); met=mix(met,.95,'FLOAT')
    for x in list(N):
        if x.type=='TEX_COORD':
            at=N.new('ShaderNodeAttribute'); at.attribute_name='oc'
            for l in list(x.outputs['Object'].links): L.new(at.outputs['Vector'],l.to_socket)
    out=next(n for n in N if n.type=='OUTPUT_MATERIAL'); em=N.new('ShaderNodeEmission'); im=N.new('ShaderNodeTexImage'); N.active=im
    info[m]=(P,out,em,im,dict(Color=col,Roughness=rou,Metalness=met))
for o in bpy.context.view_layer.objects: o.select_set(False)
imgs={}
def run(kind,passname,cs):
    img=bpy.data.images.new(kind,R,R,alpha=False,float_buffer=kind=='Normal'); img.colorspace_settings.name=cs
    img.generated_color=(.5,.5,1,1) if kind=='Normal' else (0,0,0,1)
    for m,(P,out,em,im,src) in info.items():
        im.image=img; m.node_tree.nodes.active=im; L=m.node_tree.links
        if passname=='EMIT': L.new(src[kind],em.inputs[0]); L.new(em.outputs[0],out.inputs[0])
        else: L.new(P.outputs[0],out.inputs[0])
    for o in tex:
        o.select_set(True)
    bpy.context.view_layer.objects.active=tex[0]
    bpy.ops.object.bake(type=passname,**({'normal_space':'TANGENT'} if passname=='NORMAL' else {}))
    a=np.array(img.pixels[:],dtype=np.float32).reshape(R,R,4)[::-1,:,:3]; print(kind,a.mean((0,1)),flush=True); return a
A={}
s.cycles.samples=16
A['Color']=run('Color','EMIT','sRGB'); A['Roughness']=run('Roughness','EMIT','Non-Color'); A['Metalness']=run('Metalness','EMIT','Non-Color'); A['Normal']=run('Normal','NORMAL','Non-Color')
s.cycles.samples=48; s.world.light_settings.distance=2.2; A['AO']=run('AO','AO','Non-Color')
np.savez('bake.npz',**A)
