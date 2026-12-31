"""No arm through a chest, no knee through a helmet: elbows and knees swing round what is in their way, hands and feet that are inside
something come out of it. The keys of a take stay as they are; what is added is small, smooth, and only where it is needed."""
import numpy as np
from anim import *; import boxes
BOX={'A':boxes.A,'B':boxes.B}; SOFT=.88 # corners are round: that much of a box counts
def grid(c,h,lo=-1.,hi=1.): # points of a box; lo, hi: only that part of its length
    u=np.array([-1,-.33,.33,1]); v=np.linspace(lo,hi,5); return np.array([(c[0]+h[0]*SOFT*a,c[1]+h[1]*b*.95,c[2]+h[2]*SOFT*d) for a in u for b in v for d in u if abs(a)>.9 or abs(d)>.9])
def deep(p,M,c,h,round_=False): # p: (...,3) world, M: (T,4,4) → how deep inside, and the way out (world)
    sh=(M.shape[0],)+(1,)*(p.ndim-2)+(3,); q=np.einsum('tij,t...i->t...j',M[:,:3,:3],p-M[:,:3,3].reshape(sh))-c; k=h*SOFT
    if round_:
        r=np.linalg.norm(q/k,axis=-1); return np.maximum(0,(1-r)*k.min()),q/np.maximum(np.linalg.norm(q,axis=-1,keepdims=True),1e-6)
    a=k-abs(q); d=np.maximum(0,a.min(-1)); w=np.eye(3)[a.argmin(-1)]*np.sign(q); return d,w
def world(M,L): return np.einsum('tij,nj->tni',M[:,:3,:3],L)+M[:,None,:3,3]
ARM,LEG=('UpperArm','LowerArm','Hand'),('UpperLeg','LowerLeg','Foot')
SEG={'UpperArm':(-1,-.1),'LowerArm':(-1,.9),'Hand':(-1,1),'UpperLeg':(-1,-.2),'LowerLeg':(-1,.9),'Foot':(-1,1)}
def others(who,side,limb): # what a limb may not go through
    o='B' if who=='A' else 'A'; r=[(who,'UpperTorso'),(who,'Head')]+([(who,'LowerTorso')] if limb is ARM else [])
    s2='Left' if side=='Right' else 'Right'; r+=[(who,s2+k) for k in limb]
    if limb is ARM: r+=[(who,s+'UpperLeg') for s in('Left','Right')]
    return r+[(o,k) for k in BOX[o]]
def report(t,top=12):
    F=t.fine[::4]; M={(w,k):np.stack([f[w][k] for f in F]) for w in 'AB' for k in PARTS}; out=[]; tot=0
    for w in 'AB':
        for side in('Left','Right'):
            for limb in(ARM,LEG):
                for ow,ok in others(w,side,limb):
                    d=np.zeros(len(F))
                    for part in limb:
                        c,h=BOX[w][side+part]; e,_=deep(world(M[w,side+part],grid(c,h,*SEG[part])),M[ow,ok],*BOX[ow][ok],ok=='Head'); d=np.maximum(d,e.max(1))
                    n=(d>.12).sum(); tot+=(d>.25).sum()
                    if n: out.append((round(float(d.sum()),1),'%s.%s%s in %s.%s'%(w,side,limb[0][5:],ow,ok),'%.2f at %.2f'%(d.max(),F[int(d.argmax())]['t']),int(n)))
    bod=[]
    for a in('UpperTorso','LowerTorso','Head'):
        for b in('UpperTorso','LowerTorso','Head'):
            c,h=BOX['A'][a]; d=deep(world(M['A',a],grid(c,h)),M['B',b],*BOX['B'][b],b=='Head')[0].max(1)
            if d.max()>.12: bod.append(('A.%s in B.%s'%(a,b),'%.2f at %.2f'%(d.max(),F[int(d.argmax())]['t']),int((d>.12).sum())))
    return round(float(tot),1),sorted(out,reverse=True)[:top],bod

