import sys,importlib,subprocess,os; from stage import *; import anim
from PIL import Image,ImageDraw
def render(take,step=None,n=24,cam=None,out=None,video=False,res=(400,250),cols=6):
    sc,A,R,K3,co=scene(res); sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.light='STUDIO'; sh.color_type='MATERIAL'; sh.show_shadows=True; sh.show_cavity=True; sh.background_type='WORLD'; sc.display.render_aa='FXAA'; sc.view_settings.exposure=1.1
    RB=T((0,1.72,-.676),eul(0,180,0)); N=len(take.frames); ids=range(N) if video else [round(i*(N-1)/(n-1)) for i in range(n)] if step is None else step
    d='/tmp/kf%d'%os.getpid(); os.makedirs(d,exist_ok=True); ims=[]
    for q,i in enumerate(ids):
        f=take.frames[i]
        for k,o in A.items(): put(o,f['A'][k])
        for k,o in R.items():
            if k=='Rifle': put(o,f['rifle']@inv(RB))
            else: put(o,f['B'][k])
        for o in K3:
            o.hide_render=f['knife'] is None
            if f['knife'] is not None: put(o,f['knife'])
        e,a,fo,ro=take.camera(i) if cam is None else cam
        look(co,e,a,fo,ro); p='%s/%04d.png'%(d,q); sc.render.filepath=p; bpy.ops.render.render(write_still=True); ims.append((p,i))
    if video:
        subprocess.run(['ffmpeg','-y','-loglevel','error','-framerate','30','-i',d+'/%04d.png','-frames:v',str(len(ims)),'-pix_fmt','yuv420p','-crf','18',out],check=True); return
    rows=-(-len(ims)//cols); W,H=res; S=Image.new('RGB',(cols*W,rows*H))
    for q,(p,i) in enumerate(ims):
        im=Image.open(p).convert('RGB'); ImageDraw.Draw(im).text((6,4),'%.2f  (%.2f)'%(i/30,take.story[i]),fill=(255,255,0)); S.paste(im,((q%cols)*W,(q//cols)*H))
    S.save(out,quality=88)
