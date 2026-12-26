--!strict
-- What a player sets up for themselves, kept in their save. Where their phone buttons are (TouchRules), and what they
-- see and hear: the switches in ProfileTemplate's Look (Visor, OutpostSound, GunClient).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent:WaitForChild("DataService"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ProfileTemplate = require(Shared:WaitForChild("Data"):WaitForChild("ProfileTemplate"))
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
		if ProfileTemplate.TEMPLATE.Look[key] ~= nil then
			DataService.update(player, function(d)
				d.Look[key] = on
			end)
		end
	end, 4)
end

return SettingsService
