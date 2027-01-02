--!strict
-- Moves your pod and your soldier through the real drop bay (Workspace.LongWatch) for DropRide's shots. The parked pod
-- of your lane steps aside for the cutscene's own; the other lane is left alone. This client only.
local ShipLight = require(script.Parent:WaitForChild("ShipLight"))
local FxTail = require(script.Parent:WaitForChild("FxTail"))
local PlanetLayers = require(script.Parent:WaitForChild("PlanetLayers"))
local Rules = game:GetService("ReplicatedStorage").Shared.Rules
local BayPlan = require(Rules.BayPlan)
local Cine = require(Rules.Cine)
local DropActor = require(Rules.DropActor)
local DropRide = require(Rules.DropRide)
local T, B = DropRide.T, DropActor.BOARD
local V = Vector3.new

export type Ride = {
	ship: CFrame,
	pod: (s: number) -> CFrame,
	soldier: (s: number, seat: CFrame) -> CFrame, -- his root; DropActor.board has the pose
	step: (s: number, pod: CFrame) -> (),
	release: () -> (), -- the clamps let go
	drain: () -> (),
	destroy: () -> (),
}

-- nil if the ship isn't in the place: the drop then opens outside.
local function PodRide(parent: Instance, index: number, low: boolean): Ride?
	local ship = ShipLight.present(true)
	local parked = ship and ship:FindFirstChild("Pod" .. index, true)
	if not (ship and ship:IsA("Model") and parked and parked:IsA("Model")) then
		return nil
	end
	local turn, x = BayPlan.pod(index)
	local side: DropRide.Side = if x < 0 then "left" else "right"
	local O = ship:GetPivot() * turn -- the after end is the forward one turned round, so the same film plays there
	local fit = DropRide.frame(side, 0):ToObjectSpace(O:ToObjectSpace(parked:GetPivot())) -- the pivot isn't at the tip, and the hatch is turned to the bridge
	local hidden = {}
	local launched = false
	local marking = parked:FindFirstChild("Marking",true)
	if marking and marking:IsA("SurfaceGui") then marking.Enabled = false end
	for _, d in parked:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
			table.insert(hidden, d)
		end
	end

	-- light and sparks that ride with the pod: the tunnel has none of its own
	local rig = Instance.new("Part")
	rig.Name, rig.Anchored, rig.CanCollide, rig.CanQuery, rig.CanTouch, rig.Transparency, rig.Size = "RideRig", true, false, false, false, 1, Vector3.one
	local tail = FxTail.new()
	local function lamp(y: number, color: Color3, range: number, brightness: number): PointLight
		local a = Instance.new("Attachment")
		a.Position, a.Parent = V(0, y, 0), rig
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Enabled, l.Parent = color, range, 0, false, a
		tail.light({ { T.release, 0 }, { T.release + 0.35, 1 }, { T.mouth, 1.15 } }, brightness, l)
		return l
	end
	lamp(-5, Color3.fromRGB(255, 170, 90), 26, 2.2)
	if not low then
		lamp(20, Color3.fromRGB(110, 200, 255), 30, 1.1)
	end
	-- the cabin: amber while it is open to the room, cyan the moment he is locked in
	local cabin = Instance.new("PointLight")
	cabin.Range, cabin.Shadows = 9, false
	local cabinAt = Instance.new("Attachment")
	cabinAt.Position, cabinAt.Parent, cabin.Parent = V(0.9, 9.6, -2.2), rig, cabinAt
	tail.light({ { T.seal - 0.3, 0 }, { T.slam, 1 }, { T.drop, 1 }, { T.drop + 0.5, 0 } }, 1.7, cabin)
	local sparks = {}
	for _, i in { -1, 1 } do -- the shoes grinding down the two rails
		local a = Instance.new("Attachment")
		a.Position, a.Parent = V(i * 3, 9, -4.6), rig
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Rate, e.LightEmission, e.LightInfluence, e.Brightness = "rbxasset://textures/particles/smoke_main.dds", 0, 1, 0, 6
		e.Color = ColorSequence.new(Color3.fromRGB(255, 220, 150), Color3.fromRGB(255, 110, 30))
		e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(0.2, 0.5), NumberRange.new(18, 40), Vector2.new(28, 28)
		e.EmissionDirection, e.Orientation, e.Squash = Enum.NormalId.Top, Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(-2.6)
		e.Size, e.Parent = NumberSequence.new(0.22, 0), a
		table.insert(sparks, e)
	end
	-- metal on metal where the clamps held it: one burst as they let go
	local clampAt = Instance.new("Attachment")
	clampAt.Position, clampAt.Parent = V(0, 11, 0), rig
	local clampSparks = sparks[1]:Clone()
	clampSparks.Speed, clampSparks.SpreadAngle, clampSparks.Lifetime, clampSparks.Acceleration = NumberRange.new(16, 34), Vector2.new(180, 180), NumberRange.new(0.25, 0.7), V(0, -50, 0)
	clampSparks.Parent = clampAt
	-- cold gas: it weeps from the clamps as they take the strain, then vents out of the pit
	local pit = Instance.new("Attachment")
	pit.Position = V(0, 1, 0)
	pit.Parent = rig
	local vent = Instance.new("ParticleEmitter")
	vent.Texture, vent.Rate, vent.LightInfluence = "rbxasset://textures/particles/smoke_main.dds", 0, 1
	vent.Lifetime, vent.Speed, vent.SpreadAngle, vent.Drag = NumberRange.new(0.7, 1.5), NumberRange.new(9, 20), Vector2.new(80, 80), 3
	vent.Color, vent.Rotation = ColorSequence.new(Color3.fromRGB(215, 228, 240)), NumberRange.new(0, 360)
	vent.Size, vent.Transparency = NumberSequence.new(1.2, 6), NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) })
	vent.Parent = pit
	tail.rate({ { T.slam, 0 }, { T.release, 1 }, { T.release + 0.9, 0 } }, if low then 8 else 22, { vent })
	rig.Parent = parent

	-- at the bottom of the shaft, the planet: the light at the end of the barrel, growing all the way down
	local mouth = O * DropRide.frame(side, 70)
	local below = PlanetLayers.hang(parent, CFrame.new(mouth.Position - V(0, 330, 0)) * CFrame.fromAxisAngle(V(2, 0, 1).Unit, math.rad(24)), 260, -- its worst fires, straight below
		 V(0.6, 0.35, -0.72).Unit, low)

	local self = {} :: Ride
	self.ship = O
	self.pod = function(s)
		-- a shiver as the clamps strain, then gone
		local strain = Cine.smooth(T.release - 0.6, T.release, s) * (1 - Cine.smooth(T.release, T.release + 0.12, s))
		return O * DropRide.frame(side, DropRide.travel(s) + 0.05 * strain * math.sin(s * 90)) * fit
	end
	-- his way in, all in one curve: a run that brakes at the sill, a dip before the climb, up and over, round, and down
	-- into the seat a little too far
	local pod0 = self.pod(T.release)
	local out = pod0.LookVector -- the way the hatch faces
	local flat = (out * V(1, 0, 1)).Unit
	local sill = (pod0 * CFrame.new(0, 6.3, -4.6)).Position
	local floor = O.Position.Y + 6.2 -- his root, standing on the platform
	local foot = V(sill.X, floor, sill.Z) + out * V(1, 0, 1) * 2.6
	local from = (O * CFrame.new(x * 0.2, 6.2, -12)).Position
	local course = ((foot - from) * V(1, 0, 1)).Unit
	local path: Cine.Track? = nil
	local seat0 = Vector3.zero
	local function heading(v: Vector3): number
		return math.atan2(-v.X, -v.Z)
	end
	local runs = heading(course)
	local faces = runs + (heading(-flat) - runs + math.pi) % (2 * math.pi) - math.pi -- the short way round
	local turns = Cine.track({ { B.plant - 0.3, V(runs, 0, 0) }, { B.plant + 0.02, V(faces, 0, 0) }, { B.over, V(faces, 0, 0) }, { B.sat - 0.06, V(faces - x * math.pi, 0, 0) } })
	self.soldier = function(s, seat)
		local go = path
		if not go then
			seat0 = seat.Position
			go = Cine.track({
				{ B.start, from - course * 0.9 }, -- already at speed when we cut in
				{ B.plant - 0.16, foot - course * 0.35 },
				{ B.plant, foot - V(0, 0.3, 0) },
				{ B.over - 0.12, sill + out * 0.7 + V(0, 0.55, 0) },
				{ B.turn, sill:Lerp(seat.Position, 0.55) + V(0, 0.25, 0) },
				{ B.sat, seat.Position - V(0, 0.09, 0) },
				{ B.sat + 0.3, seat.Position },
			})
			path = go
		end
		local at = (go :: Cine.Track)(s) + (seat.Position - seat0) * Cine.smooth(B.turn, B.sat, s) -- from here on he rides
		at += V(0, DropActor.bob(s) + 0.05 * Cine.ring(s - B.slam, 5, 9) - 0.07 * Cine.ring(s - B.lock, 4, 9), 0) -- the hits lift him in the straps
		at += V(0, 0.32 * Cine.smooth(B.release, B.release + 0.22, s), 0) -- and he floats when the floor goes
		local upright = CFrame.Angles(0, turns(s).X, 0)
		local lean = Cine.smooth(B.turn, B.sat, s) -- the pod leans in its bay, and so does its seat
		local tilt = seat.Rotation * CFrame.Angles(0, turns(math.huge).X, 0):Inverse()
		return CFrame.new(at) * CFrame.identity:Lerp(tilt, lean) * upright
	end
	self.step = function(s, pod)
		rig.CFrame = pod
		if not launched then
			launched = true
			ship:SetAttribute("Launching", index)
		end
		local travel = Cine.smooth(T.harness, T.release, s)
		if ship:GetAttribute("JawTravel") ~= travel then
			ship:SetAttribute("JawTravel", travel)
		end
		local back = Cine.smooth(T.seal - 0.3, T.seal + 0.15, s) -- out of the hatch's way, as soon as he is in
		if ship:GetAttribute("BridgeIn") ~= back then
			ship:SetAttribute("BridgeIn", back)
		end
		below.step((workspace.CurrentCamera :: Camera).CFrame.Position, s - T.start)
		tail.step(s)
		local locked = Cine.smooth(T.harness, T.harness + 0.08, s)
		cabin.Color = Color3.fromRGB(255, 150, 60):Lerp(Color3.fromRGB(70, 220, 255), locked)
		if s < T.harness and s > T.slam then
			cabin.Brightness *= 0.55 + 0.45 * math.cos((s - T.slam) * 2 * math.pi * 4) ^ 2 -- the warning blinks
		end
		local rub = math.clamp(DropRide.speed(s) / 30, 0, 1)
		for _, e in sparks do
			e.Rate = (if low then 30 else 90) * rub
		end
	end
	self.release = function()
		vent:Emit(if low then 8 else 26)
		clampSparks:Emit(if low then 12 else 40)
	end
	self.drain = function()
		tail.drain(0.3)
	end
	self.destroy = function()
		ship:SetAttribute("Launching", nil)
		ship:SetAttribute("JawTravel", nil)
		ship:SetAttribute("BridgeIn", nil)
		if marking and marking:IsA("SurfaceGui") then marking.Enabled = true end
		rig:Destroy()
		below.destroy()
		for _, d in hidden do
			d.LocalTransparencyModifier = 0
		end
		ShipLight.present(false) -- outside now: the beach shot looks up at the sky
	end
	return self
end

return PodRide
