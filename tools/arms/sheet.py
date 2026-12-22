import numpy as np
from PIL import Image, ImageFilter
a=np.load('bake.npz'); im=lambda x:Image.fromarray((np.clip(x,0,1)*255+.5).astype('uint8')); R=1024
ao=np.clip(a['AO'][...,0]*1.1,0,1); met=a['Metalness'][...,0]; rou=a['Roughness'][...,0]; mask=rou>0
y,x=np.mgrid[0:R,0:R].astype(float); rng=np.random.default_rng(4)
from scipy.ndimage import gaussian_filter as blur
fab=mask&(met<.06); pad=mask&(met>=.06)&(met<.2); hard=mask&(met>=.2)
u,v=(x+y)/np.sqrt(2),(x-y)/np.sqrt(2)
over=(np.sin(u*np.pi/6)*np.sin(v*np.pi/6)>0) # twill: threads pass over and under every 6 px
h_f=np.where(over,np.abs(np.sin(u*np.pi/3)),np.abs(np.sin(v*np.pi/3)))*.75
h_p=np.clip(1.6*np.cos(x*2*np.pi/5)*np.cos(y*2*np.pi/5),0,1) # moulded grip dots
n=rng.normal(size=(R,R)); grain=blur(n,1.0)*3.5*.10+blur(n,3)*10*.025
def scr(k):
    from PIL import ImageDraw
    i=Image.new('L',(R,R)); d=ImageDraw.Draw(i)
    for _ in range(k):
        p=rng.random(2)*R; t=rng.random()*np.pi; l=rng.exponential(14)+4; d.line([tuple(p),tuple(p+l*np.array([np.cos(t),np.sin(t)]))],fill=int(rng.integers(90,255)),width=1)
    return np.array(i)/255.
sc=scr(900)
H=np.where(fab,h_f*.4,np.where(pad,h_p*.3,grain-.5*sc)); H=np.where(mask,H,0)
gx=np.gradient(H,axis=1); gy=np.gradient(H,axis=0)
edge=blur(mask.astype(float),1.5)>.97; gx*=edge; gy*=edge
b=a['Normal']*2-1; N=np.stack([b[...,0]-gx*.9,b[...,1]+gy*.9,np.maximum(b[...,2],.3)],2); N/=np.linalg.norm(N,axis=2,keepdims=True); N=np.where(mask[...,None],N*.5+.5,[.5,.5,1])
c=a['Color']*(1-.45*(1-ao))[...,None]
c*=np.where(fab,.86+.26*h_f,np.where(pad,.92+.16*h_p,1))[...,None]
s2=(hard*sc*.35)[...,None]; c=c*(1-s2)+np.array([.62,.65,.68])*s2
dirt=np.clip(blur(rng.normal(size=(R,R)),9)*22,0,1)*(1-ao*.6); c=c*(1-.22*dirt[...,None])
rou=np.clip(rou+np.where(hard,.18*dirt-.12*sc,0),0,1)
c=np.where(mask[...,None],c,.12)
im(c).save('out/TidelineArms_Color.png'); im(N).save('out/TidelineArms_Normal.png'); im(rou).save('out/TidelineArms_Roughness.png'); im(met).save('out/TidelineArms_Metalness.png')
w=Image.new('RGB',(1600,800)); w.paste(im(c[250:650,100:500]).resize((800,800)),(0,0)); w.paste(im(N[250:650,100:500]).resize((800,800)),(800,0)); w.save('sheet.png'); print(fab.mean(),pad.mean(),hard.mean())
