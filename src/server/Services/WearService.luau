--!strict
-- Puts the suit you own (Shared/SuitKit) on your body, for everybody to see.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArmorRules = require(Shared:WaitForChild("Rules"):WaitForChild("ArmorRules"))
local SuitKit = require(Shared:WaitForChild("SuitKit"))

local WearService = {}

local function wear(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then
		return
	end
	SuitKit.wear(character, ArmorRules.shown(player))
end

function WearService:Start()
	local function join(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid", 10)
			wear(player)
		end)
		for _, name in { "SuitTier", "SuitShown" } do
			player:GetAttributeChangedSignal(name):Connect(function()
				wear(player)
			end)
		end
		wear(player)
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		task.spawn(join, player)
	end
end

return WearService
