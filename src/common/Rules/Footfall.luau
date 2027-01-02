--!strict
-- When a boot comes down, and on what. Pure; how it sounds: client/Outpost/Boots.
local Footfall = {}
local M = Enum.Material
local FLOORS: { [Enum.Material]: string } = { -- anything else is hard: Rock
	[M.Metal] = "Deck", [M.DiamondPlate] = "Deck", [M.CorrodedMetal] = "Deck", [M.Foil] = "Deck",
	[M.Sand] = "Sand", [M.Ground] = "Dirt", [M.Grass] = "Grass", [M.LeafyGrass] = "Grass",
	[M.Mud] = "Wet", [M.Water] = "Wet",
}
Footfall.SURFACES = { "Deck", "Sand", "Dirt", "Grass", "Rock", "Wet" }

function Footfall.surface(material: Enum.Material): string?
	return if material == M.Air then nil else FLOORS[material] or "Rock"
end

function Footfall.advance(phase: number, distance: number, stance: string): (number, boolean)
	-- Ignore teleport corrections. Walking matches the viewmodel's half-cycle.
	if distance > 4 or distance < 0 then return 0, false end
	local stride = if stance == "run" then 5.85 elseif stance == "crouch" then 3.95 else math.pi / 0.63
	local nextPhase = phase + distance / stride
	return nextPhase % 1, nextPhase >= 1
end
return table.freeze(Footfall)
