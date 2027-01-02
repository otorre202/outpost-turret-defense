--!strict
-- What to do next, under the mission clock, on one line: a picture, a few words, how far along, and what it pays; a timed event has its
-- seconds and a bar that runs out. Amber for the timed ones. A small order you have read folds up to its picture and its count.
-- OutpostUI places it and tells it when to look again.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Look = require(Shared:WaitForChild("Config"):WaitForChild("Look"))
local HudIcons = require(Shared.Config:WaitForChild("HudIcons"))
local RunRules = require(Shared:WaitForChild("Rules"):WaitForChild("RunRules"))
local Holo = require(script.Parent:WaitForChild("Holo"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("GameState")
local GOLD, PALE, RED = Look.AMBER, Look.IVORY, Look.RED
local EVENTS: { [string]: { string } } = {
	Core = { "lightning-bolt", "GET THE PLASMA CORE" }, Gunship = { "rocket", "SHOOT DOWN THE GUNSHIP" },
	Armor = { "rocket", "DESTROY THE TANK" }, Assault = { "shield-check", "STAY ALIVE" }, Boss = { "crosshairs", "DESTROY THE CRAWLER" },
}
local ORDERS: { [string]: { any } } = {
	Trooper = { "crosshairs", "BEAT 3 TROOPERS", RunRules.LANDING, 0 }, Dropship = { "rocket", "SHOOT DOWN A DROPSHIP", RunRules.SHIP, 0 },
	Tank = { "rocket", "DESTROY A TANK", RunRules.TANK, 1 }, 
	MoreTrooper = { "crosshairs", "TAKE OUT 10 MORE", RunRules.TASKS[1].points, 0 }, MoreDropship = { "rocket", "SHOOT DOWN ANOTHER SHIP", RunRules.TASKS[2].points, 0 },
}
local TALL, READ = 32, 6 -- READ: seconds before an order folds up

type Card = { frame: Frame, refresh: () -> () }
return function(parent: Instance): Card
	local holder = Instance.new("Frame")
	holder.Name, holder.Size, holder.BackgroundTransparency, holder.AnchorPoint, holder.Visible, holder.Parent = "Objective", UDim2.fromOffset(0, TALL), 1, Vector2.new(0.5, 0), false, parent
	holder.AutomaticSize = Enum.AutomaticSize.X
	local function build(color: Color3)
		local card, line = Instance.new("Frame"), Instance.new("Frame")
		card.Size, card.AutomaticSize, card.BackgroundTransparency, card.Parent = UDim2.fromScale(0, 1), Enum.AutomaticSize.X, 1, holder
		Holo.plate(card, false, if color == GOLD then GOLD else nil).BackgroundTransparency = 0.62
		local pop = Instance.new("UIScale")
		pop.Parent = card
		line.Name, line.Size, line.AutomaticSize, line.BackgroundTransparency, line.Parent = "Words", UDim2.fromScale(0, 1), Enum.AutomaticSize.X, 1, card
		local row, pad = Instance.new("UIListLayout"), Instance.new("UIPadding")
		row.FillDirection, row.VerticalAlignment, row.SortOrder, row.Padding, row.Parent = Enum.FillDirection.Horizontal, Enum.VerticalAlignment.Center, Enum.SortOrder.LayoutOrder, UDim.new(0, 8), line
		pad.PaddingLeft, pad.PaddingRight, pad.Parent = UDim.new(0, 12), UDim.new(0, 14), line
		local sign = HudIcons.new("rocket", line, color, 0)
		sign.Size, sign.LayoutOrder = UDim2.fromOffset(20, 20), 1
		local function text(font: Font, size: number, tint: Color3, order: number): TextLabel
			local t = Instance.new("TextLabel")
			t.FontFace, t.TextSize, t.TextColor3, t.BackgroundTransparency, t.TextStrokeColor3, t.TextStrokeTransparency = font, size, tint, 1, Look.INK, 0.6
			t.AutomaticSize, t.Size, t.LayoutOrder, t.Parent = Enum.AutomaticSize.XY, UDim2.new(), order, line
			return t
		end
		local word, side, pays, gems = text(Fonts.display(), 14, PALE, 2), text(Fonts.display(), 15, color, 3), text(Fonts.body(), 16, GOLD, 4), text(Fonts.body(), 16, Look.CYAN, 5)
		local bar = Instance.new("Frame")
		bar.BorderSizePixel, bar.BackgroundColor3, bar.AnchorPoint, bar.Position, bar.Parent = 0, color, Vector2.new(0, 1), UDim2.new(0, 12, 1, 0), card
		return {
			card = card, pop = pop, word = word, pays = pays,
			show = function(icon: string, words: string, points: number, xenite: number, note: string, noteColor: Color3, share: number)
				HudIcons.show(sign, icon)
				word.Text, pays.Text, side.Text, side.TextColor3 = words, "+" .. points, note, noteColor
				side.Visible, gems.Visible, gems.Text = note ~= "", xenite > 0, `+{xenite} XENITE`
				bar.Size = UDim2.new(share, -24 * share, 0, 2)
			end,
		}
	end
	local hot, cool = build(GOLD), build(PALE)
	local was: string? = nil -- the event or order it shows
	local since = 0

	local function refresh()
		local kind = player:GetAttribute("Intercept") :: string?
		local time = (state:GetAttribute("RunTime") :: number?) or 0
		local down = player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping") and player:GetAttribute("Haul") ~= nil
		local phase = state:GetAttribute("Phase")
		local id: string? = nil
		if down and kind and EVENTS[kind] then
			local it, pay = EVENTS[kind], RunRules.EVENTS[kind]
			local left = math.max(0, ((player:GetAttribute("InterceptEnd") :: number?) or 0) - time)
			id = kind
			hot.show(it[1], it[2], pay.points, pay.xenite, `{left} s`, if left <= 10 then RED else PALE, math.clamp(left / pay.seconds, 0, 1))
		elseif down and phase == "OnPlanet" then
			local order = player:GetAttribute("FieldOrder") :: string?
			local it = if order then ORDERS[order] else nil
			if order and it then
				id = order
				cool.show(it[1], it[2], it[3], it[4], if order == "Trooper" then `{player:GetAttribute("FieldCount") or 0}/3` elseif order == "MoreTrooper" then `{player:GetAttribute("FieldCount") or 0}/{RunRules.TASKS[1].need}` else "", PALE, 0)
			end
		end
		holder.Visible = id ~= nil
		local big = id ~= nil and EVENTS[id] ~= nil
		hot.card.Visible, cool.card.Visible = big, not big
		if id ~= was then
			was = id
			local now = os.clock()
			since = now
			cool.word.Visible, cool.pays.Visible = true, true
			if id and ORDERS[id] and id:find("Trooper") then -- the ones with a count
				task.delay(READ, function()
					if since == now then
						cool.word.Visible, cool.pays.Visible = false, false
					end
				end)
			end
			if id then
				local it = if big then hot else cool
				it.pop.Scale = if big then 1.35 else 1.12
				TweenService:Create(it.pop, TweenInfo.new(if big then 0.5 else 0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
				if big then
					SoundRecipes.play("ObjectiveNew")
				end
			end
		end
	end
	for _, name in { "Intercept", "InterceptEnd", "FieldOrder", "FieldCount", "Aboard", "Dropping", "Haul" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	for _, name in { "RunTime", "Phase" } do
		state:GetAttributeChangedSignal(name):Connect(refresh)
	end
	player:GetAttributeChangedSignal("InterceptWon"):Connect(function()
		if player:GetAttribute("InterceptWon") then
			SoundRecipes.play("ObjectiveDone")
		end
	end)
	refresh()
	return { frame = holder, refresh = refresh }
end
