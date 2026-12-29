--!strict
-- The stolen plasma core as you see it (the server's is an invisible part, tag PlasmaCore): it falls out of the sky, hovers over the
-- spot in a column of light you can see from everywhere, and goes up in one flash when somebody has it, or burns out.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local RunRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("RunRules"))
local GrenadeProp = require(script.Parent:WaitForChild("GrenadeProp"))
local Ring = require(script.Parent:WaitForChild("Ring"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
require(script.Parent:WaitForChild("InterceptMarker"))

local AMBER, CYAN = Color3.fromRGB(255, 190, 72), Color3.fromRGB(70, 225, 255)
local V = Vector3.new
local SIZE = 6.5 -- times the grenade it is built like
local HIGH = 190 -- studs it falls

local function show(core: Instance)
	if not core:IsA("BasePart") then
		return
	end
	local prop = GrenadeProp("Plasma", SIZE)
	for _, part in prop.model:GetChildren() do
		if part:IsA("BasePart") and part.Name == "Plasma_Steel" then
			part.Transparency = 1 -- the lever and the pin: this one is not for throwing
		elseif part:IsA("BasePart") and part.Name == "Plasma_Olive" then
			part.Color = Color3.fromRGB(150, 160, 170)
		end
	end
	prop.model.Name, prop.model.Parent = "PlasmaCoreLook", Workspace
	local base = Instance.new("Part")
	base.Name, base.Size, base.Transparency, base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch, base.CFrame = "Spot", Vector3.one, 1, true, false, false, false, core.CFrame * CFrame.new(0, -3, 0)
	base.Parent = prop.model
	local ring = Ring.new(base, 0.5, AMBER)
	ring.move(9)
	local low, high = Instance.new("Attachment"), Instance.new("Attachment")
	high.Position, low.Parent, high.Parent = V(0, 130, 0), base, base
	local column = Instance.new("Beam")
	column.Attachment0, column.Attachment1, column.FaceCamera, column.LightEmission, column.LightInfluence = low, high, true, 1, 0
	column.Width0, column.Width1, column.Color, column.Parent = 4, 9, ColorSequence.new(AMBER), base
	column.Texture, column.TextureMode, column.TextureLength, column.TextureSpeed = "rbxasset://textures/particles/smoke_main.dds", Enum.TextureMode.Stretch, 1, 0 -- soft at the sides
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = CYAN, 30, 3, false, base
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture, sparks.Rate, sparks.Lifetime, sparks.Speed, sparks.SpreadAngle = "rbxasset://textures/particles/sparkles_main.dds", 14, NumberRange.new(1, 2), NumberRange.new(3, 7), Vector2.new(30, 30)
	sparks.Size, sparks.Color, sparks.LightEmission, sparks.LightInfluence, sparks.Parent = NumberSequence.new(0.3, 0), ColorSequence.new(CYAN), 1, 0, base
	local dust = Instance.new("ParticleEmitter")
	dust.Texture, dust.Enabled, dust.Lifetime, dust.Speed, dust.SpreadAngle, dust.Drag = "rbxasset://textures/particles/smoke_main.dds", false, NumberRange.new(1.2, 2.6), NumberRange.new(10, 26), Vector2.new(80, 80), 3
	dust.Size, dust.Transparency, dust.Color, dust.Parent = NumberSequence.new(3, 13), NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }), ColorSequence.new(Color3.fromRGB(130, 108, 92)), base

	local born = (core:GetAttribute("Born") :: number?) or Workspace:GetServerTimeNow()
	local landed, gone = false, nil :: number?
	if Workspace:GetServerTimeNow() - born < 0.5 then
		SoundRecipes.play("CoreFall", base)
	end
	local hum = SoundRecipes.play("CoreHum", base, 1, RunRules.CORE_FALL + 1)
	local loop
	loop = RunService.PreRender:Connect(function()
		local t = Workspace:GetServerTimeNow() - born
		local fall = math.clamp(t / RunRules.CORE_FALL, 0, 1)
		if fall >= 1 and not landed then
			landed = true
			if t < RunRules.CORE_FALL + 1 then
				dust:Emit(30)
				jolt(1.1, base.Position, 90)
			end
		end
		local taken = core:GetAttribute("Taken") :: boolean?
		if (taken ~= nil or not core.Parent) and not gone then
			gone = os.clock()
			SoundRecipes.fade(hum, 0.6)
			sparks.Enabled = false
			if taken then
				SoundRecipes.play("ShieldUp", base)
				sparks.Speed, sparks.SpreadAngle = NumberRange.new(14, 40), Vector2.new(180, 180)
				sparks:Emit(60)
			else
				SoundRecipes.play("ShieldDown", base) -- burnt out
			end
		end
		local u = if gone then math.min(1, (os.clock() - gone) / 0.8) else 0
		local up = if gone and taken then 26 * u * u else 0
		local hover = 1 + 0.35 * math.sin(t * 1.8)
		prop.put(base.CFrame * CFrame.new(0, 2 + hover * fall + HIGH * (1 - fall * fall) + up, 0) * CFrame.Angles(0, t * 0.9, math.rad(12) * fall))
		local glow = (0.8 + 0.2 * math.sin(t * 4)) * (1 - u)
		ring.fade(0.75 * glow * fall)
		local camera = Workspace.CurrentCamera
		local far = if camera then math.clamp(((camera.CFrame.Position - base.Position).Magnitude - 12) / 40, 0, 1) else 1 -- to find it by: close up you see the thing itself
		column.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - 0.9 * glow * far), NumberSequenceKeypoint.new(1, 1) })
		light.Brightness = 3 * glow
		if u >= 1 then
			loop:Disconnect()
			prop.model:Destroy()
		end
	end)
end

CollectionService:GetInstanceAddedSignal("PlasmaCore"):Connect(show)
for _, core in CollectionService:GetTagged("PlasmaCore") do
	show(core)
end
