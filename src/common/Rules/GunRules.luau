--!strict
-- What each gun does at the levels you bought for it. Every gun has its own three upgrades (Arsenal: lines, up), five levels each, for
-- that gun alone (owner, 2026-12-24). Pure; the levels are player attributes: the gun's id and the stat, "RL04Reload" (DataService).
local Arsenal = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("Arsenal"))
local ClassRules = require(script.Parent:WaitForChild("ClassRules"))

local GunRules = {}
GunRules.MAX = 5
GunRules.REFILL = 20 -- seconds on the planet until the pack has made another rocket
local FIELD: { [string]: string } = { Damage = "damage", FireRate = "rate", Ammo = "mag", Reload = "reload", Carry = "carry" }

-- Damage a hit, shots a second, rounds, seconds to reload, rockets carried, or (Aim) the share of its spread that is left.
function GunRules.value(id: string, stat: string, level: number): number
	local gun = Arsenal.GUNS[id] :: any
	return (if stat == "Aim" then 1 else gun[FIELD[stat]] or 0) + (gun.up[stat] or 0) * level
end

function GunRules.level(player: Instance, id: string, stat: string): number
	local n = player:GetAttribute(id .. stat)
	return if type(n) == "number" then n else 0
end

-- In this player's hands: with their levels, and what their class makes of it.
function GunRules.of(player: Instance, id: string, stat: string): number
	local v = GunRules.value(id, stat, GunRules.level(player, id, stat)) * ClassRules.gun(player, id, stat)
	return if stat == "Ammo" or stat == "Carry" then math.floor(v + 0.5) else v
end

-- The points one more level costs.
function GunRules.cost(level: number): number
	return math.floor(100 * 1.6 ^ level)
end

function GunRules.owns(bought: any, id: string): boolean
	local gun = Arsenal.GUNS[id]
	return gun ~= nil and (gun.price == nil or type(bought) == "table" and bought[id] == true)
end

local spreads: { [string]: Arsenal.Spread } = {}
function GunRules.spread(player: Instance, id: string): Arsenal.Spread
	local k = GunRules.of(player, id, "Aim")
	local key = id .. k
	if not spreads[key] then
		local s = Arsenal.GUNS[id].spread
		spreads[key] = { hip = s.hip * k, aim = s.aim * k, grow = s.grow * k, most = s.most * k }
	end
	return spreads[key]
end

-- The share of its damage a bolt still has this many studs from the muzzle.
function GunRules.fade(gun: Arsenal.Gun, away: number): number
	local far = gun.far
	return if far then 1 + (far.least - 1) * math.clamp((away - far.near) / (far.away - far.near), 0, 1) else 1
end

-- Where a bolt lands counts (owner, 2026-12-24): times its damage on the head, the body, and an arm or a leg.
GunRules.ZONES = { head = 2, body = 1, limb = 0.75 }
function GunRules.zone(part: string): string -- part: the name of the R15 part it met
	return if part == "Head" then "head" elseif part:find("Torso") or part == "HumanoidRootPart" then "body" else "limb"
end

-- The shop's five bars, 0 to 1, in the order of BARS. levels: what you bought for it, by stat.
GunRules.BARS = { "DAMAGE", "FIRE RATE", "RANGE", "ACCURACY", "SPEED" }
function GunRules.bars(id: string, levels: { [string]: number }): { number }
	local gun = Arsenal.GUNS[id]
	local function at(stat: string): number
		return GunRules.value(id, stat, levels[stat] or 0)
	end
	local rate = if gun.carry then 1 / at("Reload") else at("FireRate")
	local wild = (gun.spread.hip + 2 * gun.spread.aim) * at("Aim")
	local out = { at("Damage") / 60, rate / 9, if gun.far then gun.far.away / 280 else 0.55, 1 - wild / 5.2, (gun.move - 0.7) / 0.4 }
	for i, v in out do
		out[i] = math.clamp(v, 0.06, 1)
	end
	return out
end

return GunRules
