--!strict
-- The Long Watch exists for you only while you are in it: it hangs over the map, and from the beach you could look up
-- and see it. And its indoor light: aboard, the map's sun and haze are off and the room's own lamps do the work.
-- This client only. Drop.client calls off() before it reads the map's light, so a drop never starts from the
-- ship's values. Judge changes in a playtest: Studio Edit keeps the haze, and draws no lamps on low graphics.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local CinematicGrade = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("CinematicGrade"))

local ShipLight = {}
local player = Players.LocalPlayer
local ROOM = table.clone(CinematicGrade.INDOORS)
ROOM.ExposureCompensation = Lighting.ExposureCompensation + CinematicGrade.INDOOR_EXPOSURE

local kept: { [string]: any }? = nil
local keptHaze: { number }? = nil

function ShipLight.on()
	if kept then
		return
	end
	local was: { [string]: any } = {}
	for k, v in ROOM do
		was[k] = (Lighting :: any)[k];
		(Lighting :: any)[k] = v
	end
	kept = was
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		keptHaze = { air.Density, air.Haze }
		air.Density, air.Haze = 0, 0
	end
end

function ShipLight.off()
	if not kept then
		return
	end
	for k, v in kept do
		(Lighting :: any)[k] = v
	end
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air and keptHaze then
		air.Density, air.Haze = keptHaze[1], keptHaze[2]
	end
	kept, keptHaze = nil, nil
end

local ship: Instance? = nil
-- Shows or hides the ship on this client. PodRide needs it for the boarding, then lets it go.
function ShipLight.present(on: boolean): Instance?
	if ship then
		ship.Parent = if on then Workspace else nil
	end
	return ship
end

local function sync()
	local aboard, dropping = player:GetAttribute("Aboard") == true, player:GetAttribute("Dropping") == true
	if aboard then
		ShipLight.present(true)
	elseif not dropping then
		ShipLight.present(false)
	end
	if ship and ship:GetAttribute("OwnLight") and aboard and not dropping then
		ShipLight.on()
	else
		ShipLight.off()
	end
end
-- deferred: the server changes both at once, and between the two you are neither aboard nor dropping
for _, name in { "Aboard", "Dropping" } do
	player:GetAttributeChangedSignal(name):Connect(function()
		task.defer(sync)
	end)
end
task.spawn(function()
	ship = Workspace:WaitForChild("LongWatch", 60) -- the ship can arrive after this script
	sync()
end)

return ShipLight
