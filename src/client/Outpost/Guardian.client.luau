--!strict
-- Draws our Guardians for every model in Workspace.FriendlyAir (server/Guardians): the flight from AirRules, engines that swing down to
-- hover and back to fly, spinning guns, a top turret that looks about, and the missiles that leave its rails. Hurt, an engine smokes and
-- burns; shot down, it falls the way a dropship does and breaks up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("AirRules"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local DropshipRules = require(Shared.Rules:WaitForChild("DropshipRules"))
local Burning = require(script.Parent:WaitForChild("Burning"))
local GuardianLook = require(script.Parent:WaitForChild("GuardianLook"))
local blast = require(script.Parent:WaitForChild("Blast"))
local missile = require(script.Parent:WaitForChild("Missile"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local state = ReplicatedStorage:WaitForChild("GameState")

local turn = CFrame.Angles
local FLY, HANG = math.rad(6), math.rad(68) -- how far its engines point down
local LONG = 18 -- studs from its middle to its tail
local BURNS = 11 -- seconds the fire among its pieces lasts

type Craft = { shot: () -> (), launch: (which: number, to: Vector3, time: number) -> (), stop: () -> () }
local crafts: { [Instance]: Craft } = {}

local function add(folder: Instance)
	if folder.Name ~= "Guardian" then
		return -- a strike: Strike.client's
	end
	local born, side, target = folder:GetAttribute("Born"), folder:GetAttribute("Side"), folder:WaitForChild("Target", 5)
	if typeof(born) ~= "number" or typeof(side) ~= "number" or not (target and target:IsA("ObjectValue")) or crafts[folder] then
		return
	end
	local look = GuardianLook("Missile")
	local heart, rails = look.heart, look.rails
	look.model.Parent = folder

	local drive = SoundRecipes.play("GuardianDrive", heart, 1, 2)
	local yaw, spin, gun, fast = Rules.facing(Workspace:GetServerTimeNow() - born, side), 0, 1, 0
	local tilt, gaze = FLY, 0
	local wound = false -- its guns are at speed
	local ship = CFrame.identity
	folder:GetAttributeChangedSignal("Born"):Connect(function() -- a pause is over
		born = folder:GetAttribute("Born") :: number
	end)
	local function crash(at: Vector3, way: string)
		look.shatter(at)
		blast(at, Rules.CRASH, false, true, "Fuel")
		SoundRecipes.play(`DropshipCrash{way}`, at)
		jolt(1.3, at, 220)
		Burning.leave(at, 6, BURNS, true)
	end
	local passed = { false, false }
	local touched = false
	local fell: CFrame? = nil -- how it stood when it was shot down
	local step
	step = RunService.PreRender:Connect(function(dt)
		if state:GetAttribute("Paused") then
			born += dt
			return
		end
		local t = Workspace:GetServerTimeNow() - born
		local prey = target.Value
		local root = if prey then prey:FindFirstChild("HumanoidRootPart") else nil
		local at = if root and root:IsA("BasePart") then root.Position else nil
		local down, fall, spot = folder:GetAttribute("Down") :: number?, folder:GetAttribute("Fall") :: number, folder:GetAttribute("Spot") :: Vector3
		if down then
			if not fell then
				fell = Rules.pose(down, side, yaw)
				blast(look.burn.Position, 9, false, true)
				SoundRecipes.play("DropshipHit", heart)
			end
			local way = folder:GetAttribute("Way") :: string
			if way == "Tail" and t >= down + fall and not touched then
				touched = true
				local tail = (ship * CFrame.new(0, 0, LONG)).Position * Vector3.new(1, 0, 1) + Vector3.new(0, spot.Y, 0)
				blast(tail, 9, false, true, "Ground")
				SoundRecipes.play("DropshipTail", tail)
				jolt(0.8, tail, 180)
			end
			if t >= down + DropshipRules.ends(fall, way) then
				step:Disconnect()
				SoundRecipes.fade(drive, 0.2)
				crash(spot, way)
				look.model:Destroy()
				return
			end
			ship = DropshipRules.tumble(fell :: CFrame, Rules.speed(down, side), math.max(t - down, 0), fall, spot, way, LONG)
		else
			yaw = Rules.turn(yaw, Rules.facing(t, side, at), dt)
			ship = Rules.pose(t, side, yaw) * CFrame.new(0, 0.35 * math.sin(t * 1.9), 0) * turn(0, 0, 0.012 * math.sin(t * 1.4))
		end
		local share = (folder:GetAttribute("Health") :: number? or 1) / (folder:GetAttribute("MaxHealth") :: number? or 1)
		look.smoke.Rate, look.flame.Rate = if down then 40 elseif share < 0.6 then 16 else 0, if down then 34 elseif share < 0.3 then 14 else 0
		tilt += (FLY + (HANG - FLY) * Rules.hover(t) - tilt) * (1 - math.exp(-5 * dt))
		fast *= math.exp(-3 * dt)
		spin += 40 * fast * dt
		if wound and fast < 0.2 then
			wound = false
			SoundRecipes.play("GunWindsDown", heart)
		end
		gaze += ((if at then 0 else 0.7 * math.sin(t * 0.6)) - gaze) * (1 - math.exp(-3 * dt))
		look.place(ship, tilt, spin, gaze, gun)
		look.shine.Brightness *= math.exp(-26 * dt)
		jolt(0.07, ship.Position, 120)
		for i, when in { Rules.IN * 0.55, Rules.LEAVES + 0.3 } do
			if t >= when and not passed[i] then
				passed[i] = true
				if t < when + 1 then -- not for somebody who joined after it
					SoundRecipes.play("GuardianPass", heart)
				end
			end
		end
	end)

	crafts[folder] = {
		shot = function()
			gun, fast, wound, look.shine.Brightness = -gun, 1, true, 7
			look.spark:Emit(2)
		end,
		launch = function(which, to, time)
			local rail = rails[which]
			if rail then
				for _, p in rail.parts do
					p:Destroy()
				end
				rail.parts = {}
				local from = ship * rail.at
				SoundRecipes.play("SamFire", from.Position)
				missile(from.Position, (from.LookVector - Vector3.yAxis * 0.25).Unit, to, time)
			end
		end,
		stop = function()
			step:Disconnect()
			SoundRecipes.fade(drive, 0.8)
		end,
	}
end

local remotes = ReplicatedStorage:WaitForChild("Remotes")
remotes:WaitForChild("TracerShot").OnClientEvent:Connect(function(shooter: any)
	local c = if typeof(shooter) == "Instance" then crafts[shooter] else nil
	if c then
		c.shot()
	end
end)
remotes:WaitForChild("AirShot").OnClientEvent:Connect(function(model: any, which: any, to: any, time: any)
	local c = if typeof(model) == "Instance" then crafts[model] else nil
	if c and typeof(which) == "number" and typeof(to) == "Vector3" and typeof(time) == "number" then
		c.launch(which, to, time)
	end
end)

local air = Workspace:WaitForChild("FriendlyAir")
air.ChildAdded:Connect(add)
air.ChildRemoved:Connect(function(folder)
	local c = crafts[folder]
	crafts[folder] = nil
	if c then
		c.stop()
	end
end)
for _, folder in air:GetChildren() do
	task.spawn(add, folder)
end
