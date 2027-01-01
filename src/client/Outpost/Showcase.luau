--!strict
-- The real thing on a small round stage, for a shop's picture: the turrets as TurretLook builds them, the gunship as GuardianLook does,
-- a gun as it is.
-- Showcase.new(frame, id) fills a ViewportFrame. step(t) moves it. still: a small picture that calls it once, so nearer and without the stage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TurretLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TurretLook"))
local TurretRules = require(ReplicatedStorage.Shared:WaitForChild("Rules"):WaitForChild("TurretRules"))
local Arsenal = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local GuardianLook = require(script.Parent:WaitForChild("GuardianLook"))
local ClassRules = require(ReplicatedStorage.Shared.Rules:WaitForChild("ClassRules"))
local Dummy = require(script.Parent:WaitForChild("Dummy"))
local GunProp = require(script.Parent:WaitForChild("GunProp"))
local GrenadeProp = require(script.Parent:WaitForChild("GrenadeProp"))
local GrenadeRules = require(ReplicatedStorage.Shared.Rules:WaitForChild("GrenadeRules"))

local Showcase = {}
local V = Vector3.new
local CYAN, DARK, FLAME = Color3.fromRGB(70, 225, 255), Color3.fromRGB(26, 40, 54), Color3.fromRGB(255, 176, 74)
local REST = { MG = -3, Mortar = 52, Shield = 0, Sam = 24 } :: { [string]: number } -- degrees it looks up

