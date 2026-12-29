--!strict
-- A SAM site's missile, from its tube to the burst: the AA-01's own missile on a flame, a line of plasma and a smoke trail that hangs
-- in the air for a while. The server has already decided where and when it hits (SamShot).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SamRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("SamRules"))
local blast = require(script.Parent:WaitForChild("Blast"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local WHITE, CYAN, SMOKE = Color3.fromRGB(225, 250, 255), Color3.fromRGB(70, 225, 255), Color3.fromRGB(168, 176, 182)
local HANG = 2.6 -- seconds the smoke stays
local state = ReplicatedStorage:WaitForChild("GameState")

return function(from: Vector3, out: Vector3, to: Vector3, time: number)
	local kit = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("TurretAA01")
	local rig = Instance.new("Part")
	rig.Name, rig.Size, rig.Transparency, rig.CFrame = "SamMissile", Vector3.one * 0.4, 1, CFrame.lookAt(from, from + out)
	rig.Anchored, rig.CanCollide, rig.CanQuery, rig.CanTouch = true, false, false, false
	local parts = {}
	for _, name in { "Missile", "MissileGlow" } do
		local src = kit and kit:FindFirstChild(name)
		if src and src:IsA("BasePart") then
			local p = src:Clone()
			p.Parent = rig
			table.insert(parts, { p, src.PivotOffset:Inverse() })
		end
	end
	local a, b, line = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail") -- the flame
	a.Position, b.Position, a.Parent, b.Parent = Vector3.new(0, 0.25, 0.8), Vector3.new(0, -0.25, 0.8), rig, rig
	line.Attachment0, line.Attachment1, line.Lifetime, line.FaceCamera, line.LightEmission, line.LightInfluence = a, b, 0.12, true, 1, 0
	line.Color, line.Transparency, line.WidthScale, line.Parent = ColorSequence.new(WHITE, CYAN), NumberSequence.new(0.1, 1), NumberSequence.new(1, 0), rig
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture, smoke.Rate, smoke.Lifetime, smoke.Speed, smoke.SpreadAngle = "rbxasset://textures/particles/smoke_main.dds", 0, NumberRange.new(HANG * 0.6, HANG), NumberRange.new(0.2, 1), Vector2.new(180, 180)
	smoke.Size, smoke.Rotation, smoke.RotSpeed, smoke.Color, smoke.LightInfluence = NumberSequence.new(0.9, 3.4), NumberRange.new(0, 360), NumberRange.new(-20, 20), ColorSequence.new(SMOKE), 0.8
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.3, 0.68), NumberSequenceKeypoint.new(1, 1) })
	local puff = Instance.new("Attachment") -- laid along the way it came since the last frame, so the line has no gaps
	puff.Parent, smoke.Parent = Workspace.Terrain, puff
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Parent = CYAN, 24, 4, rig
	rig.Parent = Workspace
	local motor = SoundRecipes.play("RocketMotor", rig, 1, 0.15)

	local turn, gone = math.random() * 6.28, 0
	local loop
	loop = RunService.Heartbeat:Connect(function(dt)
		if state:GetAttribute("Paused") then
			return
		end
		gone += dt
		local u = math.min(gone / time, 1)
		local here = SamRules.flight(from, out, to, u, turn)
		local ahead = here - rig.Position
		rig.CFrame = if ahead.Magnitude > 0.01 then CFrame.lookAt(here, here + ahead) else CFrame.new(here) * rig.CFrame.Rotation
		for i = 1, math.clamp(math.ceil(ahead.Magnitude / 1.1), 1, 12) do
			puff.WorldPosition = here - ahead * (i / math.max(1, ahead.Magnitude / 1.1)) - rig.CFrame.LookVector
			smoke:Emit(1)
		end
		for _, it in parts do
			(it[1] :: BasePart).CFrame = rig.CFrame * (it[2] :: CFrame)
		end
		if u >= 1 then
			loop:Disconnect()
			for _, it in parts do
				(it[1] :: BasePart):Destroy()
			end
			light:Destroy()
			SoundRecipes.fade(motor, 0.1)
			blast(to, SamRules.SPLASH, true)
			task.delay(HANG, puff.Destroy, puff)
			task.delay(0.3, rig.Destroy, rig)
		end
	end)
end
