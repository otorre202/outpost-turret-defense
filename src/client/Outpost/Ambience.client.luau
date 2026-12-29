--!strict
-- What you hear of the rest of the planet while you are out on it: gusts of wind and, far off, the war. Never the same twice or on a beat.
-- When your own fight goes quiet, theirs comes through: more of it, with rifles and something big going over.
-- The booms belong to what you see go up: War. The steady part, wind and surf, is OutpostSound's and Surf's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Takes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Takes"))
local player = Players.LocalPlayer

-- Pro Sound Effects. away: studs to where it comes from, in a direction of its own.
local GUST = { away = 40, volume = 0.6, pitch = 0.8, set = Takes.new({ -- Whoosh By Howling Wind Light Rumbling 1, 2, 4, 7 and 12
	{ id = 9120697823, loud = 0.187 }, { id = 9120697819, loud = 0.15 }, { id = 9120697985, loud = 0.124 }, { id = 9120698183, loud = 0.147 }, { id = 9120698415, loud = 0.178 },
}) }

local RIFLES = { away = 110, volume = 2.6, pitch = 0.72, set = Takes.new({ -- the Barrett of GunSound, low: a burst somewhere behind the hills
	{ id = 9118173739, loud = 0.167 }, { id = 9118173988, loud = 0.141 }, { id = 9118173992, loud = 0.148 },
	{ id = 9118173999, loud = 0.169 }, { id = 9118174272, loud = 0.149 }, { id = 9118174539, loud = 0.194 },
}) }
local OVER = { away = 70, volume = 2.6, pitch = 0.6, set = Takes.new({ { id = 9114344096, loud = 0.2 }, { id = 9114428742, loud = 0.2 } }) } -- Energy Presence 6 and Fireball Whoosh By 1, low
local LULL = 3 -- seconds without a shot
local shot = 0
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TracerShot").OnClientEvent:Connect(function()
	shot = os.clock()
end)

while true do
	local start = os.clock()
	local calm, soon = 7 + 12 * math.random(), 1.5 + 3 * math.random() -- seconds to the next one: in a fight, in a lull
	repeat
		task.wait(0.25)
		local waited = os.clock() - start
	until waited > calm or waited > soon and os.clock() - shot > LULL
	local lull = os.clock() - shot > LULL
	local camera = Workspace.CurrentCamera
	if camera and player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping") and not player:GetAttribute("Riding") then
		local pick = math.random()
		local one = if lull then (if pick < 0.5 then RIFLES elseif pick < 0.65 then OVER else GUST) else GUST
		local way = CFrame.Angles(0, math.random() * 2 * math.pi, 0).LookVector
		for _ = 1, if one == RIFLES then math.random(3, 7) else 1 do
			Takes.play(one.set, { at = camera.CFrame.Position + way * one.away, bus = "Environmental", volume = one.volume, pitch = one.pitch, spread = 0.1 })
			if one == RIFLES then
				task.wait(0.11 + 0.05 * math.random())
			end
		end
	end
end
