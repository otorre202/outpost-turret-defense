--!strict
-- Which class you are (ClassRules): picked aboard, kept in the save, shown as the player attribute Class (DataService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ClassRules = require(Shared:WaitForChild("Rules"):WaitForChild("ClassRules"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local DropService = require(script.Parent:WaitForChild("DropService"))
local LoadoutService = require(script.Parent:WaitForChild("LoadoutService"))

local ClassService = {}

function ClassService:Start()
	Net.on("PickClass", { "string" }, function(player, name)
		if not ClassRules.CLASSES[name] or not DropService.aboard(player) or not DataService.get(player) then
			return
		end
		DataService.update(player, function(d)
			d.Class = name
		end)
		LoadoutService.refill(player) -- some guns hold more in its hands
	end, 4)
end

return ClassService
