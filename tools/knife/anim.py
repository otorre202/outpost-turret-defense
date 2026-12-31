"""Two bodies in contact. Everything is keyed: hips, feet and hands as places (in the world or on the other body), chest and head as turns.
Curves keep their speed through a key; 'hit' keys are arrived at with speed and stop dead; springs give follow-through; limbs are solved."""
import numpy as np
from rig import *
from scipy.spatial.transform import Rotation as Ro
DT=1/120
SOLVE=True # nobody inside anybody (solve.py)
FASTER=1.1 # than `pace` says (owner, 2026-12-30)
class K:
    def __init__(s,t,p=None,r=(0,0,0),sp='W',e='auto',pole=None): s.t=t; s.p=np.array(p if p is not None else (0,0,0),float); s.r=np.array(r,float); s.sp=sp; s.e=e; s.pole=None if pole is None else np.array(pole,float)
def slope(a,b,c,h0,h1):
    d0,d1=(b-a)/h0,(c-b)/h1; w0,w1=2*h1+h0,h1+2*h0
    with np.errstate(all='ignore'): m=np.where(d0*d1<=1e-12,0,(w0+w1)/(w0/np.where(d0==0,1,d0)+w1/np.where(d1==0,1,d1)))
    return m
def herm(a,b,ma,mb,h,u):
    v=1-u; return a*(1+2*u)*v*v+ma*h*u*v*v+b*u*u*(3-2*u)-mb*h*u*u*v
def tang(keys,vals,i,side): # side: -1 arriving, +1 leaving
    k=keys[i]; n=len(keys)
    if side<0 and k.e=='hit': return 1.7*(vals[i]-vals[i-1])/(k.t-keys[i-1].t)
    if side>0 and k.e=='go': return 1.2*(vals[i+1]-vals[i])/(keys[i+1].t-k.t)
    if k.e in('hit','stop','go') or i==0 or i==n-1: return np.zeros_like(vals[i])
    return slope(vals[i-1],vals[i],vals[i+1],k.t-keys[i-1].t,keys[i+1].t-k.t)
def seg(keys,t):
    if t<=keys[0].t: return 0,0.
    for i in range(len(keys)-1):
        if t<keys[i+1].t: return i,(t-keys[i].t)/(keys[i+1].t-keys[i].t)
    return len(keys)-1,0.
def vec(keys,t,f='r'):
    i,u=seg(keys,t); V=[getattr(k,f) for k in keys]
    if u==0 : return V[i].copy()
    h=keys[i+1].t-keys[i].t; return herm(V[i],V[i+1],tang(keys,V,i,1),tang(keys,V,i+1,-1),h,u)
def frame(keys,t,spaces): # position and rotation, each key in its own space
    i,u=seg(keys,t)
    def w(k): m=spaces(k.sp); return m[:3,:3]@k.p+m[:3,3],m[:3,:3]@eul(*k.r)
    lo,hi=max(0,i-1),min(len(keys)-1,i+2); W={j:w(keys[j]) for j in range(lo,hi+1)}
    if u==0: return T(*W[i])
    sub=keys[lo:hi+1]; P=[W[j][0] for j in range(lo,hi+1)]; a=i-lo; h=keys[i+1].t-keys[i].t
    # tangents: ends of the window are only stops at the ends of the track
    def tg(vals,x,side):
        k=sub[x]
        if (x+lo==0 or x+lo==len(keys)-1): return np.zeros(3)
        return tang(sub,vals,x,side) if 0<x<len(sub)-1 or k.e in('hit','go') else np.zeros(3)
    p=herm(P[a],P[a+1],tg(P,a,1),tg(P,a+1,-1),h,u)
    base=Ro.from_matrix(W[i][1]); L=[(base.inv()*Ro.from_matrix(W[j][1])).as_rotvec() for j in range(lo,hi+1)]
    r=herm(L[a],L[a+1],tg(L,a,1),tg(L,a+1,-1),h,u); return T(p,(base*Ro.from_rotvec(r)).as_matrix())
def turn(a,b,most): # from a towards b, no more than `most` degrees
    x=np.cross(a,b); n=np.linalg.norm(x); an=np.arctan2(n,a@b); m=np.radians(most)
    if an<=m: return b
    if n<1e-5: x=np.cross(a,[.3,.2,1]); n=np.linalg.norm(x)
    return Ro.from_rotvec(x/n*m).apply(a)
