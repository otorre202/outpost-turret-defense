--!strict
-- What a player sets up for themselves, kept in their save. So far: where their phone buttons are (TouchRules).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent:WaitForChild("DataService"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TouchRules = require(Shared:WaitForChild("Rules"):WaitForChild("TouchRules"))

local SettingsService = {}

function SettingsService:Start()
	Net.on("SaveTouch", { "table" }, function(player, asked)
		local saved = TouchRules.clean(asked)
		if saved then
			DataService.update(player, function(d)
				d.Touch = saved
			end)
		end
	end, 2)
end

return SettingsService