function Showcase.new(frame: ViewportFrame, id: string, still: boolean?): (t: number) -> ()
	frame.Ambient, frame.LightColor, frame.LightDirection = Color3.fromRGB(205, 215, 230), Color3.fromRGB(255, 250, 240), V(-0.7, -0.8, 1)
	local world, camera = Instance.new("WorldModel"), Instance.new("Camera")
	camera.FieldOfView, camera.Parent, frame.CurrentCamera, world.Parent = 30, frame, camera, frame
	local function part(shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3, clear: number): Part
		local p = Instance.new("Part")
		p.Anchored, p.Shape, p.Size, p.CFrame, p.Color, p.Transparency, p.Material = true, shape, size, at, color, clear, Enum.Material.SmoothPlastic
		p.Parent = world
		return p
	end
	local function stage(wide: number)
		if still then
			return
		end
		local flat = CFrame.Angles(0, 0, math.pi / 2)
		part(Enum.PartType.Cylinder, V(0.5, wide, wide), CFrame.new(0, -0.26, 0) * flat, DARK, 0)
		part(Enum.PartType.Cylinder, V(0.16, wide * 1.05, wide * 1.05), CFrame.new(0, -0.34, 0) * flat, CYAN, 0)
	end
	-- the camera goes round it, slowly, and never behind it
	local function look(t: number, middle: Vector3, away: number, up: number, from: number?)
		local a, near = math.rad((from or -34) + (if from then 12 else 26) * math.sin(t * 0.35)), if not still then 1 elseif id == "Air" then 0.74 else 0.88
		camera.CFrame = CFrame.lookAt(middle + V(math.sin(a) * away, up, -math.cos(a) * away) * near, middle)
	end

	if Arsenal.GUNS[id] then
		local long = Arsenal.GUNS[id].melee
		local prop, small = GunProp(id, world, if long then 0.64 else 1), id == "P02" -- it fills the picture too
		local away = if small then 4 else 5
		return function(t)
			local yaw = if still then math.rad(-68) else math.rad(-75) + 0.7 * math.sin(t * 0.5)
			prop.place(CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, if long then 0.75 elseif small then 0.3 else 0.35))
			camera.CFrame = CFrame.lookAt(V(0, 1.1, -away) * (if still then (if small then 0.68 else 0.8) else 1), Vector3.zero)
		end
	end
	if GrenadeRules.KINDS[id] then -- two of them: one stands, one lies
		local a, b = GrenadeProp(id, 2.2), GrenadeProp(id, 2.2)
		a.model.Parent, b.model.Parent = world, world
		return function(t)
			local yaw = if still then 0.5 else t * 0.6
			a.put(CFrame.new(if still then 0 else -0.75, 0.05 * math.sin(t * 1.4), 0) * CFrame.Angles(0.18, yaw, -0.12))
			b.put(if still then CFrame.new(0, -90, 0) else CFrame.new(1.05, -0.45, 0.9) * CFrame.Angles(0.3, -yaw * 0.8, 1.25))
			camera.CFrame = CFrame.lookAt(V(0, 1.4, if still then -5.2 else -7), Vector3.zero)
		end
	end
	local class = ClassRules.CLASSES[id]
	if class then -- a soldier with the gun they are good with
		stage(7)
		local soldier = Dummy.new(world, true) :: Dummy.Dummy
		local gun = GunProp(class.gun, world)
		local grip = V(0.92, 3.26, -1.56) -- his right hand; the gun lies across to the left one, a pistol points up
		local ends = if class.gun == "P02" then grip + V(-0.5, 0.5, -0.6) else V(-0.68, 3.61, -1.94)
		local function step(t: number)
			local breath = math.sin(t * 1.7)
			soldier.root.CFrame = CFrame.new(0, 3, 0)
			Dummy.pose(soldier.joints, {
				RightShoulder = V(22, 12, -16), RightElbow = V(82 + breath, 0, 0), LeftShoulder = V(62, -14, 24), LeftElbow = V(42 + breath, 0, 0),
			}, 9 * math.sin(t * 0.6))
			gun.place(CFrame.lookAt(grip, ends) + V(0, 0.015 * breath, 0))
			look(t, V(0, if still then 3.7 else 2.8, 0), if still then 7.6 else 14, if still then 0.6 else 1.4, -14)
		end
		if still then
			for i = 1, 5 do -- the first ones are drawn before their joints and meshes are ready, and a still picture is only drawn again when it changes
				task.delay(0.4 * i, step, 1.2 + 0.01 * i)
			end
		end
		return step
	end
	if TurretRules.KINDS[id] then
		stage(10)
		local turret = TurretLook.build(id)
		turret.model.Parent = world
		local bubble = if id == "Shield" then part(Enum.PartType.Ball, Vector3.one * 13.5, CFrame.new(0, 1.2, 0), CYAN, 0.86) else nil
		return function(t)
			local yaw = if id == "Shield" then 0 else 26 * math.sin(t * 0.8)
			TurretLook.pose(turret, CFrame.identity, 1, yaw, REST[id], { 0, 0, 0, 0 })
			if bubble then
				bubble.Transparency = 0.86 + 0.04 * math.sin(t * 2)
			end
			look(t, V(0, if bubble then 3.4 else 2.9, 0), if bubble then 29 else 20, 5)
		end
	end

	-- the gunship: by itself, firing at the ground, or letting its bombs go
	local ship = GuardianLook(if id == "Bomb" then "Bomb" else "Missile")
	ship.model.Parent = world
	local shots, bombs = {} :: { Part }, {} :: { BasePart }
	if id ~= "Air" then
		stage(46)
	end
	if id == "Strafe" then
		for i = 1, 7 do
			shots[i] = part(Enum.PartType.Block, V(0.55, 0.55, 5), CFrame.identity, FLAME, 0)
		end
		for i = 1, 7 do -- the row it leaves in the dirt
			local s = 1.2 + (i * 0.37) % 1
			part(Enum.PartType.Ball, V(s, s, s) * 1.5, CFrame.new((i % 2) * 2 - 1, 0.2, 5 - i * 3.6), if i % 3 == 0 then Color3.fromRGB(255, 240, 205) else FLAME, 0)
		end
	elseif id == "Bomb" then
		local src = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Guardian"):WaitForChild("Bomb") :: BasePart
		for i = 1, 5 do
			local b = src:Clone()
			b.Anchored, b.Size, b.Parent = true, src.Size * 1.5, world
			bombs[i] = b
		end
	end
	local high = if id == "Air" then 0 else 21
	return function(t)
		local bob = 0.6 * math.sin(t * 1.3)
		local pose = CFrame.new(0, high + bob, if id == "Strafe" then 9 else 0) * CFrame.Angles(if id == "Strafe" then math.rad(-24) else 0, 0, math.rad(4 * math.sin(t * 0.9)))
		ship.place(pose, 0.2, t * 6, 0, 1)
		for i, shot in shots do
			local from, to = pose * V(if i % 2 == 0 then 2.3 else -2.3, 0.9, -21), V(0, 0.4, -20)
			local u = (t * 1.6 + i / #shots) % 1
			shot.CFrame = CFrame.lookAt(from:Lerp(to, u), to + V(0, -0.01, 0))
		end
		for i, bomb in bombs do
			local u = (t * 0.45 + i / #bombs) % 1
			bomb.CFrame = CFrame.new((i % 2) * 5 - 2.5, 20 + bob - 19 * u * u, 8 - 4 * i + 3 * u) * CFrame.Angles(-math.rad(75) * u, 0, 0)
		end
		look(t, V(0, if id == "Air" then 4 elseif still then 15 else 12, if id == "Strafe" then -3 else -1), if id == "Air" then 62 elseif id == "Strafe" then 104 else 96, if id == "Air" then 14 else 20, if id == "Strafe" then -72 else nil)
	end
end

return Showcase