def limb(top,end,pole,l1,l2,bendfront,body=None,mem=None):
    d=end-top; dist=np.linalg.norm(d); d=d/max(dist,1e-6)
    if mem is not None:
        if 'd' in mem: d=turn(body@mem['d'],d,13)
        mem['nd']=body.T@d
    q=pole-d*(pole@d); q=q/max(np.linalg.norm(q),1e-6)
    if mem is not None:
        if 'q' in mem:
            o=body@mem['q']; o=o-d*(o@d); n=np.linalg.norm(o)
            if n>1e-3: o/=n; an=np.arctan2(np.cross(o,q)@d,o@q); q=Ro.from_rotvec(d*np.clip(an,-.15,.15)).apply(o)
        mem['nq']=body.T@q
    pole=q; r=np.clip(dist,abs(l1-l2)+.02,(l1+l2)*.997); over=dist-r; W=top+d*r
    q=pole-d*(pole@d); q=q/max(np.linalg.norm(q),1e-6) if np.linalg.norm(q)>1e-4 else np.cross(d,[1,0,0])
    ca=np.clip((l1*l1+r*r-l2*l2)/(2*l1*r),-1,1); E=top+d*ca*l1+q*np.sqrt(1-ca*ca)*l1
    x=np.cross(d,q)*bendfront; x/=np.linalg.norm(x) # the hinge: never turns over, however far the limb folds
    def rot(a,b):
        up=(a-b)/np.linalg.norm(a-b); return np.stack([x,up,np.cross(x,up)],1)
    return rot(top,E),rot(E,W),W,over
LA=(.373+.476,.414+.344); LL=(.428+.406,.368+.391)
class Body:
    def __init__(s,**c): s.c=c; s.spr={}
class Spring:
    def __init__(s,hz,z,x): s.w=2*np.pi*hz; s.z=z; s.x=np.array(x,float); s.v=np.zeros(3)
    def step(s,tar,kick=None):
        if kick is not None: s.v+=kick
        for _ in range(2):
            a=s.w**2*(tar-s.x)-2*s.z*s.w*s.v; s.v+=a*DT/2; s.x+=s.v*DT/2
        return s.x
