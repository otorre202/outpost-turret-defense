-- Empty LMG-03 reload only. Uses GunReload reference seconds, never changes ammo.
local original = require(script.Parent.GunMotion)
local tracks = require(script.Parent.UndertowFrames)
local Bind = {}
-- Piecewise monotonic map from the production marker clock to Blender frames.
local baseWrist=require(script.Parent.Parent.GunView).rest().left
local anchors={{0,0},{.32,29},{.40,33},{.59,61},{.85,90},{1.08,122},{1.18,125},{1.34,143},{1.66,177},{1.8,192}}
function Bind.frame(u)
    local t=math.clamp(u,0,1)*1.8
    for i=2,#anchors do
        local a,b=anchors[i-1],anchors[i]
        if t<=b[1] then return a[2]+(b[2]-a[2])*(t-a[1])/(b[1]-a[1]) end
    end
    return 192
end
local function weight(f,a,b)
    local u=math.clamp((f-a)/(b-a),0,1)
    return u*u*(3-2*u)
end
local function sample(name,f)
    local n=math.clamp(math.floor(f),0,191)
    local seq=tracks[name]
    return seq[n+1]:Lerp(seq[n+2],f-n)
end
function Bind.pose(gun,since,shots,reload)
    if gun.kit~="GunLMG03" or reload==nil then
        return original.pose(gun,since,shots,reload)
    end
    local f=Bind.frame(reload)
    local p=original.pose(gun,since,shots,nil)
    local h=gun.hold
    local drum=sample("Drum",f)
    local bolt=sample("Bolt",f)
    local hand=sample("LHand",f)
    local grip=weight(f,2,29)*(1-weight(f,128,145))
    local pull=weight(f,128,150)*(1-weight(f,161,183))
    -- Keep the drum's indexed wheel angle. Rotate about the actual axle, not gun origin.
    local pivot=gun.motion.wheel
    local delta=CFrame.new(drum.Position+pivot)*drum.Rotation*CFrame.new(-pivot)
    -- Brace before taking the weight, then yield to the seat and bolt stops.
    -- Keep the baked poses on their marker clock. All offsets return to zero before Ready.
    local brace=weight(f,1,30)*(1-weight(f,160,177))
    local heavy=weight(f,30,52)*(1-weight(f,89,120))
    local seat=weight(f,121,126)*(1-weight(f,126,140))
    local stop=weight(f,151,157)*(1-weight(f,157,171))
    local settle=weight(f,160,168)*(1-weight(f,168,177))
    local lift=.17*brace-.06*heavy+.05*seat-.035*settle
    local roll=math.rad(7*brace+3*heavy-2*seat)
    local pitch=math.rad(-3*heavy+2*seat-1.8*stop+settle)
    p.gun=CFrame.new(-.105*brace,lift,.045*stop-.035*seat)*sample("GunGrip",f)*CFrame.Angles(pitch,0,roll)*p.gun
    p.parts.Drum=delta*p.parts.Drum
    p.parts.Bolt=bolt
    p.hidden=if f>61 and f<90 then "Drum" else nil
    -- Offsets measured against TidelineArms.Hand_Left in the two contact poses.
    local palm=delta*(h.grab+Vector3.new(-.023,.078,-.006)+baseWrist.Position)-baseWrist.Position
    local handle=bolt*(h.pull+Vector3.new(.048,.225,.084))
    local wrist=hand.Rotation:Lerp(baseWrist.Rotation:Inverse()*drum.Rotation*baseWrist.Rotation,weight(f,24,29))*CFrame.Angles(math.rad(-14),0,math.rad(9))
    local reach=h.fore:Lerp(palm,grip)
    -- Move directly from the drum to the handle. Keep a soft arc during the transfer.
    if f>=128 and f<=150 then
        local u=weight(f,128,150)
        reach=palm:Lerp(handle,u)+Vector3.new(-.085,.065,0)*math.sin(math.pi*u)
    elseif f>150 then
        reach=h.fore:Lerp(handle,pull)
    end
    -- Clear the receiver on the way back to the support grip.
    if f>161 then
        reach+=Vector3.new(-.09,-.035,0)*(4*pull*(1-pull))
    end
    p.left=reach
    p.lean=CFrame.identity:Lerp(wrist,grip):Lerp(sample("LHand",157).Rotation*CFrame.Angles(0,0,math.rad(-5)),pull)
    p.glow=-weight(f,33,61)+weight(f,125,134)*1.55-weight(f,134,154)*.55
    return p
end
return Bind

