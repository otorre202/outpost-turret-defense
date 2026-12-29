--!strict
-- Puts the suit's color and the title you wear on your body, for everybody to see (UnlockRules, Shared/Looks). What may be worn is
-- decided where it is saved: SettingsService and DataService.mirror. The gun's light and the kill effect are drawn by the clients.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Looks = require(Shared:WaitForChild("Looks"))
local UnlockRules = require(Shared:WaitForChild("Rules"):WaitForChild("UnlockRules"))

local WearService = {}

local function wear(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then
		return
	end
	Looks.suit(character, UnlockRules.worn(player, "Suit"))
	local title = UnlockRules.worn(player, "Title")
	humanoid.DisplayName = if title then `{string.upper(title.id)}  {player.DisplayName}` else player.DisplayName
end

function WearService:Start()
	local function join(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid", 10)
			wear(player)
		end)
		for _, kind in { "Suit", "Title" } do
			player:GetAttributeChangedSignal("Worn" .. kind):Connect(function()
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
