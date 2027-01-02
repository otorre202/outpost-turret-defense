--!strict
-- One step of an armored soldier: the heel comes down with his weight, the ground answers, the toe rolls off it a moment later, and his
-- kit moves. Each pace has its own: a walk rolls, a run slams and is off again, a crouch only feels for the ground. Yours: Movement.
-- The others': Squadmates.
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local Boots = {}
type Pace = { heel: string, loud: number, roll: number, toe: number, kit: number } -- roll: seconds from heel to toe; toe, kit: against the heel
local PACES: { [string]: Pace } = {
	stand = { heel = "Step", loud = 0.6, roll = 0.11, toe = 0.8, kit = 0.3 },
	run = { heel = "Step", loud = 0.88, roll = 0.055, toe = 0.8, kit = 0.42 },
	crouch = { heel = "Toe", loud = 0.75, roll = 0.16, toe = 0.6, kit = 0.12 },
}

-- surface: Footfall.surface. at: where, for somebody else's. loud: on top of the pace's own.
function Boots.step(surface: string, pace: string, left: boolean, at: BasePart?, loud: number)
	local p = PACES[pace] or PACES.stand
	local gain = p.loud * loud * (if left then 1 else 0.92) -- nobody walks evenly
	SoundRecipes.play(p.heel .. surface, at, gain)
	task.delay(p.roll, SoundRecipes.play, "Toe" .. surface, at, gain * p.toe)
	if left or pace == "run" then
		task.delay(0.035, SoundRecipes.play, if left then "Webbing" else "Pack", at, gain * p.kit)
	end
end

-- Down from a jump or a ledge, one boot just after the other. hard: 1 is an ordinary jump.
function Boots.land(surface: string, at: BasePart?, hard: number)
	SoundRecipes.play("Step" .. surface, at, 0.85 * hard)
	task.delay(0.045, SoundRecipes.play, "Step" .. surface, at, 0.6 * hard)
	task.delay(0.12, SoundRecipes.play, "Toe" .. surface, at, 0.6 * hard)
	SoundRecipes.play("Brace", at, 0.7 * hard)
end

-- A run that stops: the boots dig in.
function Boots.stop(surface: string, at: BasePart?, loud: number)
	SoundRecipes.play("Toe" .. surface, at, 0.8 * loud)
	task.delay(0.09, SoundRecipes.play, "Step" .. surface, at, 0.35 * loud)
	task.delay(0.1, SoundRecipes.play, "Webbing", at, 0.2 * loud)
end

return Boots
