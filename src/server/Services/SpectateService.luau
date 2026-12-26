--!strict
-- Whoever is aboard while others fight sees them on the lobby's screen (Outpost/Spectate.client). The beachhead is over a thousand studs
-- from the ship, further than streaming reaches, so meanwhile they get it as a second place to load.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SpectateService = {}

function SpectateService:Start()
	local state = ReplicatedStorage:WaitForChild("GameState")
	local spot = Instance.new("Part")
	spot.Name, spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch, spot.Transparency = "SpectateSpot", true, false, false, false, 1
	spot.Size, spot.Position, spot.Parent = Vector3.one, Vector3.new(0, 6, -50), Workspace
	local given: { [Player]: true } = {}
	local function look()
		local fight = state:GetAttribute("QA_Watch") == true -- QA only: a stand-in on the beach
		for _, player in Players:GetPlayers() do
			fight = fight or player:GetAttribute("Haul") ~= nil
		end
		for _, player in Players:GetPlayers() do
			local want = fight and player:GetAttribute("Aboard") == true
			if want and not given[player] then
				given[player] = true
				player:AddReplicationFocus(spot)
			elseif not want and given[player] then
				given[player] = nil
				player:RemoveReplicationFocus(spot)
			end
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		given[player] = nil
	end)
	task.spawn(function()
		while true do
			look()
			task.wait(1)
		end
	end)
end

return SpectateService
