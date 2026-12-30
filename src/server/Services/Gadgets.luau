--!strict
-- The one gadget each class has (ClassRules.GADGETS): the Raider's stim, the Engineer's repair, the Corpsman's aid station, the Scout's sensor.
-- PhaseService arms them on landing and drives the clock (tick), so a pause stops it.
-- Clients draw them (Outpost/Gadgets.client) from a model in Workspace.Gadgets: Kind, Owner (UserId) and Spot (on the ground).
-- Player attributes: GadgetWait (0 = ready, more = seconds until it is, nil = not now) and Stim (true while it works).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ArmorRules = require(Shared:WaitForChild("Rules"):WaitForChild("ArmorRules"))
local ClassRules = require(Shared:WaitForChild("Rules"):WaitForChild("ClassRules"))
local RunRules = require(Shared.Rules:WaitForChild("RunRules"))
local TurretService = require(script.Parent:WaitForChild("TurretService"))

local Gadgets = {}

type Used = { model: Model, kind: string, owner: Player, spot: Vector3, t: number }
local used: { [Used]: true } = {}
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "Gadgets", Workspace
local land = RaycastParams.new()
land.FilterType, land.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Workspace.Terrain, Workspace:WaitForChild("OutpostArena") }

function Gadgets.arm(player: Player)
	player:SetAttribute("GadgetWait", 0)
end

local function over(u: Used)
	used[u] = nil
	u.model:Destroy()
	if u.kind == "Stim" then
		u.owner:SetAttribute("Stim", nil)
	end
end

-- Their run is over. An aid station stays for the others.
function Gadgets.disarm(player: Player)
	player:SetAttribute("GadgetWait", nil)
	for u in table.clone(used) do
		if u.owner == player and u.kind == "Stim" then
			over(u)
		end
	end
end

local function heal(char: Model, by: number)
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + by)
	end
end

-- char: theirs, up and on the planet.
function Gadgets.use(player: Player, char: Model)
	if player:GetAttribute("GadgetWait") ~= 0 then
		return
	end
	local kind = ClassRules.of(player).gadget
	local info, here = ClassRules.GADGETS[kind], char:GetPivot().Position
	local hit = Workspace:Raycast(here, Vector3.new(0, -30, 0), land)
	local spot = if hit then hit.Position else here - Vector3.new(0, 3, 0)
	if kind == "Repair" then
		local fixed = TurretService.repair(here, info.reach :: number, info.health :: number, info.power :: number)
		if not fixed then
			Net.fireClient(player, "UINotice", "Stand next to a turret to repair it.")
			return
		end
		spot = fixed
	elseif kind == "Stim" then
		player:SetAttribute("SuitArmor", ArmorRules.most(player))
		player:SetAttribute("Stim", true)
	end
	player:SetAttribute("GadgetWait", info.every)
	local model = Instance.new("Model")
	model.Name = "Gadget"
	model:SetAttribute("Kind", kind)
	model:SetAttribute("Owner", player.UserId)
	model:SetAttribute("Spot", spot)
	used[{ model = model, kind = kind, owner = player, spot = spot, t = 0 }] = true
	model.Parent = folder
end

-- dt: unpaused seconds. squad: who is up and on the planet.
function Gadgets.tick(dt: number, squad: { [Player]: Model })
	for u in table.clone(used) do
		local info = ClassRules.GADGETS[u.kind]
		if u.kind == "Aid" then
			for _, char in squad do
				if (char:GetPivot().Position - u.spot).Magnitude <= info.reach :: number then
					heal(char, info.heals :: number * dt)
				end
			end
		elseif u.kind == "Stim" and squad[u.owner] and u.t < info.over :: number then
			heal(squad[u.owner], info.heals :: number / info.over :: number * dt)
		end
		u.t += dt
		if u.t >= info.lasts then
			over(u)
		end
	end
	for _, player in Players:GetPlayers() do
		local left = player:GetAttribute("GadgetWait")
		if typeof(left) == "number" and left > 0 then
			player:SetAttribute("GadgetWait", math.max(0, left - dt))
		end
	end
end

-- The mission is over.
function Gadgets.clear()
	for u in table.clone(used) do
		over(u)
	end
	for _, player in Players:GetPlayers() do
		Gadgets.disarm(player)
	end
end

Players.PlayerRemoving:Connect(Gadgets.disarm)

return Gadgets
