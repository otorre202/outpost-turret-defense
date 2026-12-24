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
	Weapons: { PlasmaMG: { Damage: number, FireRate: number, Ammo: number, Reload: number } },
	Loadout: { [string]: string }, -- slot -> gun, as picked at the Gun Locker (Arsenal); empty: Arsenal.START
	Turrets: { [string]: { [string]: number } }, -- workshop levels (TurretRules.SHOP)
	Armor: { Durability: number, Current: number },
	Purchases: { [string]: boolean },
	Touch: { [string]: { number } }, -- phone buttons they moved (TouchRules)
	Look: { Blur: boolean, Marks: boolean, Music: boolean }, -- depth of field, the wear on the visor, the score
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
	Weapons = table.freeze({ PlasmaMG = table.freeze({ Damage = 0, FireRate = 0, Ammo = 0, Reload = 0 }) }),
	Loadout = table.freeze({}),
	Turrets = table.freeze({ LaserGun = table.freeze({ Damage = 0, Health = 0, Recall = 0 }), Guardian = table.freeze({ Damage = 0, Health = 0, Recall = 0 }) }),
	Armor = table.freeze({ Durability = 0, Current = 0 }),
	Purchases = table.freeze({}),
	Touch = table.freeze({}),
	Look = table.freeze({ Blur = true, Marks = true, Music = true }),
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

return ProfileTemplate
