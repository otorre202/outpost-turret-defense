import sys,importlib,numpy as np,show; from stage import *; from mathutils import Vector
W={'breaker':(.94,.97,1.0,1.1),'ghost':(.95,1.02,1.12,1.25),'vault':(1.0,1.08,1.18,1.28),'widow':(1.6,1.68,1.8,1.95),'throw':(1.24,1.32,1.45,1.6)}
sc,A,R,K3,co=scene((96,60)); RB=T((0,1.72,-.676),eul(0,180,0)); sc.view_layers[0].update()
for n in sys.argv[1:] or W:
    t=importlib.import_module('t_'+n).take.run(); tot={}
    for x in W[n]:
        f=t.fine[int(round(x*120))]
        for k,o in A.items(): put(o,f['A'][k])
        for k,o in R.items(): put(o,f['rifle']@inv(RB) if k=='Rifle' else f['B'][k])
        for o in K3: put(o,f['knife'])
        bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get()
        q=lambda m,p:(m@np.append(np.array(p,float),1))[:3]
        pts=[(1,q(f['knife'],(0,y,0)),'k') for y in(.35,.5,.65,.8,.95)]+[(1.2,q(f['A']['Head'],(0,.05,-.7)),'A_Head'),(.8,q(f['A']['RightHand'],(0,0,0)),'A_Right'),(.8,q(f['B']['Head'],(0,0,0)),'B_Head'),(.5,q(f['B']['Head'],(0,.05,-.7)),'B_Head'),(.4,q(f['B']['UpperTorso'],(0,.3,-.5)),'B_Upper')]
        c=(q(f['knife'],(0,.6,0))+q(f['A']['Head'],(0,0,0)))/2
        for az in range(0,360,15):
            for el in(-22,-8,5,18,32):
                e=c+4.4*np.array([np.sin(np.radians(az))*np.cos(np.radians(el)),np.sin(np.radians(el)),np.cos(np.radians(az))*np.cos(np.radians(el))])
                if e[1]<.4: continue
                s=0
                for w,p,nm in pts:
                    a=Vector(B[:3,:3]@e); b=Vector(B[:3,:3]@p); d=b-a; ok,loc,_,_,ob,_=sc.ray_cast(dg,a,d.normalized(),distance=d.length)
                    s+=w if (not ok or ob.name.startswith(nm) or (loc-b).length<.12) else 0
                tot.setdefault((az,el),[]).append((s,tuple(np.round(e,1)),tuple(np.round(c,1))))
    r=sorted(tot.items(),key=lambda k:-sum(v[0] for v in k[1]))[:7]; print(n,t.worst.get('ARightArm'))
    for k,v in r: print('  ',k,[round(z[0],1) for z in v],v[1][1],v[1][2])
