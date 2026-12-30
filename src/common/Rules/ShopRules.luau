--!strict
-- What the Turret Workshop sells and the Armory hands out, in words a ten-year-old gets (owner, 2026-12-24: kids may play, pictures go a long way).
-- Prices and numbers come from the rules of each thing, never from here. Pure. The screens are Outpost/WorkshopMenu and
-- Outpost/ArmoryMenu.
local AirRules = require(script.Parent:WaitForChild("AirRules"))
local ClassRules = require(script.Parent:WaitForChild("ClassRules"))
local StrikeRules = require(script.Parent:WaitForChild("StrikeRules"))
local TurretRules = require(script.Parent:WaitForChild("TurretRules"))
local GrenadeRules = require(script.Parent:WaitForChild("GrenadeRules"))
local Arsenal = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("Arsenal"))
local GunRules = require(script.Parent:WaitForChild("GunRules"))

local ShopRules = {}

-- id: its name everywhere else (TurretRules.KINDS, StrikeRules.KINDS, the HUD's slots). shop: its upgrades in TurretRules.SHOP.
export type Item = { id: string, title: string, line: string, best: string, time: string, shop: string? }
ShopRules.ITEMS = table.freeze({
	{ id = "MG", title = "TWIN MG", line = "Spots enemy troopers and shoots them by itself.", best = "Best against troopers", time = `Runs for {TurretRules.KINDS.MG.life} seconds`, shop = "LaserGun" },
	{ id = "Mortar", title = "PLASMA MORTAR", line = "You pick the spot. It drops a plasma bomb there.", best = "Best against groups", time = `Runs for {TurretRules.KINDS.Mortar.life} seconds` },
	{ id = "Shield", title = "FORCE FIELD", line = "A big bubble that stops enemy fire. Stand inside!", best = "Keeps you safe", time = `{TurretRules.KINDS.Shield.life} seconds, once a mission` },
	{ id = "Sam", title = "SAM SITE", line = "Shoots enemy dropships out of the sky by itself.", best = "Best against dropships", time = `Runs for {TurretRules.KINDS.Sam.life} seconds` },
	{ id = "Air", title = "GUARDIAN", line = "Your own gunship. It flies in and fights for you.", best = "Good against everything", time = `Stays for {AirRules.STAY} seconds`, shop = "Guardian" },
	{ id = "Strafe", title = "STRAFING RUN", line = "A fast gunship pass that rakes the ground with fire.", best = "Best against troopers", time = `Again after {StrikeRules.KINDS.Strafe.every} seconds` },
	{ id = "Bomb", title = "BOMBING RUN", line = "Drops a whole row of bombs on the enemy.", best = "Best against tanks", time = `Again after {StrikeRules.KINDS.Bomb.every} seconds` },
}) :: { Item }
ShopRules.STATS = table.freeze({
	{ stat = "Damage", word = "HITS HARDER", icon = "crosshairs", unit = "" },
	{ stat = "Health", word = "TOUGHER", icon = "shield-check", unit = "" },
	{ stat = "Recall", word = "BACK SOONER", icon = "arrow-rotate-right", unit = " s" },
})

-- The guns, by their id in Arsenal: what each is good at, and what it is bad at.
ShopRules.GUNS = table.freeze({
	{ id = "AR01", title = "RIPTIDE RIFLE", line = "Light and easy. A good friend at any distance.", pro = "Hits far away", con = "Small hits" },
	{ id = "LMG03", title = "UNDERTOW DRUM GUN", line = "A huge drum of ammo. Hold the trigger and go!", pro = "100 fast shots", con = "Slow reload, wild aim" },
	{ id = "TC16", title = "HEAVY PLASMA GUN", line = "Big, strong shots. Each one hits like a truck.", pro = "Big hits, hurts tanks", con = "Slow shots, heavy" },
	{ id = "SWORD", title = "PLASMA SWORD", line = "Slices troopers in half! Get close and swing.", pro = "Never runs out", con = "Only works up close" },
	{ id = "P02", title = "SKIPPER PISTOL", line = "Your backup. Out in a flash, and you run faster.", pro = "Fast feet, fast reload", con = "Weak from far away" },
	{ id = "RL04", title = "BREAKER LAUNCHER", line = "Rockets that explode! Your pack makes new ones.", pro = "Blows up tanks and ships", con = "Few rockets, slow reload" },
})
-- What everybody carries besides: the grenades, by their name in GrenadeRules. stats: what gets better, sold as a turret's is (TurretRules.SHOP).
ShopRules.GEAR = table.freeze({
	{ id = "Plasma", title = "PLASMA GRENADE", line = "Boom! You see where it lands before you let go.", pro = "Hits a whole group", con = `New one every {GrenadeRules.KINDS.Plasma.every} seconds`, stats = {
		{ stat = "Damage", word = "HITS HARDER", icon = "crosshairs", unit = "" }, { stat = "Radius", word = "BIGGER BLAST", icon = "radius", unit = " studs" },
	} },
	{ id = "Emp", title = "EMP GRENADE", line = "Zap! Everyone near it freezes for a moment.", pro = "Stops tanks too", con = "Does no damage", stats = {
		{ stat = "Strength", word = "LONGER FREEZE", icon = "snow", unit = " s" }, { stat = "Radius", word = "WIDER WAVE", icon = "radius", unit = " studs" },
	} },
})
-- What an upgrade does, by its stat in GunRules.
ShopRules.GUN_STATS = table.freeze({
	Damage = { word = "HITS HARDER", icon = "crosshairs", show = "%.4g" },
	FireRate = { word = "SHOOTS FASTER", icon = "lightning-bolt", show = "%.1f/s" },
	Ammo = { word = "MORE AMMO", icon = "cube", show = "%d" },
	Reload = { word = "FASTER RELOAD", icon = "arrow-rotate-right", show = "%.1f s" },
	Carry = { word = "MORE ROCKETS", icon = "rocket", show = "%d" },
	Aim = { word = "STEADIER", icon = "eye", show = "+%d%%" },
}) :: { [string]: { word: string, icon: string, show: string } }
-- What it is at this level, for the shop.
function ShopRules.gunStat(id: string, stat: string, level: number): string
	local v = GunRules.value(id, stat, level)
	return string.format(ShopRules.GUN_STATS[stat].show, if stat == "Aim" then math.round((1 - v) * 100) else v)
end

-- The classes, by their name in ClassRules: its gun, its strength, its gadget.
ShopRules.GADGETS = table.freeze({
	Stim = { word = "BOOST SHOT", icon = "lightning-bolt" }, Repair = { word = "REPAIR", icon = "gear" },
	Aid = { word = "AID STATION", icon = "heart-pulse" }, Sensor = { word = "SENSOR", icon = "eye" },
}) :: { [string]: { word: string, icon: string } }
ShopRules.CLASSES = table.freeze({
	{ id = "Raider", title = "RAIDER", line = "First one in, last one down.", rows = {
		{ icon = "crosshairs", word = "RIPTIDE RIFLE", line = "Reloads a quarter faster" },
		{ icon = "shield-check", word = "TOUGH", line = `Every enemy you beat gives back {ClassRules.CLASSES.Raider.armor} armor` },
		{ icon = "lightning-bolt", word = "BOOST SHOT", line = "Heals you, and you run faster" },
	} },
	{ id = "Engineer", title = "ENGINEER", line = "Turrets love you.", rows = {
		{ icon = "crosshairs", word = "HEAVY PLASMA GUN", line = "Holds 12 more shots" },
		{ icon = "clock", word = "LONG POWER", line = "Your turrets run half as long again" },
		{ icon = "gear", word = "REPAIR", line = "Fixes a turret and charges it up" },
	} },
	{ id = "Corpsman", title = "CORPSMAN", line = "Keeps the squad on its feet.", rows = {
		{ icon = "crosshairs", word = "UNDERTOW DRUM GUN", line = "Much steadier shots" },
		{ icon = "person-wave", word = "LIFESAVER", line = "Gets friends up twice as fast" },
		{ icon = "heart-pulse", word = "AID STATION", line = "Put it down: it heals everyone near it" },
	} },
	{ id = "Scout", title = "SCOUT", line = "Sees everything. Calls the sky.", rows = {
		{ icon = "crosshairs", word = "SKIPPER PISTOL", line = "Hits a third harder" },
		{ icon = "clock", word = "AIR CONTACT", line = "Guardian and air strikes come back sooner" },
		{ icon = "eye", word = "SENSOR", line = "Shows enemies through walls" },
	} },
})
function ShopRules.item(id: string): any
	for _, list in { ShopRules.ITEMS, ShopRules.GUNS, ShopRules.GEAR, ShopRules.CLASSES } :: { any } do
		for _, item in list do
			if item.id == id then
				return item
			end
		end
	end
	error(`the shop has no {id}`)
end

-- What it costs, once. nil: everybody has it.
function ShopRules.price(id: string): { points: number, xenite: number }?
	local turret, strike, gun = TurretRules.KINDS[id], StrikeRules.KINDS[id], Arsenal.GUNS[id]
	local once = if turret then turret.price elseif gun then gun.price else nil
	return if once then { points = once, xenite = 0 } elseif strike then strike.unlock else nil
end

-- The player attribute that says it is yours (DataService). nil: everybody has it.
function ShopRules.attribute(id: string): string?
	return if TurretRules.KINDS[id] then "Owns" .. id elseif StrikeRules.KINDS[id] then id .. "Run" else nil
end

-- What is still missing.
function ShopRules.short(points: number, xenite: number, price: { points: number, xenite: number }): (number, number)
	return math.max(0, price.points - math.floor(points)), math.max(0, price.xenite - xenite)
end

function ShopRules.number(n: number): string -- 1200 is 1,200
	local s = tostring(math.floor(n))
	return if #s > 3 then s:sub(1, -4) .. "," .. s:sub(-3) else s
end

return table.freeze(ShopRules)
