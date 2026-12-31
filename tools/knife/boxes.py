"""How big everybody is, for solve.py: per limb a middle and half a size, in the limb's own frame. The soldier's are between those of the
six suits (GunneryAssets.Suits), the trooper's are his armor. python3 boxes.py prints the trooper's from his model."""
import numpy as np
from rig import *
R0=fk({},np.eye(4))
def lr(d): # right ones, and the left ones across
    o={}
    for k,(c,s) in d.items():
        if k[0]=='_': 
            for side,x in(('Right',1),('Left',-1)): o[side+k[1:]]=((c[0]*x,c[1],c[2]),s)
        else: o[k]=(c,s)
    return o
_A=lr({'UpperTorso':((0,.12,.08),(1.92,1.9,1.62)),'LowerTorso':((0,-1.05,0),(1.95,.6,1.44)),'Head':((0,1.5,-.04),(1.46,1.62,1.58)),
 '_UpperArm':((1.46,.42,0),(1.06,1.16,1.12)),'_LowerArm':((1.46,-.32,0),(1.04,1.25,1.04)),'_Hand':((1.4,-.97,-.01),(.92,.25,.93)),
 '_UpperLeg':((.5,-1.32,0),(.98,1.26,.96)),'_LowerLeg':((.49,-2.1,-.09),(.98,1.2,1.12)),'_Foot':((.47,-2.79,-.1),(.93,.32,1.24))})
A={k:(np.array(c)-R0[k][:3,3],np.array(s)/2) for k,(c,s) in _A.items()}
B={k:(np.array(c),np.array(s)/2) for k,(c,s) in lr({
 'UpperTorso':((0,.15,.25),(2.1,1.95,1.65)),'LowerTorso':((0,.06,0),(1.96,.49,1.11)),'Head':((0,-.03,-.06),(1.25,1.32,1.41)),
 '_UpperArm':((.21,.25,0),(1.24,1.3,1.17)),'_LowerArm':((.15,.16,-.03),(1.02,.9,1.07)),'_Hand':((.05,.07,0),(.84,.22,.84)),
 '_UpperLeg':((.08,.05,0),(1.02,.89,1.04)),'_LowerLeg':((.04,.05,-.07),(.91,1.1,1.15)),'_Foot':((.02,.01,-.06),(.96,.33,1.29))}).items()}
if __name__=='__main__':
    from stage import *
    sc,Ao,Ro_,Kk,co=scene()
    for k,o in Ro_.items():
        v=np.array([(x.co.x,x.co.z,-x.co.y) for x in o.data.vertices]); print(k,np.round((v.min(0)+v.max(0))/2,2),np.round(v.max(0)-v.min(0),2))
