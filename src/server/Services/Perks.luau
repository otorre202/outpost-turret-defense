--!strict
-- The power-ups of this mission (PerkRules): three to pick from when the threat rises, and what the ones you have do. PhaseService says
-- when; the gunnery and StanceService ask here. All of it hangs on the player's attributes, which only the server can set.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local PerkRules = require(Shared:WaitForChild("Rules"):WaitForChild("PerkRules"))
local LoadoutService = require(script.Parent:WaitForChild("LoadoutService"))
local RobotSpawner = require(script.Parent:WaitForChild("RobotSpawner"))
local Tanks = require(script.Parent:WaitForChild("Tanks"))

local Perks = {}
local FALLS = 0.55 -- seconds a bomb is on its way
local slides: { [Player]: number } = {}

local ground = RaycastParams.new()
ground.FilterType, ground.FilterDescendantsInstances, ground.IgnoreWater = Enum.RaycastFilterType.Include, { Workspace.Terrain }, true

function Perks.clear(player: Player)
	for _, name in { "Perks", "PerkOffer", "PerkEnd" } do
		player:SetAttribute(name, nil)
	end
	slides[player] = nil
end

function Perks.pick(player: Player, i: number)
	local offered = PerkRules.split(player:GetAttribute("PerkOffer"))
	local id = offered[i]
	if not id then
		return
	end
	local owned = PerkRules.split(player:GetAttribute("Perks"))
	table.insert(owned, id)
	player:SetAttribute("PerkOffer", nil)
	player:SetAttribute("PerkEnd", nil)
	player:SetAttribute("Perks", table.concat(owned, ","))
end

-- now: mission seconds. One still open is taken first.
function Perks.offer(player: Player, now: number)
	Perks.pick(player, 1)
	local three = PerkRules.offer(PerkRules.split(player:GetAttribute("Perks")), math.random)
	if #three > 0 then
		player:SetAttribute("PerkEnd", math.floor(now) + PerkRules.TIME)
		player:SetAttribute("PerkOffer", table.concat(three, ","))
	end
end

function Perks.tick(player: Player, now: number)
	local ends = player:GetAttribute("PerkEnd")
	if typeof(ends) == "number" and now >= ends then
		Perks.pick(player, 1)
	end
end

function Perks.power(player: Player): number
	return if PerkRules.has(player, "Over") then PerkRules.OVER else 1
end

-- A bolt that hit may go on to the next ones.
function Perks.arc(player: Player, struck: Model, at: Vector3, damage: number)
	if not PerkRules.has(player, "Arc") or math.random() > PerkRules.ARC.chance then
		return
	end
	local from, left = at, PerkRules.ARC.jumps
	for _, robot in RobotSpawner.near(at, PerkRules.ARC.reach) do
		local humanoid, root = robot:FindFirstChildOfClass("Humanoid"), robot.PrimaryPart
		if robot ~= struck and humanoid and root and left > 0 then
			left -= 1
			Net.fireAll("PerkFx", "Arc", from, root.Position)
			from = root.Position
			humanoid:SetAttribute("LastHitBy", player.UserId)
			humanoid:SetAttribute("ByTurret", nil)
			humanoid:SetAttribute("Zone", nil)
			humanoid:TakeDamage(damage * PerkRules.ARC.share)
		end
	end
end

local function bombs(player: Player, at: Vector3)
	local S = PerkRules.STRIKE
	for i, robot in RobotSpawner.near(at, S.far) do
		if i > S.bombs then
			break
		end
		task.delay(0.22 * (i - 1), function()
			local root = robot.PrimaryPart
			if not root then
				return
			end
			local hit = Workspace:Raycast(root.Position + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), ground)
			local spot = if hit then hit.Position else root.Position
			Net.fireAll("PerkFx", "Bomb", spot + Vector3.new(30, 130, 30), spot)
			task.wait(FALLS)
			if player.Parent == Players then
				Net.fireAll("Blast", spot, true)
				RobotSpawner.blast(player, spot, S.damage, S.radius)
				Tanks.blast(player, spot, S.radius, S.damage * 2)
			end
		end)
	end
end

-- by got one. body: theirs, if they are on their feet. head: with a shot in the head. kills: how many this mission.
function Perks.killed(by: Player, body: Model?, at: Vector3, head: boolean, kills: number)
	if head and PerkRules.has(by, "Head") then
		task.delay(0.06, function()
			Net.fireAll("Blast", at, true)
			RobotSpawner.blast(by, at, PerkRules.HEAD.damage, PerkRules.HEAD.radius)
		end)
	end
	if kills % PerkRules.STRIKE.every == 0 and PerkRules.has(by, "Strike") then
		bombs(by, if body then body:GetPivot().Position else at)
	end
	local humanoid = body and body:FindFirstChildOfClass("Humanoid")
	if humanoid and PerkRules.has(by, "Heal") then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + PerkRules.HEAL)
	end
end

-- They slide (they say so themselves, so not more than once in a while). A launcher keeps its rockets for the pack.
function Perks.slid(player: Player)
	local now = os.clock()
	if player:GetAttribute("Aboard") ~= false or now - (slides[player] or 0) < PerkRules.SLIDE or not PerkRules.has(player, "Slide") then
		return
	elseif player:GetAttribute("Spare") or player:GetAttribute("CurrentAmmo") == player:GetAttribute("MaxAmmo") then
		return
	end
	slides[player] = now
	if LoadoutService.onSwitch then -- ends the reload that was going on
		LoadoutService.onSwitch(player)
	end
	LoadoutService.loaded(player)
end

Players.PlayerRemoving:Connect(function(player)
	slides[player] = nil
end)

return Perks
