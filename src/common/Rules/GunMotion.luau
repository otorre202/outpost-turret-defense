--!strict
-- How a gun and your hands move when it fires and reloads. Pure: a pose from the seconds since the last shot and how far the reload is.
-- Plasma has next to no recoil: the gun only settles, its own parts do the work. Used by KitView (your screen).
local Arsenal = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("Arsenal"))

local GunMotion = {}

export type Pose = {
	gun: CFrame, -- the whole gun, hands and all, in its own frame
	left: Vector3, -- the left hand, from where it holds the TC-16
	lean: CFrame, -- and how it is turned
	parts: { [string]: CFrame },
	hidden: string?, -- the piece that is off screen while it is swapped
	glow: number, -- 0 to 1: the plasma flares
}

-- { { when, value }, ... }, eased from one to the next
local function along(t: number, keys: { { any } }): any
	local last = keys[1]
	for _, key in keys do
		if t <= key[1] then
			local span = key[1] - last[1]
			local u = if span > 0 then math.clamp((t - last[1]) / span, 0, 1) else 1
			u = u * u * (3 - 2 * u)
			return last[2] + (key[2] - last[2]) * u
		end
		last = key
	end
	return last[2]
end
GunMotion.along = along

-- The reload's beats, as shares of it. They match GunReload's sounds.
GunMotion.GRAB, GunMotion.GONE, GunMotion.BACK, GunMotion.HOME = 0.17, 0.35, 0.44, 0.65

function GunMotion.pose(gun: Arsenal.Gun, since: number, shots: number, reload: number?): Pose
	local hold, m = gun.hold :: Arsenal.Hold, gun.motion :: any
	local pose: Pose = { gun = CFrame.identity, left = hold.fore, lean = CFrame.identity, parts = {}, hidden = nil, glow = 0 }

	-- a shot: straight back a hair and home again; the moving parts snap and return
	local hit = if since >= 0 and since < 0.6 then math.exp(-since * 16) else 0
	local snap = if since >= 0 and since < 0.13 then math.sin(math.pi * math.clamp(since / 0.13, 0, 1) ^ 0.55) else 0
	pose.glow = if since >= 0 then math.exp(-since * 11) else 0
	pose.gun = CFrame.new(0, 0, 0.055 * gun.kick * hit) * CFrame.Angles(math.rad(0.9 * gun.kick * hit), 0, math.rad(0.5 * gun.kick * hit * (if shots % 2 == 0 then 1 else -1)))
	for part, far in m.back do
		pose.parts[part] = CFrame.new(0, 0, far * snap)
	end
	if m.wheel then -- the drum steps on to the next charge
		local turned = math.max(0, shots - 1) + (if shots > 0 then math.min(1, math.max(0, since) / 0.1) else 0)
		pose.parts[m.load] = CFrame.new(m.wheel) * CFrame.Angles(math.rad(m.wheelStep * turned), 0, 0) * CFrame.new(-m.wheel)
	end
	if m.spin then -- the launcher's ring turns one notch as it lets go
		local u = math.clamp(math.max(0, since) / 0.7, 0, 1)
		pose.parts.Muzzle = (pose.parts.Muzzle or CFrame.identity) * CFrame.new(0, gun.muzzle and gun.muzzle.Y or 0, 0) * CFrame.Angles(0, 0, math.rad(m.spin * (1 - (1 - u) ^ 3))) * CFrame.new(0, -(gun.muzzle and gun.muzzle.Y or 0), 0)
	end
	if not reload then
		return pose
	end

	local t = math.clamp(reload, 0, 1)
	local G, O, B, H = GunMotion.GRAB, GunMotion.GONE, GunMotion.BACK, GunMotion.HOME
	local tip = along(t, { { 0, 0 }, { 0.13, 1 }, { 0.86, 1 }, { 1, 0 } })
	local knock = along(t, { { H - 0.02, 0 }, { H + 0.015, 1 }, { H + 0.09, 0 } }) + along(t, { { 0.82, 0 }, { 0.845, 0.7 }, { 0.92, 0 } })
	pose.gun = CFrame.new(-0.05 * tip, 0.07 * tip + 0.035 * knock, 0.03 * tip) * CFrame.Angles(math.rad(m.turn.X * tip + 1.6 * knock), math.rad(m.turn.Y * tip), math.rad(m.turn.Z * tip))

	local out = along(t, { { G + 0.02, 0 }, { O, 1 }, { B, 1 }, { H - 0.05, 0.07 }, { H, 0 } })
	local drag = m.out * out
	pose.parts[m.load] = CFrame.new(drag) * CFrame.Angles(math.rad(-14 * out), 0, math.rad(12 * out * math.sign(m.out.X))) * (if m.wheel then pose.parts[m.load] else CFrame.identity)
	pose.hidden = if t > O and t < B then m.load else nil

	-- the hand: off the front, to the magazine, down with it and up with the new one, on to the bolt, and back
	local onMag = along(t, { { 0.02, 0 }, { G, 1 }, { H + 0.02, 1 }, { 0.75, 0 } })
	local onBolt = if hold.pull then along(t, { { H + 0.02, 0 }, { 0.75, 1 }, { 0.86, 1 }, { 0.97, 0 } }) else 0
	pose.left = hold.fore:Lerp(hold.grab + drag, onMag)
	pose.lean = CFrame.Angles(math.rad(-16 * onMag), 0, math.rad(10 * onMag))
	if hold.pull then
		local back = along(t, { { 0.76, 0 }, { 0.82, 1 }, { 0.84, 1 }, { 0.865, 0 } })
		pose.left = pose.left:Lerp(hold.pull + Vector3.new(0, 0, 0.24 * back), onBolt)
		pose.lean = pose.lean:Lerp(CFrame.Angles(0, 0, math.rad(-24)), onBolt)
		pose.parts.Bolt = CFrame.new(0, 0, 0.24 * back)
	elseif m.back.Slide then -- it stands open until the new cell is in
		pose.parts.Slide = CFrame.new(0, 0, m.back.Slide * along(t, { { 0, 0 }, { 0.05, 1 }, { 0.82, 1 }, { 0.85, 0 } }))
	end
	if m.spin then -- winds up again
		local y = if gun.muzzle then gun.muzzle.Y else 0
		pose.parts.Muzzle = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(360 * along(t, { { H, 0 }, { 0.97, 1 } }))) * CFrame.new(0, -y, 0)
	end
	pose.glow = along(t, { { G, 0 }, { O, -1 }, { H, -1 }, { H + 0.12, 1 }, { 1, 0 } }) -- dark without its charge, then it takes
	return pose
end

return GunMotion
