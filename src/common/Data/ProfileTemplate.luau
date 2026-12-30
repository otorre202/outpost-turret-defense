--!strict
-- The saved player profile: its default shape and the one-time legacy import.
-- ProfileStore reconciles saved data against TEMPLATE, so new fields get these defaults.
local ProfileTemplate = {}

export type Data = {
	Points: number, -- spendable currency (was "Salvage")
	Score: number, -- lifetime score (was "Points")
	XP: number,
	Level: number,
	TutorialDone: boolean, -- the training deploy is done, or was skipped
	TrainingPaid: boolean, -- its points, paid when it starts
	SeenIntro: boolean, -- set once the first capsule drop has landed (never on leaving mid-drop)
	RunWave: number, -- from the wave game: kept in old saves, no longer used
	BestWave: number,
	Xenite: number, -- planet-only material, banked by extracting
	Streak: number, -- extraction multiplier, 1.0 to 1.5
	BestTime: number, -- longest run in seconds
	CareerPower: number,
	LegacyImported: boolean,
	Weapons: { [string]: { [string]: number } }, -- gun (Arsenal) -> its levels by stat (GunRules); what is missing is 0
	Class: string, -- one of ClassRules.CLASSES
	Loadout: { [string]: string }, -- slot -> gun, as picked at the Gun Locker (Arsenal); what is missing: Arsenal.START
	Turrets: { [string]: { [string]: number } }, -- levels of what TurretRules.SHOP sells: the turret, the Guardian, the grenades
	Armor: { Durability: number, Current: number },
	Purchases: { [string]: boolean }, -- bought for good: StrafeRun, BombRun, turrets by their name in TurretRules.KINDS, guns by theirs in Arsenal.GUNS
	Touch: { [string]: { number } }, -- phone buttons they moved or resized (TouchRules)
	Suit: { Tier: number, Shown: number }, -- the best one they own and the one they look like, 0: the best (ArmorRules)
	Worn: { [string]: string }, -- the looks a level opened that you have on (UnlockRules); "": the usual one
	Look: { [string]: boolean }, -- Blur: depth of field. Marks: the wear on the visor. Music: the score. Third: over the shoulder; Left: the left one; Close: aim in first person
}

ProfileTemplate.TEMPLATE = table.freeze({
	Points = 0,
	Score = 0,
	XP = 0,
	Level = 1,
	TutorialDone = false,
	TrainingPaid = false,
	SeenIntro = false,
	RunWave = 0,
	BestWave = 0,
	Xenite = 0,
	Streak = 1,
	BestTime = 0,
	CareerPower = 0,
	LegacyImported = false,
	Weapons = table.freeze({}),
	Class = "Raider",
	Loadout = table.freeze({}),
	Turrets = table.freeze({ LaserGun = table.freeze({ Damage = 0, Health = 0, Recall = 0 }), Guardian = table.freeze({ Damage = 0, Health = 0, Recall = 0 }), Plasma = table.freeze({ Damage = 0, Radius = 0 }), Emp = table.freeze({ Strength = 0, Radius = 0 }) }),
	Armor = table.freeze({ Durability = 0, Current = 0 }),
	Purchases = table.freeze({}),
	Touch = table.freeze({}),
	Suit = table.freeze({ Tier = 1, Shown = 0 }),
	Worn = table.freeze({ Gun = "", Kill = "", Title = "" }),
	Look = table.freeze({ Blur = true, Marks = true, Music = true, Third = false, Left = false, Close = false }),
})

local function count(v: any): number
	if typeof(v) ~= "number" or v ~= v or v == math.huge or v < 0 then
		return 0
	end
	return math.floor(v)
end

-- Old OutpostPlayerState_v1 record: Salvage was the currency, Points the score.
function ProfileTemplate.migrateLegacy(old: { Salvage: number?, Points: number? }): { Points: number, Score: number }
	return { Points = count(old.Salvage), Score = count(old.Points) }
end

-- Adds the legacy values to a profile once. Returns true if it added anything new.
function ProfileTemplate.importLegacy(data: any, old: { Salvage: number?, Points: number? }?): boolean
	if data.LegacyImported then
		return false
	end
	data.LegacyImported = true
	if type(old) ~= "table" then
		return false
	end
	local m = ProfileTemplate.migrateLegacy(old)
	data.Points += m.Points
	data.Score += m.Score
	return true
end

-- Until 2026-12-24 four upgrades counted for all guns at once (Weapons.PlasmaMG). They are gone; what they cost comes back, once.
function ProfileTemplate.refund(data: any): number
	local old, back = data.Weapons.PlasmaMG, 0
	if type(old) ~= "table" then
		return 0
	end
	data.Weapons.PlasmaMG = nil
	for stat, cost in { Damage = 100, FireRate = 100, Ammo = 80, Reload = 80 } do
		for _ = 1, math.min(15, count(old[stat])) do
			back += cost
			cost = math.floor(cost * 1.6)
		end
	end
	data.Points += back
	return back
end

return ProfileTemplate