# ===== the solver
import torch,hashlib,os
from scipy.interpolate import CubicSpline
torch.set_num_threads(1)
EVERY=4 # solved at 30 moments a second of the story, smooth in between
tt=lambda x: torch.tensor(np.asarray(x),dtype=torch.float32)
def skew(v): x,y,z=v.unbind(-1); o=torch.zeros_like(x); return torch.stack([o,-z,y,z,o,-x,-y,x,o],-1).reshape(v.shape[:-1]+(3,3))
def small(v): # a small turn
    n=v.norm(dim=-1,keepdim=True).clamp_min(1e-6)[...,None]; k=skew(v)/n; return torch.eye(3)+torch.sin(n)*k+(1-torch.cos(n))*k@k
def unit(v): return v/v.norm(dim=-1,keepdim=True).clamp_min(1e-6)
V=lambda x: tt(np.array(x,float))
class Rig:
    """Everybody at every moment, from what was noted down plus what is added (x)."""
    def __init__(s,fine):
        n=len(fine); s.n=n; g=lambda w,k,i=None: tt(np.stack([f['rec'][w][k] if i is None else f['rec'][w][k][i] for f in fine]))
        s.r={w:dict(lt=g(w,'lt'),wa=g(w,'wa'),ne=g(w,'ne'),**{k+str(i):g(w,k,i) for k in('Lefta','Righta','Leftl','Rightl') for i in range(4)}) for w in 'AB'}
    def pose(s,x):
        P={}; over={}
        for w in 'AB':
            r=s.r[w]; p=r['lt'][:,:3,3]+x[w+'hip']; R=r['lt'][:,:3,:3]@small(x[w+'pel']); P[w+'LowerTorso']=(R,p)
            def child(k,R0,p0,Rj): c0,c1=V(J[k][2]),V(J[k][3]); R1=R0@Rj; return R1,p0+R0@c0-R1@c1
            RU,pU=child('UpperTorso',R,p,r['wa']@small(x[w+'wa'])); P[w+'UpperTorso']=(RU,pU); P[w+'Head']=child('Head',RU,pU,r['ne']@small(x[w+'ne']))
            for sd in('Left','Right'):
                for kind,names,(l1,l2),bf,(R0,p0) in(('a',ARM,(LA[0],LA[1]+.2),-1,(RU,pU)),('l',LEG,LL,1,(R,p))):
                    W,q0,own,Rf=(r[sd+kind+str(i)] for i in range(4)); key=w+sd+kind
                    top=p0+R0@V(J[sd+names[0]][2]); end=W+own[:,None]*x[w+'hip']+x[key+'o']; d=end-top; dist=d.norm(dim=-1); d=unit(d); rr=dist.clamp(abs(l1-l2)+.02,(l1+l2)*.997); over[key]=dist-(l1+l2)*.997
                    q=unit(q0-d*(q0*d).sum(-1,keepdim=True)); a=x[key+'s'][:,None]; q=q*torch.cos(a)+torch.linalg.cross(d,q)*torch.sin(a)
                    ca=((l1*l1+rr*rr-l2*l2)/(2*l1*rr)).clamp(-.9999,.9999)[:,None]; E=top+d*ca*l1+q*torch.sqrt(1-ca*ca)*l1; end=top+d*rr[:,None]; h=torch.linalg.cross(d,q)*bf
                    def rot(u,v): up=unit(u-v); return torch.stack([h,up,torch.linalg.cross(h,up)],-1)
                    R1,R2=rot(top,E),rot(E,end); u1=top-R1@V(J[sd+names[0]][3]); el=u1+R1@V(J[sd+names[1]][2]); u2=el-R2@V(J[sd+names[1]][3]); wr=u2+R2@V(J[sd+names[2]][2]); R3=R2 if kind=='a' else Rf; u3=wr-(R3@V(J[sd+names[2]][3]))
                    P[w+sd+names[0]],P[w+sd+names[1]],P[w+sd+names[2]]=(R1,u1),(R2,u2),(R3,u3)
        return P,over
def pairs():
    out=[]
    for w in 'AB':
        o='B' if w=='A' else 'A'
        for sd in('Left','Right'):
            s2='Left' if sd=='Right' else 'Right'
            for limb in(ARM,LEG):
                for part in limb:
                    if part=='Hand' or part=='Foot':
                        pass
                    obs=[(o,k) for k in BOX[o]]+[(w,'UpperTorso'),(w,'Head'),(w,s2+limb[1])]
                    if part!=limb[0]: obs+=[(w,s2+limb[0]),(w,'LowerTorso')]
                    if limb is ARM and part!='UpperArm': obs+=[(w,a+'UpperLeg') for a in('Left','Right')]
                    out.append((w,sd+part,SEG[part],obs))
        for k in('UpperTorso','LowerTorso','Head'): out.append((w,k,(-1,1),[(o,j) for j in BOX[o]]))
    return out
