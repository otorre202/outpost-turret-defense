--!strict
-- What a player sets up for themselves, kept in their save. Where their phone buttons are (TouchRules), and what they
-- see and hear, and what they wear of what their level opened (UnlockRules): the switches in ProfileTemplate's Look (Visor, OutpostSound, GunClient).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent:WaitForChild("DataService"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ProfileTemplate = require(Shared:WaitForChild("Data"):WaitForChild("ProfileTemplate"))
local TouchRules = require(Shared:WaitForChild("Rules"):WaitForChild("TouchRules"))
local UnlockRules = require(Shared.Rules:WaitForChild("UnlockRules"))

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
	Net.on("Wear", { "string", "string" }, function(player, kind, id)
		local d = DataService.get(player)
		if d and UnlockRules.may(kind, id, d.Level) then
			DataService.update(player, function(data)
				data.Worn[kind] = id
			end)
		end
	end, 6)
end

return SettingsService
