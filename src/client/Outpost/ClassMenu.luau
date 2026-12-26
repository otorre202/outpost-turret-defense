--!strict
-- Choose your class (ClassRules): the four soldiers as pictures, what each is good at, one button (ShopFrame). All of them are free and you
-- can change any time aboard. Opens at the locker by the pods, and from the HUD's Class button. The server decides (PickClass).
-- build returns what opens it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudIcons = require(Shared:WaitForChild("Config"):WaitForChild("HudIcons"))
local Net = require(Shared:WaitForChild("Net"))
local ShopRules = require(Shared:WaitForChild("Rules"):WaitForChild("ShopRules"))
local ShopFrame = require(script.Parent:WaitForChild("ShopFrame"))

local ClassMenu = {}
local player = Players.LocalPlayer

function ClassMenu.build(sheet: StyleSheet, aboard: () -> boolean): () -> ()
	local shop = ShopFrame.new({
		name = "Class", order = 36, title = "CHOOSE YOUR CLASS", items = ShopRules.CLASSES :: any, apart = 4, watch = { "Class" }, aboard = aboard, sheet = sheet,
		stations = { "WeaponsLocker" },
		first = function()
			return (player:GetAttribute("Class") :: string?) or ShopRules.CLASSES[1].id
		end,
	})
	shop.at(shop.name, { 0, 0, 384, 48, 38 }, { 0, 0, 286, 26, 22 }) -- the button stands beside it
	shop.at(shop.line, { 0, 50, 384, 60, 22 }, { 0, 26, 284, 34, 14 })
	shop.noFacts()
	local take = shop.press(shop.side, "Take", ShopFrame.GOLD, function()
		Net.fire("PickClass", shop.chosen.id)
	end)
	shop.at(take, { 396, 4, 188, 92 }, { 294, 1, 124, 50 })
	local word = shop.text(take, "Word", ShopFrame.DISPLAY, ShopFrame.INK, "")
	shop.at(word, { 0, 0, 188, 92, 28 }, { 0, 0, 124, 50, 17 })

	-- its gun, its strength, its gadget
	local rows = {}
	for i = 1, 3 do
		local f = shop.box(shop.side, "Row" .. i, ShopFrame.RAISED, 10)
		shop.at(f, { 0, 122 + (i - 1) * 106, 584, 98 }, { 0, 64 + (i - 1) * 46, 418, 42 })
		local icon, title, what = shop.icon(f, "check", ShopFrame.EDGE), shop.text(f, "Title", ShopFrame.DISPLAY, ShopFrame.PALE, "", true), shop.text(f, "What", ShopFrame.BODY, ShopFrame.GREEN, "", true)
		shop.at(icon, { 18, 24, 50, 50, 46 }, { 9, 8, 26, 26, 24 })
		shop.at(title, { 88, 12, 480, 34, 25 }, { 45, 3, 365, 18, 15 })
		shop.at(what, { 88, 48, 480, 34, 23 }, { 45, 21, 365, 18, 14 })
		rows[i] = { icon = icon, title = title, what = what }
	end

	for _, item in ShopRules.CLASSES do -- its gadget in the corner, to tell them apart
		shop.at(shop.icon(shop.tiles[item.id].button, item.rows[3].icon, ShopFrame.EDGE), { 12, 12, 38, 38, 36 }, { 6, 5, 22, 22, 20 })
	end

	shop.refresh = function()
		local mine = player:GetAttribute("Class")
		for _, item in ShopRules.CLASSES do
			local tile = shop.tiles[item.id]
			tile.price.Visible, tile.own.Visible, tile.own.Text = false, item.id == mine, "YOU"
		end
		local item = shop.chosen :: any
		for i, row in rows do
			local r = item.rows[i]
			HudIcons.show(row.icon, r.icon)
			row.title.Text, row.what.Text = r.word, r.line
		end
		local held = item.id == mine
		take.BackgroundColor3, take.AutoButtonColor, take.Interactable = if held then ShopFrame.RAISED else ShopFrame.GOLD, not held, not held
		word.Text, word.TextColor3 = if held then "THIS IS YOU" else "PICK", if held then ShopFrame.GREEN else ShopFrame.INK
	end
	player:GetAttributeChangedSignal("Class"):Connect(function()
		shop.joy(player:GetAttribute("Class") :: string)
	end)
	task.spawn(function() -- the locker says what it is for
		local station = Workspace:WaitForChild("LongWatch"):WaitForChild("WeaponsLocker", 60)
		local prompt = station and station:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.ActionText = "Choose your class"
		end
	end)
	return shop.toggle
end

return ClassMenu
