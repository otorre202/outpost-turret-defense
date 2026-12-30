"""Takes -> src/common/Config/KnifeMotion.luau. 30 pictures a second of what is seen (slow motion included)."""
import importlib,base64,sys; from anim import *
J2=['Waist','Neck']+[s+j for s in('Left','Right') for j in('Shoulder','Elbow','Wrist','Hip','Knee','Ankle')]
CH={v[0]:k for k,v in J.items()}
META={'breaker':(3.9,180,2.14),'widow':(4.4,180,2.08),'ghost':(2.6,0,2.02),'vault':(4.0,0,2.04),'throw':(2.8,90,1.74)}
def q3(R):
    q=Ro.from_matrix(R).as_quat(); q=q if q[3]>=0 else -q; return [round(x*32767) for x in q[:3]]
def body(P): 
    a=[round(x*2000) for x in P['LowerTorso'][:3,3]]+q3(P['LowerTorso'][:3,:3])
    for j in J2: a+=q3(P[J[CH[j]][1]][:3,:3].T@P[CH[j]][:3,:3])
    return a
def rel(m): return [round(x*2000) for x in m[:3,3]]+q3(m[:3,:3])
def yaw(m): f=-m[:3,2]; return float(np.degrees(np.arctan2(-f[0],-f[2])))
out=['--!strict','-- The knife takedowns, both bodies and the camera, made in Blender (tools/knife: python3 bake.py) at 30 pictures a second, slow motion included.','-- Places are studs from the floor under whoever has the knife, looking along -Z. Rules/KnifeRules reads it.','export type Event = { t: number, kind: string, at: Vector3, out: Vector3 }','export type Take = { apart: number, face: number, kill: number, ends: number, frames: number, cuts: { number }, mine: Vector3, his: Vector3, room: { Vector3 }, events: { Event }, data: string }','-- apart, face: where he stands, and how far he is turned from the way you look. mine, his: where they end up (x, z) and how far turned (y, degrees).','-- room: where they come on the way. data: per picture 116 numbers of two bytes (KnifeRules.at).','local V = Vector3.new','return {']
v=lambda p:'V(%s)'%', '.join('%g'%round(float(x),2) for x in p)
for n,(ap,face,kill) in META.items():
    t=importlib.import_module('t_'+n).take.run(); D=[]; cuts=[]; last=None
    for i,f in enumerate(t.frames):
        sh=[k for k,x in enumerate(t.shots) if x[0]<=t.story[i]][-1]
        if last is not None and sh!=last: cuts.append(i)
        last=sh
        # the camera's shake is the game's own
        ev,t.events=t.events,[]; e,a,fo,ro=t.camera(i); t.events=ev
        D+=body(f['A'])+rel(inv(f['A']['RightHand'])@f['knife'])+body(f['B'])+rel(f['rifle'])+[round(x*1000) for x in e]+[round(x*1000) for x in a]+[round(fo*100),round(ro*100)]
    D=np.array(D); assert len(D)==116*len(t.frames) and abs(D).max()<32768,(n,abs(D).max())
    room=[]
    for f in t.fine[::12]:
        for w,p in(('A','LowerTorso'),('B','LowerTorso'),('B','Head')):
            q=f[w][p][[0,2],3]
            if all(np.hypot(*(q-r))>1.1 for r in room): room.append(q)
    E=[]
    for ev in t.events:
        f=t.fine[int(round(ev[0]/DT))]; k=ev[1]; o=np.array([0,1,0.])
        if k=='stab':
            s=min(t.stabs,key=lambda s:abs(s[0]-ev[0])); m=f['P'][s[2]]; at=(m@np.append(np.array(s[3],float),1))[:3]; o=-m[:3,:3]@(np.array(s[4],float)/np.linalg.norm(s[4]))
        elif k in('slash','pull'): at=(f['knife']@np.array([0,1.1,0,1]))[:3]; o=f['A']['UpperTorso'][:3,0]*(-1 if k=='slash' else 0)+np.array([0,.6,0])
        elif k in('kick','step'): at=f['A']['RightFoot'][:3,3]; o=f['A']['UpperTorso'][:3,2]
        elif k in('slam','lay'): at=f['B']['UpperTorso'][:3,3]*[1,0,1]
        elif k=='land': at=f['A']['LeftFoot'][:3,3]
        else: at=f['A']['LeftHand'][:3,3]
        E.append('{ t = %.2f, kind = "%s", at = %s, out = %s }'%(t.screen(ev[0]),k,v(at),v(o)))
    a,b=t.fine[-1]['A']['LowerTorso'],t.fine[-1]['B']['LowerTorso']
    out.append('\t%s = {\n\t\tapart = %g, face = %d, kill = %.2f, ends = %.2f, frames = %d, cuts = { %s },'%(n.capitalize(),ap,face,t.screen(kill),(len(t.frames)-1)/30,len(t.frames),', '.join(map(str,cuts))))
    out.append('\t\tmine = %s, his = %s,\n\t\troom = { %s },'%(v((a[0,3],yaw(a),a[2,3])),v((b[0,3],face,b[2,3])),', '.join('V(%g, 0, %g)'%tuple(np.round(r,1)) for r in room)))
    out.append('\t\tevents = {\n\t\t\t'+',\n\t\t\t'.join(E)+',\n\t\t},')
    out.append('\t\tdata = "%s",\n\t},'%base64.b64encode(D.astype('<i2').tobytes()).decode())
    print(n,len(t.frames)/30,'kill',t.screen(kill),'cuts',cuts,'room',len(room),'mine',np.round(a[:3,3],2),round(yaw(a)))
s='\n'.join(out)+'\n} :: { [string]: Take }\n'; print(len(s)); open(sys.argv[1],'w').write(s)
