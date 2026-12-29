--!strict
local Footfall = {}
local M = Enum.Material
local floors = {
	[M.Metal] = "Deck", [M.DiamondPlate] = "Deck", [M.CorrodedMetal] = "Deck", [M.Foil] = "Deck",
	[M.Sand] = "Sand", [M.Ground] = "Sand", [M.Grass] = "Sand", [M.LeafyGrass] = "Sand", [M.Sandstone] = "Sand",
	[M.Mud] = "Wet", [M.Water] = "Wet",
}

function Footfall.cue(material: Enum.Material, left: boolean): string?
	if material == M.Air then return nil end
	return (floors[material] or "Hard") .. (if left then "L" else "R")
end

function Footfall.advance(phase: number, distance: number, stance: string): (number, boolean)
	-- Ignore teleport corrections. Walking matches the viewmodel's half-cycle.
	if distance > 4 or distance < 0 then return 0, false end
	local stride = if stance == "run" then 5.85 elseif stance == "crouch" then 3.95 else math.pi / 0.63
	local nextPhase = phase + distance / stride
	return nextPhase % 1, nextPhase >= 1
end
return table.freeze(Footfall)
