--!strict
-- What enemies go up in when somebody wears a kill effect (UnlockRules), and what the power-ups do to them: a bolt that jumps on, and
-- bombs that fall. Only pictures; the server has done the damage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Unlocks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("UnlockRules"))
local Lightning = require(script.Parent:WaitForChild("Lightning"))
local Ring = require(script.Parent:WaitForChild("Ring"))
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local V, curve = Vector3.new, Sheets.curve
local MOST = 6 -- at once: the rest go without
local FALLS = 0.55 -- as in server/Perks
local shown = 0

local function ghost(at: Vector3): Part?
	if shown >= MOST then
		return nil
	end
	shown += 1
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Parent = "KillFx", Vector3.one, at, 1, true, false, false, false, false, Workspace
	task.delay(2, function()
		shown -= 1
		p:Destroy()
	end)
	return p
end

local function sparks(p: Part, color: Color3, n: number, speed: number)
	Sheets.emitter(p, Sheets.SPARK, {
		Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(speed * 0.5, speed), SpreadAngle = Vector2.new(180, 180), Acceleration = V(0, -45, 0), Drag = 1.5, Size = curve({ 0, 0.8, 0.6, 0.5, 1, 0 }),
		Color = ColorSequence.new(Color3.new(1, 1, 1), color), LightEmission = 1, LightInfluence = 0, Brightness = 3,
	}):Emit(n)
end

local function arcs(p: Part, color: Color3, width: number, places: { { Vector3 } }, seconds: number)
	local bolts = {}
	for i, ends in places do
		bolts[i] = Lightning.new(p, 4, width, color)
	end
	local began, next = os.clock(), 0
	local loop
	loop = RunService.PreRender:Connect(function()
		local t = os.clock() - began
		if t >= seconds then
			loop:Disconnect()
			for _, bolt in bolts do
				bolt.destroy()
			end
			return
		end
		for i, bolt in bolts do
			if t >= next then
				bolt.strike(places[i][1], places[i][2], 0.9)
			end
			bolt.show(1 - t / seconds)
		end
		next = if t >= next then t + 0.045 else next
	end)
end

local FX: { [string]: (p: Part, at: Vector3, color: Color3) -> () } = {
	Sparks = function(p, _, color)
		sparks(p, color, 34, 32)
	end,
	Shock = function(p, at, color)
		sparks(p, color, 10, 20)
		local places = {}
		for i = 1, 5 do
			local a = i * 1.256 + math.random()
			places[i] = { at, at + V(math.cos(a) * 6, math.random() * 4 - 2, math.sin(a) * 6) }
		end
		arcs(p, color, 0.12, places, 0.32)
	end,
	Inferno = function(p, _, color)
		sparks(p, color, 16, 22)
		Sheets.emitter(p, "rbxasset://textures/particles/fire_main.dds", {
			Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(8, 18), SpreadAngle = Vector2.new(24, 24), Rotation = NumberRange.new(-30, 30), Size = curve({ 0, 2, 0.3, 4.5, 1, 0.5 }), Transparency = curve({ 0, 0.3, 0.3, 0.2, 1, 1 }),
			Color = ColorSequence.new(Color3.fromRGB(255, 200, 110), color), LightEmission = 1, LightInfluence = 0, Brightness = 2.5,
		}):Emit(16)
	end,
}

remotes:WaitForChild("KillFx").OnClientEvent:Connect(function(id: any, at: any)
	local look, fx = Unlocks.get("Kill", id), FX[id]
	if not look or not fx or typeof(at) ~= "Vector3" then
		return
	end
	local p = ghost(at)
	if p then
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Parent = look.color, 14, 4, p
		TweenService:Create(light, TweenInfo.new(0.35), { Brightness = 0 }):Play()
		fx(p, at, look.color)
	end
end)

remotes:WaitForChild("PerkFx").OnClientEvent:Connect(function(kind: any, from: any, to: any)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return
	end
	if kind == "Arc" then
		local p = ghost(from)
		if p then
			arcs(p, Color3.fromRGB(110, 225, 255), 0.1, { { from, to } }, 0.22)
		end
	elseif kind == "Bomb" then
		local bomb = Instance.new("Part")
		bomb.Name, bomb.Size, bomb.Material, bomb.Color, bomb.CFrame = "PerkBomb", V(1, 1, 3.2), Enum.Material.Metal, Color3.fromRGB(60, 64, 70), CFrame.lookAt(from, to)
		bomb.Anchored, bomb.CanCollide, bomb.CanQuery, bomb.CanTouch, bomb.CastShadow = true, false, false, false, false
		local a, b, trail = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
		a.Position, b.Position, a.Parent, b.Parent = V(0.4, 0, 1.6), V(-0.4, 0, 1.6), bomb, bomb
		trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.FaceCamera, trail.LightEmission, trail.LightInfluence = a, b, 0.25, true, 1, 0
		trail.Color, trail.Transparency, trail.Parent = ColorSequence.new(Color3.fromRGB(255, 200, 120), Color3.fromRGB(255, 110, 40)), NumberSequence.new(0.1, 1), bomb
		local aim = Instance.new("Part") -- where it lands
		aim.Name, aim.Size, aim.Position, aim.Transparency, aim.Anchored, aim.CanCollide, aim.CanQuery, aim.CanTouch, aim.Parent = "PerkAim", Vector3.one, to, 1, true, false, false, false, Workspace
		local ring = Ring.new(aim, 0.5, Color3.fromRGB(255, 200, 80), 0.5)
		ring.move(5)
		bomb.Parent = Workspace
		SoundRecipes.play("TurretIncoming", to, 0.8)
		TweenService:Create(bomb, TweenInfo.new(FALLS, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = to }):Play()
		task.delay(FALLS, function()
			bomb:Destroy()
			aim:Destroy()
		end)
	end
end)
