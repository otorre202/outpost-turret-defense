--!strict
-- The Armory: every gun with what it is good and bad at, bought once and kept, and its own three upgrades (ShopFrame, ShopRules, GunRules);
-- and the two grenades everybody has, with theirs. The server decides (Unlock, PickGun, UpgradeGun, UpgradeTurret). build returns what opens it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local GunRules = require(Shared:WaitForChild("Rules"):WaitForChild("GunRules"))
local ShopRules = require(Shared.Rules:WaitForChild("ShopRules"))
local TurretRules = require(Shared.Rules:WaitForChild("TurretRules"))
local ShopFrame = require(script.Parent:WaitForChild("ShopFrame"))

local ArmoryMenu = {}
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")

function ArmoryMenu.build(sheet: StyleSheet, aboard: () -> boolean): () -> ()
	local watch = { "Primary", "Secondary", "Launcher" }
	for id, gun in Arsenal.GUNS do
		table.insert(watch, "Owns" .. id)
		for _, stat in gun.lines do
			table.insert(watch, id .. stat)
		end
	end
	local items = table.clone(ShopRules.GUNS) :: { any }
	for _, gear in ShopRules.GEAR do
		table.insert(items, gear)
		for _, info in gear.stats do
			table.insert(watch, TurretRules.SHOP[gear.id].word .. info.stat)
		end
	end
	local shop = ShopFrame.new({
		name = "Armory", order = 34, title = "ARMORY", items = items, apart = 3, watch = watch, aboard = aboard, sheet = sheet,
		stations = { "Armory", "Gunsmith", "ArmoryBench" }, picture = 0.62,
		first = function()
			return (player:GetAttribute("Primary") :: string?) or Arsenal.START.Primary
		end,
	})
	shop.judge()
	shop.at(shop.name, { 0, 0, 384, 48, 33 }, { 0, 0, 286, 26, 20 }) -- the button stands beside it
	shop.at(shop.line, { 0, 46, 384, 48, 21 }, { 0, 25, 284, 26, 13 })
	local bars = shop.bars(GunRules.BARS)

	local take = shop.press(shop.side, "Take", ShopFrame.GOLD, function()
		(remotes:WaitForChild("PickGun") :: RemoteEvent):FireServer(shop.chosen.id, Arsenal.GUNS[shop.chosen.id].slot)
	end)
	shop.at(take, { 396, 4, 188, 82 }, { 294, 1, 124, 46 })
	local word = shop.text(take, "Word", ShopFrame.DISPLAY, ShopFrame.INK, "")
	shop.at(word, { 0, 0, 188, 82, 28 }, { 0, 0, 124, 46, 17 })
	local sell = shop.sell(function()
		(remotes:WaitForChild("Unlock") :: RemoteEvent):FireServer(shop.chosen.id)
	end)

	local better = shop.box(shop.side, "Better")
	shop.at(better, { 0, 160, 584, 280 }, { 0, 82, 418, 118 })
	local rows = {} :: { [string]: { frame: Frame, sets: { any } } } -- each gun has its own three
	local picks = {} :: { { id: string, slot: string, button: TextButton, word: TextLabel } }
	for id, gun in Arsenal.GUNS do
		local frame, sets = shop.box(better, id), {}
		shop.at(frame, { 0, 0, 584, 280 }, { 0, 0, 418, 118 })
		for i, stat in gun.lines do
			local info = ShopRules.GUN_STATS[stat]
			sets[i] = shop.upgrade(frame, { stat = stat, word = info.word, icon = info.icon }, { 0, (i - 1) * 94, 584, 86 }, { 0, (i - 1) * 40, 418, 37 }, GunRules.MAX, function()
				(remotes:WaitForChild("UpgradeGun") :: RemoteEvent):FireServer(id, stat)
			end)
		end
		if gun.also then -- it fits in two slots: you say which
			for i, slot in { gun.slot, gun.also } do
				local b = shop.press(frame, slot, ShopFrame.GOLD, function()
					(remotes:WaitForChild("PickGun") :: RemoteEvent):FireServer(id, slot)
				end)
				shop.at(b, { 0, (i - 1) * 100, 584, 88 }, { 0, (i - 1) * 60, 418, 54 })
				local say = shop.text(b, "Word", ShopFrame.DISPLAY, ShopFrame.INK, "")
				shop.at(say, { 0, 0, 584, 88, 28 }, { 0, 0, 418, 54, 17 })
				table.insert(picks, { id = id, slot = slot, button = b, word = say })
			end
		end
		rows[id] = { frame = frame, sets = sets }
	end

	for _, gear in ShopRules.GEAR do
		local frame, sets = shop.box(better, gear.id), {}
		shop.at(frame, { 0, 0, 584, 280 }, { 0, 0, 418, 118 })
		for i, info in gear.stats do
			sets[i] = shop.upgrade(frame, info, { 0, (i - 1) * 94, 584, 86 }, { 0, (i - 1) * 40, 418, 37 }, TurretRules.MAX_LEVEL, function()
				(remotes:WaitForChild("UpgradeTurret") :: RemoteEvent):FireServer(gear.id, info.stat)
			end)
		end
		rows[gear.id] = { frame = frame, sets = sets }
	end

	local function owns(id: string): boolean
		return player:GetAttribute("Owns" .. id) == true
	end
	local function with(id: string): boolean
		for _, slot in Arsenal.SLOTS do
			if player:GetAttribute(slot) == id then
				return true
			end
		end
		return false
	end
	local function choice(b: TextButton, say: TextLabel, held: boolean, words: string)
		b.BackgroundColor3, b.AutoButtonColor, b.Interactable = if held then ShopFrame.RAISED else ShopFrame.GOLD, not held, not held
		say.Text, say.TextColor3 = words, if held then ShopFrame.GREEN else ShopFrame.INK
	end
	shop.refresh = function()
		local points = shop.num("Points")
		for _, item in ShopRules.GUNS do
			local tile, cost, yours = shop.tiles[item.id], ShopRules.price(item.id), owns(item.id)
			local held = with(item.id)
			tile.price.Visible, tile.own.Visible, tile.gem.Visible = not yours, yours, false
			tile.own.Text, tile.own.TextColor3 = if held then "WITH YOU" else "YOURS", if held then ShopFrame.GREEN else ShopFrame.PALE
			if cost then
				tile.amount(cost.points, if points >= cost.points then ShopFrame.GOLD else ShopFrame.MUTED)
			end
		end
		for _, gear in ShopRules.GEAR do
			local tile = shop.tiles[gear.id]
			tile.price.Visible, tile.own.Visible, tile.own.Text, tile.own.TextColor3 = false, true, "WITH YOU", ShopFrame.GREEN
		end
		local item = shop.chosen :: any
		local id: string = item.id
		for other, row in rows do
			row.frame.Visible = other == id
		end
		if item.stats then
			shop.facts(item.pro, item.con)
			sell(nil)
			bars(nil)
			better.Visible, take.Visible = true, false
			for i, info in item.stats do
				local level = shop.num(TurretRules.SHOP[id].word .. info.stat)
				rows[id].sets[i](level, TurretRules.MAX_LEVEL, TurretRules.stat(info.stat, level, id) .. info.unit, TurretRules.stat(info.stat, level + 1, id) .. info.unit, TurretRules.price(level, id))
			end
			return
		end
		local gun, yours = Arsenal.GUNS[id], owns(id)
		local held = with(id)
		shop.facts(item.pro, item.con)
		sell(if yours then nil else ShopRules.price(id))
		better.Visible, take.Visible = yours, yours and not gun.also
		choice(take, word, held, if held then "WITH YOU" else "TAKE IT")
		for _, p in picks do
			local here = player:GetAttribute(p.slot) == p.id
			choice(p.button, p.word, here, if here then `{p.slot:upper()}: WITH YOU` else `TAKE IT AS {p.slot:upper()}`)
		end
		local levels, most = {}, {}
		for i, stat in gun.lines do
			local level = GunRules.level(player, id, stat)
			levels[stat], most[stat] = level, GunRules.MAX
			rows[id].sets[i](level, GunRules.MAX, ShopRules.gunStat(id, stat, level), ShopRules.gunStat(id, stat, level + 1), GunRules.cost(level), 0)
		end
		bars(GunRules.bars(id, levels), GunRules.bars(id, most))
	end
	for _, slot in Arsenal.SLOTS do -- bought or taken
		player:GetAttributeChangedSignal(slot):Connect(function()
			local id = player:GetAttribute(slot)
			if type(id) == "string" then
				shop.joy(id)
			end
		end)
	end
	return shop.toggle
end

return ArmoryMenu
