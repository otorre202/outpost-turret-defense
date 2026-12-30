--!strict
-- What an open menu does to the game: the local attribute Menu says there is one (the gun, the turret slots and the visor go by it), and
-- alone the mission waits (RunRules.mayPause, owner 2026-12-24); GameState.Paused is the server's word for that. Shared by the wrist menu
-- and the settings, so going from one to the other lets nothing move in between.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local RunRules = require(Shared:WaitForChild("Rules"):WaitForChild("RunRules"))

local MenuHold = {}
local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("GameState")
local open: { [string]: boolean } = {}

local function sync()
	local any = next(open) ~= nil
	player:SetAttribute("Menu", if any then true else nil)
	local want = any and player:GetAttribute("Aboard") == false and RunRules.mayPause(#Players:GetPlayers())
	if (state:GetAttribute("Paused") == true) ~= want and (any or RunRules.mayPause(#Players:GetPlayers())) then
		Net.fire("SetPaused", want)
	end
end

function MenuHold.set(name: string, on: boolean)
	open[name] = if on then true else nil
	if on then
		sync()
	else
		task.defer(sync) -- another one may open right now
	end
end

for _, signal in { Players.PlayerAdded, Players.PlayerRemoving, state:GetAttributeChangedSignal("Paused") } :: { any } do
	signal:Connect(function()
		if next(open) then
			task.defer(sync)
		end
	end)
end

return MenuHold
