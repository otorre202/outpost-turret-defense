--!strict
-- What a player sets up for themselves, kept in their save. Where their phone buttons are (TouchRules), and what they
-- see through: depth of field and the wear on the visor (Outpost/Visor). Look.Music: the score, on or off (OutpostSound).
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
	Net.on("SaveLook", { "string", "boolean" }, function(player, key, on)
		if key == "Blur" or key == "Marks" or key == "Music" then
			DataService.update(player, function(d)
				d.Look[key] = on
			end)
		end
	end, 4)
end

return SettingsService
