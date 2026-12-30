import numpy as np
PARTS=['LowerTorso','UpperTorso','Head']+[s+p for s in('Left','Right') for p in('UpperArm','LowerArm','Hand','UpperLeg','LowerLeg','Foot')]
# name: (joint, parent, c0, c1)
J={'LowerTorso':('Root','HumanoidRootPart',(0,-1,0),(0,.03,0)),'UpperTorso':('Waist','LowerTorso',(0,.204,0),(0,-.876,.112)),'Head':('Neck','UpperTorso',(0,.75,.112),(0,-.61,0))}
for s,x in(('Left',-1),('Right',1)):
    J[s+'UpperArm']=(s+'Shoulder','UpperTorso',(1.407*x,.683,.112),(0,.373,0)); J[s+'LowerArm']=(s+'Elbow',s+'UpperArm',(0,-.476,0),(0,.414,0)); J[s+'Hand']=(s+'Wrist',s+'LowerArm',(0,-.344,0),(0,.096,0))
    J[s+'UpperLeg']=(s+'Hip','LowerTorso',(.469*x,-.058,0),(0,.428,0)); J[s+'LowerLeg']=(s+'Knee',s+'UpperLeg',(0,-.406,0),(0,.368,0)); J[s+'Foot']=(s+'Ankle',s+'LowerLeg',(0,-.391,0),(0,.124,.1))
J={k:(a,b,np.array(c,float),np.array(d,float)) for k,(a,b,c,d) in J.items()}
SIZE={'LowerTorso':(1.85,.44,1),'UpperTorso':(1.9,1.76,1.3),'Head':(1.4,1.36,1.5)}
for s in('Left','Right'): SIZE.update({s+'UpperArm':(.9,.96,.9),s+'LowerArm':(.9,.86,.9),s+'Hand':(.9,.21,.9),s+'UpperLeg':(.9,.85,.9),s+'LowerLeg':(.9,.8,.9),s+'Foot':(.95,.29,1.15)})
def T(p,R=None):
    m=np.eye(4); m[:3,3]=p
    if R is not None: m[:3,:3]=R
    return m
def inv(m):
    r=np.eye(4); r[:3,:3]=m[:3,:3].T; r[:3,3]=-m[:3,:3].T@m[:3,3]; return r
def eul(x,y,z): # Roblox fromOrientation: Y*X*Z, degrees
    x,y,z=np.radians([x,y,z]); cx,sx,cy,sy,cz,sz=np.cos(x),np.sin(x),np.cos(y),np.sin(y),np.cos(z),np.sin(z)
    return np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]])@np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]])@np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]])
def fk(joints,root): # joints: name->3x3 or 4x4
    P={'HumanoidRootPart':root}
    for k in PARTS:
        j,par,c0,c1=J[k]; t=joints.get(j); m=np.eye(4)
        if t is not None:
            if t.shape==(4,4): m=t
            else: m[:3,:3]=t
        P[k]=P[par]@T(c0)@m@T(-c1)
    return P
REST=fk({},T((0,2.95,0)))