def fix(t,rounds=600,say=False):
    src=open(__file__,'rb').read()+open(boxes.__file__,'rb').read()+repr([[f['rec'][w][k] if k in('lt','wa','ne') else f['rec'][w][k][0] for w in 'AB' for k in f['rec'][w]] for f in t.fine[::12]]).encode(); memo='/tmp/knife_%s_%s.pt'%(t.name,hashlib.sha1(src).hexdigest()[:12])
    full=Rig(t.fine); pick=list(range(0,len(t.fine)-1,EVERY)); pick=pick+[len(t.fine)-1] if len(t.fine)-1-pick[-1]>=EVERY/2 else pick[:-1]+[len(t.fine)-1]; base=Rig([t.fine[i] for i in pick]); n=base.n; times=np.array([f['t'] for f in t.fine])[pick]
    names=[w+k for w in 'AB' for k in('hip','pel','wa','ne')]+[w+s+k+e for w in 'AB' for s in('Left','Right') for k in 'al' for e in 'os']
    if os.path.exists(memo): x=torch.load(memo)
    else:
        torch.manual_seed(1); x={k:(1e-4*torch.randn(n,3) if k[-1]!='s' else 1e-3*torch.randn(n)) for k in names}
        for k in x: x[k].requires_grad_()
        PT={}; 
        for w,k,seg_,obs in pairs(): c,h=BOX[w][k]; PT[w+k]=tt(grid(c,h,*seg_)[::2 if k!='Hand' else 4])
        plant={w+sd+'l':(1-base.r[w][sd+'l2']) for w in 'AB' for sd in('Left','Right')}
        hold={w+sd+'a':(1-base.r[w][sd+'a2']) for w in 'AB' for sd in('Left','Right')}; stab=torch.zeros(n); first=tt((times<.06).astype(float))
        for (a,b,*_) in t.stabs: stab+=tt(((times>=a-.05)&(times<=b+.02)).astype(float))
        PR=pairs(); INFO=[(w,k,[a+b for a,b in obs],torch.stack([tt(BOX[a][b][0]) for a,b in obs]),torch.stack([tt(BOX[a][b][1]) for a,b in obs])*SOFT,torch.tensor([b=='Head' for a,b in obs])) for w,k,_,obs in PR]
        def pen(P,only=None): # how much is inside something, moment by moment
            out=torch.zeros(n)
            for w,k,ob,C,H,rd in INFO:
                if only and w+k not in only: continue
                R,p=P[w+k]; pts=torch.einsum('tij,nj->tni',R,PT[w+k])+p[:,None]; RO=torch.stack([P[o][0] for o in ob],1); pO=torch.stack([P[o][1] for o in ob],1)
                q=torch.einsum('toji,tnoj->tnoi',RO,pts[:,:,None]-pO[:,None])-C; dep=torch.where(rd,(1-(q/H).norm(dim=-1)).clamp_min(0)*H.amin(-1),(H-q.abs()).amin(-1).clamp_min(0))
                out=out+((dep-.03).clamp_min(0)**2).mean(1).sum(-1)*300+(dep.amax(1)-.05).clamp_min(0).pow(2).sum(-1)*45+((-pts[...,1]).clamp_min(0)**2).mean(1)*100
            return out
        SPACES={}; base_f=[t.fine[i] for i in pick] # hands that hold on to something keep their place on it
        with torch.no_grad():
            P0,_=base.pose({k:torch.zeros_like(v) for k,v in x.items()}); turn={k:(R[1:]-R[:-1]).pow(2).sum((-1,-2)).clamp_min(.12) for k,(R,p) in P0.items()}
            for w in 'AB':
                for sd in('Left','Right'):
                    hp=P0[w+sd+'Hand'][1]
                    for sp in {q for f in base_f for q in f['rec'][w][sd+'a'][4]}:
                        if sp!='W' and sp[0]!=w: Rs,ps=P0[sp]; SPACES[(w+sd,sp)]=(tt([f['rec'][w][sd+'a'][4].get(sp,0) for f in base_f]),torch.einsum('tji,tj->ti',Rs,hp-ps))
            # first the big choice, elbow or knee this way or that way round, for every moment, as one smooth run
            TH=np.radians(np.arange(-130,131,20)); 
            for sweep in range(2):
                for w in 'AB':
                    for sd in('Left','Right'):
                        for kind,limb in(('a',ARM),('l',LEG)):
                            key=w+sd+kind+'s'; keep=x[key].clone(); cost=[]
                            for th in TH: x[key].copy_(torch.full((n,),float(th))); P,_=base.pose(x); cost.append(pen(P,[w+sd+k for k in limb]).numpy()+.05*th*th)
                            x[key].copy_(keep); cost=np.array(cost).T; tr=5*(TH[:,None]-TH[None])**2; best=cost[0]; bk=[]
                            for i in range(1,n): m=best[None]+tr; j=m.argmin(1); bk.append(j); best=m.min(1)+cost[i]
                            j=int(best.argmin()); run=[j]
                            for b_ in bk[::-1]: j=int(b_[j]); run.append(j)
                            from scipy.ndimage import gaussian_filter1d as gf
                            x[key].copy_(tt(gf(TH[run[::-1]],1.5,mode='nearest')))
        opt=torch.optim.Adam([{'params':[x[k] for k in names if k[-1]!='s'],'lr':.02},{'params':[x[k] for k in names if k[-1]=='s'],'lr':.04}])
        for it in range(rounds):
            P,over=base.pose(x); pn=pen(P).sum(); reg=0
            for k in names:
                v=x[k]; d1=v[1:]-v[:-1]; d2=d1[1:]-d1[:-1]; e=k[-1]
                if e=='s': reg=reg+.012*v.pow(2).sum()+1.2*d1.pow(2).sum()+5*d2.pow(2).sum()
                elif e=='o':
                    kk=k[:-1]; m=.35*torch.ones(n)
                    if kk[-1]=='l': m=m+.6*plant[kk]; reg=reg+400*(d1.pow(2).sum(-1)*plant[kk][1:]*plant[kk][:-1]).sum()+(60*(plant[kk]*v[:,1]**2)).sum()
                    reg=reg+(m[:,None]*v.pow(2)).sum()+20*d1.pow(2).sum()+120*d2.pow(2).sum()
                else: reg=reg+{'Ahip':.25,'Bhip':.8,'Apel':1.,'Bpel':1.5}.get(k,.4)*v.pow(2).sum()+20*d1.pow(2).sum()+150*d2.pow(2).sum()
            for (h,sp),(wt,l0) in SPACES.items():
                Rs,ps=P[sp]; e=torch.einsum('tji,tj->ti',Rs,P[h+'Hand'][1]-ps)-l0; reg=reg+(e.pow(2).sum(-1)*wt*(2.5+(120*stab if h=='ARight' else 0))).sum()
            for k,v in over.items(): reg=reg+((v.clamp_min(0)**2)*(3 if k[-1]=='a' else 8)).sum()
            for w in 'AB': reg=reg+400*(first[:,None]*x[w+'hip'][:,[0,2]]**2).sum()+300*(.57-P[w+'LowerTorso'][1][:,1]).clamp_min(0).pow(2).sum() # they start where the game puts them; nobody sinks into the ground
            for k,(R,p) in P.items(): reg=reg+3*((R[1:]-R[:-1]).pow(2).sum((-1,-2))-turn[k]).clamp_min(0).sum()
            loss=pn+reg; opt.zero_grad(); loss.backward(); opt.step()
            if it==int(rounds*.7):
                for g in opt.param_groups: g['lr']*=.3
            if say and it%100==0: print(it,round(pn.item(),2),round(reg.item(),2))
        x={k:v.detach() for k,v in x.items()}; torch.save(x,memo)
    grow=lambda v: tt(CubicSpline(np.array(pick),v.numpy(),axis=0)(np.arange(full.n)))
    P,_=full.pose({k:grow(v) for k,v in x.items()})
    for i,f in enumerate(t.fine):
        for w in 'AB':
            for k in PARTS: R,p=P[w+k]; M=T(p[i].double().numpy(),R[i].double().numpy()); f[w][k]=M; f['P'][w+'.'+k]=M
            f['P'][w+'.hips']=f[w]['LowerTorso']
    t.fixed=x
