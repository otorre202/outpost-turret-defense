--!strict
-- Tells the other players when someone crouches (player attribute Stance; Outpost/Stride poses it), and how far up or down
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
	end, 10)
	Net.on("Dash", { "Vector3", "Vector3" }, function(player, from, to)
		local root = player.Character and player.Character.PrimaryPart
		if not root or player:GetAttribute("Downed") or not ((to - from).Magnitude <= MoveRules.DASH + 8 and (from - root.Position).Magnitude < 60) then -- this way round also rejects NaN
			return
		end
		Perks.dashed(player)
		for _, other in Players:GetPlayers() do
			if other ~= player then
				Net.fireClient(other, "Dashed", player, from, to)
			end
		end
	end, 3)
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
