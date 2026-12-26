--!strict
-- The grenades everybody carries (GrenadeRules): plasma that bursts, and an EMP that freezes. PhaseService arms them on landing and drives
-- the clock that gives them back (tick), so a pause stops it.
-- The way one goes is walked here, from where the thrower's screen threw it, against what stands still: where that line ends it bursts.
-- Clients draw it (Outpost/Grenades.client) from the message GrenadeThrown.
-- Player attributes: GrenadePlasma and GrenadeEmp, how many are left (nil: not now), and with "Next" after it the seconds until one is back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local GrenadeCast = require(Shared:WaitForChild("GrenadeCast"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("GrenadeRules"))
local TurretRules = require(Shared.Rules:WaitForChild("TurretRules"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local Dropships = require(script.Parent:WaitForChild("Dropships"))
local RobotSpawner = require(script.Parent:WaitForChild("RobotSpawner"))
local Tanks = require(script.Parent:WaitForChild("Tanks"))

local Grenades = {}
local state = ReplicatedStorage:WaitForChild("GameState")

type Flying = { by: Player, kind: string, at: Vector3, left: number, stats: { [string]: number } }
local flying: { [Flying]: true } = {}
local ready: { [Player]: number } = {} -- when they can throw again

local function levels(player: Player, kind: string): { [string]: number }
	local d = DataService.get(player)
	local stats = {}
	for stat in Rules.KINDS[kind].stats do
		stats[stat] = TurretRules.stat(stat, if d then d.Turrets[kind][stat] else 0, kind)
	end
	return stats
end

function Grenades.arm(player: Player)
	for kind, info in Rules.KINDS do
		player:SetAttribute(Rules.attribute(kind), info.carry)
		player:SetAttribute(Rules.attribute(kind) .. "Next", nil)
	end
end

function Grenades.disarm(player: Player)
	for kind in Rules.KINDS do
		player:SetAttribute(Rules.attribute(kind), nil)
		player:SetAttribute(Rules.attribute(kind) .. "Next", nil)
	end
end

-- char: theirs, up and on the planet. from, look: where their screen says the hand was, and the way they looked.
function Grenades.throw(player: Player, char: Model, kind: string, from: Vector3, look: Vector3)
	local info, name = Rules.KINDS[kind], if Rules.KINDS[kind] then Rules.attribute(kind) else ""
	local left, now = player:GetAttribute(name), os.clock()
	local head = char:FindFirstChild("Head")
	if not info or typeof(left) ~= "number" or left < 1 or now < (ready[player] or 0) or not (head and head:IsA("BasePart")) then
		return
	elseif not (look.Magnitude > 0.5 and look.Magnitude < 2) then -- this way round also rejects NaN
		return
	end
	local eye = head.Position + GrenadeCast.EYE
	if not ((from - eye).Magnitude <= Rules.SLACK) then
		from = eye
	end
	ready[player] = now + Rules.THROW * 0.8
	player:SetAttribute(name, left - 1)
	player:SetAttribute(name .. "Next", player:GetAttribute(name .. "Next") or info.every)
	local _, speed = Rules.launch(CFrame.lookAlong(eye, look))
	local start, at, normal, time = GrenadeCast.walk(eye, from, speed)
	local stats = levels(player, kind)
	flying[{ by = player, kind = kind, at = at, left = time, stats = stats }] = true
	Net.fireAll("GrenadeThrown", player, kind, start, speed, at, normal, time, stats.Radius)
end

local function burst(g: Flying)
	local info, stats = Rules.KINDS[g.kind], g.stats
	if g.by.Parent ~= Players then
		return
	elseif g.kind == "Emp" then
		RobotSpawner.stun(g.at, stats.Radius, stats.Strength, info.elite)
		Tanks.stun(g.at, stats.Radius, stats.Strength * info.tank)
	else
		RobotSpawner.blast(g.by, g.at, stats.Damage, stats.Radius)
		Tanks.blast(g.by, g.at, stats.Radius, stats.Damage * info.tank)
		Dropships.blast(g.by, g.at, 0.5 * stats.Damage / info.stats.Damage.base, stats.Radius) -- half a rocket
	end
end

RunService.Heartbeat:Connect(function(dt)
	if state:GetAttribute("Paused") then
		return
	end
	for g in table.clone(flying) do
		g.left -= dt
		if g.left <= 0 then
			flying[g] = nil
			burst(g)
		end
	end
end)

-- dt: unpaused seconds.
function Grenades.tick(dt: number)
	for _, player in Players:GetPlayers() do
		for kind, info in Rules.KINDS do
			local name = Rules.attribute(kind)
			local left, wait = player:GetAttribute(name), player:GetAttribute(name .. "Next")
			if typeof(left) == "number" and typeof(wait) == "number" then
				wait -= dt
				if wait <= 0 then
					left += 1
					player:SetAttribute(name, left)
				end
				player:SetAttribute(name .. "Next", if wait > 0 then wait elseif left < info.carry then info.every else nil)
			end
		end
	end
end

-- The mission is over.
function Grenades.clear()
	table.clear(flying)
	for _, player in Players:GetPlayers() do
		Grenades.disarm(player)
	end
end

Players.PlayerRemoving:Connect(function(player)
	ready[player] = nil
end)

return Grenades
