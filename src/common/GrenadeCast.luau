--!strict
-- What a grenade stops at, for the server and for the line on your own screen: the same question, so the same answer.
-- People and troopers move, so it goes past them; it bursts wide enough. Turrets and gadgets are ours.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local GrenadeRules = require(script.Parent:WaitForChild("Rules"):WaitForChild("GrenadeRules"))
local Shots = require(script.Parent:WaitForChild("Shots"))

local GrenadeCast = {}
GrenadeCast.EYE = Vector3.new(0, 0.68, 0) -- from the middle of the head, as for a shot (OutpostGunnery)

local function params(): RaycastParams
	local list: { Instance } = {}
	for _, name in { "ActiveRobots", "Turrets", "Gadgets" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(list, folder)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return Shots.params(list)
end

-- from: where the hand is. Out of the eye instead when there is a wall in between.
function GrenadeCast.walk(eye: Vector3, from: Vector3, speed: Vector3): (Vector3, Vector3, Vector3, number)
	local ray = params()
	local start = if Workspace:Raycast(eye, from - eye, ray) then eye else from
	local at, normal, time = GrenadeRules.path(start, speed, function(a, way)
		local hit = Workspace:Raycast(a, way, ray)
		if hit then
			return hit.Position, hit.Normal
		end
		return nil, nil
	end)
	return start, at, normal, time
end

return GrenadeCast
