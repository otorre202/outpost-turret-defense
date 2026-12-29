--!strict
-- Tells the other players when someone crouches or slides (player attribute Stance; Outpost/Stride poses it), and how far up or down
-- they look (AimPitch, degrees; GunHold). Looks only:
-- each player moves their own soldier (Outpost/Movement), and nothing here is proof of where they are.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local CameraRules = require(Shared:WaitForChild("Rules"):WaitForChild("CameraRules"))
local MoveRules = require(Shared:WaitForChild("Rules"):WaitForChild("MoveRules"))

local Perks = require(script.Parent:WaitForChild("Perks"))

local StanceService = {}

function StanceService:Start()
	Net.on("Stance", { "string" }, function(player, stance)
		player:SetAttribute("Stance", if MoveRules.POSES[stance] and not player:GetAttribute("Downed") then stance else nil)
		if stance == "slide" then
			Perks.slid(player)
		end
	end, 10)
	Net.on("AimPitch", { "number" }, function(player, degrees)
		player:SetAttribute("AimPitch", CameraRules.pitch(degrees))
	end, 10)
	local function watch(player: Player)
		player.CharacterAdded:Connect(function()
			player:SetAttribute("Stance", nil)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return StanceService
