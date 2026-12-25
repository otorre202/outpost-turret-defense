--!strict
-- The Turret Workshop: turrets and air support, each bought once and kept, and what makes them better (ShopFrame, ShopRules).
-- The server decides every purchase (Unlock, UpgradeTurret).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ShopRules = require(Shared:WaitForChild("Rules"):WaitForChild("ShopRules"))
local TurretRules = require(Shared.Rules:WaitForChild("TurretRules"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any
local ShopFrame = require(script.Parent:WaitForChild("ShopFrame"))
local TurretSlots = require(script.Parent:WaitForChild("TurretSlots"))

local WorkshopMenu = {}
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local GOLD, MUTED = ShopFrame.GOLD, ShopFrame.MUTED

-- aboard: whether you are on the ship and not in a pod.
function WorkshopMenu.build(sheet: StyleSheet, aboard: () -> boolean)
	local watch = {}
	for _, item in ShopRules.ITEMS do
		table.insert(watch, ShopRules.attribute(item.id)) -- nil adds nothing
		for _, info in if item.shop then ShopRules.STATS else {} do
			table.insert(watch, TurretRules.SHOP[item.shop :: string].word .. info.stat)
		end
	end
	local shop = ShopFrame.new({ name = "Workshop", order = 32, title = "TURRET WORKSHOP", items = ShopRules.ITEMS :: any, apart = 4, stations = { "TurretWorkshop" }, watch = watch, aboard = aboard, sheet = sheet })
	local sell = shop.sell(function()
		(remotes:WaitForChild("Unlock") :: RemoteEvent):FireServer(shop.chosen.id)
	end)
	local mine, say = shop.yours(shop.side, { 0, 190, 584, 170 }, { 0, 88, 418, 100 }) -- yours, and there is nothing to make better
	local better = shop.box(shop.side, "Better") -- yours, and it can get better
	shop.at(better, { 0, 160, 584, 280 }, { 0, 82, 418, 118 })
	local lines = {}
	for i, info in ShopRules.STATS do
		lines[i] = shop.upgrade(better, info, { 0, (i - 1) * 94, 584, 86 }, { 0, (i - 1) * 40, 418, 37 }, TurretRules.MAX_LEVEL, function()
			(remotes:WaitForChild("UpgradeTurret") :: RemoteEvent):FireServer((shop.chosen :: any).shop, info.stat)
		end)
	end

	local function owns(id: string): boolean
		local attribute = ShopRules.attribute(id)
		return attribute == nil or player:GetAttribute(attribute) == true
	end
	shop.refresh = function()
		local points, xenite = shop.num("Points"), shop.num("Xenite")
		for _, item in ShopRules.ITEMS do
			local tile, cost, yours = shop.tiles[item.id], ShopRules.price(item.id), owns(item.id)
			tile.own.Visible, tile.price.Visible = yours, not yours
			if cost then
				local a, b = ShopRules.short(points, xenite, cost)
				tile.amount(cost.points, if a + b == 0 then GOLD else MUTED)
				tile.gems(cost.xenite, ShopFrame.EDGE)
				tile.gem.Visible = cost.xenite > 0
			end
		end
		local item = shop.chosen :: ShopRules.Item
		local cost, yours, kind = ShopRules.price(item.id), owns(item.id), item.shop
		shop.facts(item.best, item.time)
		sell(if yours then nil else cost)
		mine.Visible, better.Visible = yours and kind == nil, yours and kind ~= nil
		if yours and kind then
			for i, info in ShopRules.STATS do
				local level = shop.num(TurretRules.SHOP[kind].word .. info.stat)
				lines[i](level, TurretRules.MAX_LEVEL, TurretRules.stat(info.stat, level, kind) .. info.unit, TurretRules.stat(info.stat, level + 1, kind) .. info.unit, TurretRules.price(level, kind))
			end
		elseif yours then
			say("IT'S YOURS!", if H.inputMode() == "KeyboardMouse" then `On the planet, press {TurretSlots.KEYS[item.id].Name} to call it` elseif H.inputMode() == "Gamepad" then `On the planet, press {H.padWord(TurretSlots.PADS[item.id])} to call it` else "On the planet, tap its picture to call it")
		end
	end
	for _, item in ShopRules.ITEMS do
		local attribute = ShopRules.attribute(item.id)
		if attribute then
			player:GetAttributeChangedSignal(attribute):Connect(function()
				shop.joy(item.id)
			end)
		end
	end
end

return WorkshopMenu