class Take:
    """c['A'], c['B']: hips, waist, neck, fl, fr, hl, hr. knife: K(t,p=(angle,0,0),sp='A.RightHand')"""
    def __init__(s,name,ends,A,B,knife,rifle=None,kicks=(),pace=(),cam=(),events=(),springs=None,stabs=()):
        s.stabs=stabs; s.__dict__.update(name=name,ends=ends,c={'A':A,'B':B},knife=knife,rifle=rifle,kicks=kicks,pace=pace,cam=cam,events=events,sp=springs or {'A':(9,.75,8,.7),'B':(6,.55,5,.5)})
    def run(s):
        Sp={}; mem={}; out=[]; worst={}
        prev={w:None for w in 'AB'}
        def own(ch,t,who): # how much a place belongs to its own body: it goes along when that moves
            i,u=seg(ch,t); f=lambda k: float(k.sp.startswith(who)); a=f(ch[i]); b=f(ch[min(i+1,len(ch)-1)]); return a+(b-a)*u*u*(3-2*u)
        def held(ch,t): # what a place is fixed to, and how much
            i,u=seg(ch,t); u=u*u*(3-2*u); w={}
            for k,q in((ch[i],1-u),(ch[min(i+1,len(ch)-1)],u)): w[k.sp.replace('.','')]=w.get(k.sp.replace('.',''),0)+q
            return w
        def note(k,v,t):
            if v>worst.get(k,(0,0))[0]: worst[k]=(round(float(v),2),round(t,2))
        n=int(round(s.ends/DT))
        for f in range(n+1):
            t=f*DT; P={'W':np.eye(4)}
            def spaces(name): 
                if name in P: return P[name]
                q=prev[name[0]]; return q[name[2:]] if q is not None else (T((0,2,0)) )
            order=s.c.get('order',('A','B')); res={}; rec={'A':{},'B':{}}
            for who in order: # bodies first
                c=s.c[who]; hip=frame(c['hips'],t,spaces); hz,z,hn,zn=s.sp[who]
                if who not in Sp: Sp[who]=(Spring(hz,z,c['waist'][0].r),Spring(hn,zn,c['neck'][0].r))
                kick=[sum((np.array(k[3],float) for k in s.kicks if k[0]==who and k[1]==part and t-DT<k[2]<=t),np.zeros(3)) for part in('waist','neck')]
                wa=Sp[who][0].step(vec(c['waist'],t),kick[0]); ne=Sp[who][1].step(vec(c['neck'],t),kick[1])
                # planted feet pull the hips down, never the feet up
                feet={}
                for side,ch,x in(('Left','fl',-1),('Right','fr',1)):
                    feet[side]=frame(c[ch],t,lambda nm,h=hip: h if nm==who+'.hips' else spaces(nm))
                for _ in range(3):
                    for side,x in(('Left',-1),('Right',1)):
                        i,u=seg(c['f'+side[0].lower()],t)
                        if c['f'+side[0].lower()][i].sp!='W': continue
                        ank=(feet[side]@np.array([0,.124,.1,1]))[:3]; hj=(hip@np.array([.469*x,-.058,0,1]))[:3]; d=hj-ank; L=sum(LL)*.99
                        flat=np.hypot(d[0],d[2])
                        if np.linalg.norm(d)>L and flat<L: hip[1,3]-=max(0,d[1]-np.sqrt(L*L-flat*flat))
                j={'Root':None}; root=c['root']; 
                P[who+'.hips']=hip; jo={'Waist':eul(*wa),'Neck':eul(*ne)}
                lt=hip; ut=lt@T(J['UpperTorso'][2])@T((0,0,0),jo['Waist'])@T(-J['UpperTorso'][3]); hd=ut@T(J['Head'][2])@T((0,0,0),jo['Neck'])@T(-J['Head'][3])
                Q={'LowerTorso':lt,'UpperTorso':ut,'Head':hd}; res[who]=Q; rec[who].update(lt=lt,wa=jo['Waist'],ne=jo['Neck'])
                for k,v in Q.items(): P[who+'.'+k]=v
                for side,x in(('Left',-1),('Right',1)):
                    top=(lt@np.append(J[side+'UpperLeg'][2],1))[:3]; F=feet[side]; ank=(F@np.append(J[side+'Foot'][3],1))[:3]
                    fwd=-(F[:3,2]*.6+lt[:3,2]*.8)+lt[:3,0]*x*.25; ch=c['f'+side[0].lower()]; i,u=seg(ch,t)
                    if ch[i].pole is not None: fwd=lt[:3,:3]@ch[i].pole
                    R1,R2,W,over=limb(top,ank,fwd,*LL,1,lt[:3,:3],mem.setdefault(who+side+'l',{}))
                    if over>.03: note(who+side+'Leg',over,t)
                    rec[who][side+'l']=(W,lt[:3,:3]@mem[who+side+'l']['nq'],own(ch,t,who),F[:3,:3])
                    ul=T(top,R1)@T(-J[side+'UpperLeg'][3]); ll=ul@T(J[side+'LowerLeg'][2]); ll=T(ll[:3,3],R2)@T(-J[side+'LowerLeg'][3]); fo=ll@T(J[side+'Foot'][2]); fo=T(fo[:3,3],F[:3,:3])@T(-J[side+'Foot'][3])
                    Q[side+'UpperLeg'],Q[side+'LowerLeg'],Q[side+'Foot']=ul,ll,fo
                    for k in('UpperLeg','LowerLeg','Foot'): P[who+'.'+side+k]=Q[side+k]
            for rep in range(2):
                for who in order:
                    c=s.c[who]; Q=res[who]; ut=Q['UpperTorso']
                    for side,x in(('Left',-1),('Right',1)):
                        ch=c['h'+side[0].lower()]; g=frame(ch,t,spaces)[:3,3]; i,u=seg(ch,t)
                        def pl(k): return k.pole if k.pole is not None else np.array([.7*x,-.6,.5])
                        po=pl(ch[i]) if u==0 else pl(ch[i])*(1-u*u*(3-2*u))+pl(ch[i+1])*u*u*(3-2*u); top=(ut@np.append(J[side+'UpperArm'][2],1))[:3]
                        # the target is the end of the hand: the wrist is a little before it, along the forearm
                        R1,R2,W,over=limb(top,g,ut[:3,:3]@po,LA[0],LA[1]+.2,-1,ut[:3,:3],mem.setdefault(who+side+'a',{}))
                        if rep and over>.12: note(who+side+'Arm',over,t)
                        rec[who][side+'a']=(W,ut[:3,:3]@mem[who+side+'a']['nq'],own(ch,t,who),np.eye(3),held(ch,t))
                        ua=T(top,R1)@T(-J[side+'UpperArm'][3]); la=ua@T(J[side+'LowerArm'][2]); la=T(la[:3,3],R2)@T(-J[side+'LowerArm'][3]); ha=la@T(J[side+'Hand'][2])@T(-J[side+'Hand'][3])
                        Q[side+'UpperArm'],Q[side+'LowerArm'],Q[side+'Hand']=ua,la,ha
                        for k in('UpperArm','LowerArm','Hand'): P[who+'.'+side+k]=Q[side+k]
            for who in 'AB': prev[who]=res[who]
            for m in mem.values(): m['d'],m['q']=m['nd'],m['nq']
            out.append(dict(t=t,A=res['A'],B=res['B'],P=P,rec=rec))
        s.worst=worst; s.fine=out; s.note=note
        if SOLVE:
            import solve; solve.fix(s)
        s._knife(); s._rifle(); return s.retime()
    def _knife(s):
        note=s.note
        for f in s.fine:
            t,P=f['t'],f['P']
            # the knife: angle about the hand's X. 0 along the forearm, 90 out of the thumb's side, -90 out of the other
            i,u=seg(s.knife,t); a=vec(s.knife,t,'p'); ks=s.knife[i].sp
            kn=P[ks]@T((0,-.05,0))@T((0,0,0),eul(180-0,0,0))@T((0,0,0),eul(a[0],0,0))@T((0,.42,0)) if ks!='W' else None
            for (a0,a1,sp,ent,dr) in s.stabs: # the blade lines up with where it is going in
                w=np.clip((t-a0+.14)/.12,0,1)*np.clip((a1+.12-t)/.12,0,1); w=w*w*(3-2*w)
                if w>0:
                    d=P[sp][:3,:3]@np.array(dr,float); d/=np.linalg.norm(d); h=kn[:3,3]-kn[:3,1]*.42; y=kn[:3,1]; ax=np.cross(y,d); sn=np.linalg.norm(ax); an=np.arctan2(sn,y@d)
                    if sn<1e-4: ax=kn[:3,0]; sn=1
                    if a0<=t<=a1 and an>np.radians(60): note('blade',np.degrees(an),t)
                    R=Ro.from_rotvec(ax/sn*an*w).as_matrix()@kn[:3,:3]; kn=T(h+R[:,1]*.42,R)
                    if a0<=t<=a1: # how far the blade's line passes from the wound
                        e=(P[sp]@np.append(np.array(ent,float),1))[:3]; q=e-h; note('miss',np.linalg.norm(q-d*(q@d)),t); note('deep',1-(q@d),t)
            f['knife']=kn
    def _rifle(s): # in his right hand until it is let go, then it flies and lies
        att=T((-.05,-.16,-.1),np.array([[-.9550,-.2967,0],[-.1075,.3461,-.9320],[.2765,-.8900,-.3624]])); att[:3,:3]=Ro.from_matrix(att[:3,:3]).as_matrix()
        drop=s.rifle; last=None
        for f in s.fine:
            if drop is None or f['t']<drop[0]: m=f['B']['RightHand']@inv(att); last=m
            else:
                u=f['t']-drop[0]; v=np.array(drop[1],float); w=np.array(drop[2],float); y0=last[1,3]; g=60
                land=(v[1]+np.sqrt(v[1]**2+2*g*max(y0-.12,0)))/g; q=min(u,land); p=last[:3,3]+v*q+np.array([0,-.5*g*q*q,0]); slide=max(0,u-land); k=(1-np.exp(-6*slide))/6; p=p+v*np.array([1,0,1])*k*.5
                R=(Ro.from_rotvec(np.radians(w)*q)*Ro.from_matrix(last[:3,:3]))
                if slide>0: # flat on its side
                    fz=R.as_matrix()[:,2]*[1,0,1]; fz/=np.linalg.norm(fz); flat=np.stack([np.array([0,-1,0]),np.cross(fz,[0,-1,0]),fz],1); e=1-np.exp(-18*slide); rv=(R.inv()*Ro.from_matrix(flat)).as_rotvec(); R=R*Ro.from_rotvec(rv*e); p[1]=.12+(p[1]-.12)*(1-e)
                m=T(p,R.as_matrix())
            f['rifle']=m
    def retime(s): # 30 pictures a second. pace: (moment of the story, second on the screen); two close moments far apart on the screen are a pose that is held
        P=np.array(s.pace,float); P[:,1]/=FASTER; N=int(round(P[-1,1]*240)); x=np.arange(N+1)/240; y=np.interp(x,P[:,1],P[:,0]); r=np.diff(y)
        k=np.exp(-.5*(np.arange(-36,37)/240/.04)**2); k/=k.sum(); r=np.convolve(np.pad(r,36,mode='edge'),k,'valid') # soft edges, but a blow still stops dead
        y=np.concatenate([[0],np.cumsum(r)]); y*=s.ends/y[-1]; s.story=[float(v) for v in y[::8]]
        if s.story[-1]<s.ends-1e-6: s.story.append(s.ends)
        s.frames=[s.blend(v) for v in s.story]; return s
    def blend(s,t): # between two fine steps: in slow motion one step lasts several pictures
        i=min(int(t/DT),len(s.fine)-2); u=min(1,t/DT-i); a,b=s.fine[i],s.fine[i+1]
        def mix(x,y): return T(x[:3,3]*(1-u)+y[:3,3]*u,Ro.from_matrix(x[:3,:3]).as_matrix()@Ro.from_rotvec((Ro.from_matrix(x[:3,:3]).inv()*Ro.from_matrix(y[:3,:3])).as_rotvec()*u).as_matrix())
        q={w:{k:mix(a[w][k],b[w][k]) for k in a[w]} for w in 'AB'}; q.update(t=t,knife=mix(a['knife'],b['knife']),rifle=mix(a['rifle'],b['rifle'])); return q
    def screen(s,t): return float(np.interp(t,s.story,np.arange(len(s.story))/30))
    def camera(s,i): # one shot, no cuts. Its keys are moments of the story, but it moves in the time of the screen: on through a held pose
        z=i/30; f=lambda n,w: [K(s.screen(k[0]),k[n] if w else (k[n],0,0)) for k in s.cam]
        eye,at,fo=vec(f(1,1),z,'p'),vec(f(2,1),z,'p'),vec(f(3,0),z,'p')
        for ev in s.events:
            if len(ev)>2:
                a=z-s.screen(ev[0])
                if 0<a<.6: q=ev[2]*np.exp(-9*a); eye=eye+q*np.array([.5*np.sin(61*a),np.sin(73*a),.4*np.sin(53*a)])*.16; at=at+q*np.array([0,np.sin(67*a),0])*.08
        return eye,at,fo[0],0

def inn(ent,dr,back=.35): # the fist, for a blade in at `ent` along `dr`
    d=np.array(dr,float); return tuple(np.array(ent,float)-d/np.linalg.norm(d)*back)
def tell(t,times,*names):
    for x in times:
        f=t.fine[int(round(x/DT))]; print('%.2f'%x,*['%s (%.2f %.2f %.2f)'%((n,)+tuple(f['P'][n][:3,3])) for n in names])

def pops(t): # turns of a limb in one 1/30 s of the story, against what its neighbours in time do
    bad=[]
    for w in 'AB':
        for n in PARTS:
            R=[f[w][n][:3,:3] for f in t.fine]; a=[np.degrees((Ro.from_matrix(x.T@y)).magnitude()) for x,y in zip(R,R[1:])]
            i=int(np.argmax(a)); 
            if a[i]>14: bad.append((round(a[i]),w+n,round(i*DT,2)))
    return sorted(bad,reverse=True)[:9]
