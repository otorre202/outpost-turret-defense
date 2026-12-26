--!strict
-- What to do next, under the mission clock: a picture, a few words, what it pays, and for a timed event the seconds and a bar that runs
-- out. Amber for the timed ones, cyan for the small orders. OutpostUI places it and tells it when to look again.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local HudIcons = require(Shared.Config:WaitForChild("HudIcons"))
local RunRules = require(Shared:WaitForChild("Rules"):WaitForChild("RunRules"))
local TankRules = require(Shared.Rules:WaitForChild("TankRules"))
local Holo = require(script.Parent:WaitForChild("Holo"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("GameState")
local GOLD, PALE, MUTED, RED, GREEN = Color3.fromRGB(255, 190, 72), Color3.fromRGB(239, 245, 249), Color3.fromRGB(172, 205, 220), Color3.fromRGB(255, 72, 56), Color3.fromRGB(120, 230, 165)
local EVENTS: { [string]: { string } } = {
	Core = { "lightning-bolt", "GET THE PLASMA CORE" }, Gunship = { "rocket", "SHOOT DOWN THE GUNSHIP" },
	Armor = { "rocket", "DESTROY THE TANK" }, Assault = { "shield-check", "STAY ALIVE" },
}
local ORDERS: { [string]: { any } } = {
	Trooper = { "crosshairs", "BEAT 3 TROOPERS", RunRules.LANDING, 0 }, Dropship = { "rocket", "SHOOT DOWN A DROPSHIP", RunRules.SHIP, 0 },
	Tank = { "rocket", "DESTROY A TANK", RunRules.TANK, 1 }, TankSoon = { "clock", "A TANK IS COMING", RunRules.TANK, 1 },
}
local WIDE, TALL = 290, 54

type Card = { frame: Frame, refresh: () -> () }
return function(parent: Instance): Card
	local holder = Instance.new("Frame")
	holder.Name, holder.Size, holder.BackgroundTransparency, holder.AnchorPoint, holder.Visible, holder.Parent = "Objective", UDim2.fromOffset(WIDE, TALL), 1, Vector2.new(0.5, 0), false, parent
	local function build(color: Color3)
		local card = Instance.new("Frame")
		card.Size, card.BackgroundTransparency, card.AnchorPoint, card.Position, card.Parent = UDim2.fromScale(1, 1), 1, Vector2.one / 2, UDim2.fromScale(0.5, 0.5), holder
		Holo.plate(card, false, color)
		local pop = Instance.new("UIScale")
		pop.Parent = card
		local sign = HudIcons.new("rocket", card, color, 0)
		sign.AnchorPoint, sign.Position, sign.Size = Vector2.new(0, 0.5), UDim2.new(0, 10, 0.5, 0), UDim2.fromOffset(36, 36)
		local function text(font: Font, size: number, tint: Color3, x: number, y: number, right: boolean?): TextLabel
			local t = Instance.new("TextLabel")
			t.FontFace, t.TextSize, t.TextColor3, t.BackgroundTransparency, t.TextStrokeColor3, t.TextStrokeTransparency = font, size, tint, 1, Color3.fromRGB(6, 14, 24), 0.45
			t.TextXAlignment, t.AnchorPoint = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left, Vector2.new(if right then 1 else 0, 0)
			t.Position, t.Size, t.Parent = UDim2.new(if right then 1 else 0, x, 0, y), UDim2.fromOffset(200, 20), card
			return t
		end
		local word = text(Fonts.display(), 15, PALE, 56, 7)
		local pays = text(Fonts.body(), 17, GOLD, 74, 28)
		local coin, crystal = Instance.new("Frame"), Instance.new("Frame")
		for _, f in { coin, crystal } do
			f.AnchorPoint, f.Size, f.BorderSizePixel, f.Parent = Vector2.one / 2, UDim2.fromOffset(11, 11), 0, card
		end
		local round = Instance.new("UICorner")
		round.CornerRadius, round.Parent = UDim.new(1, 0), coin
		coin.BackgroundColor3, coin.Position = GOLD, UDim2.fromOffset(63, 38)
		crystal.BackgroundColor3, crystal.Rotation = Holo.CYAN, 45
		local gems = text(Fonts.body(), 17, Holo.CYAN, 0, 28)
		local side = text(Fonts.display(), 17, PALE, -14, 27, true)
		local bar = Instance.new("Frame")
		bar.BorderSizePixel, bar.BackgroundColor3, bar.AnchorPoint, bar.Position, bar.Parent = 0, color, Vector2.new(0, 1), UDim2.new(0, 14, 1, -2), card
		return {
			card = card, pop = pop,
			show = function(icon: string, words: string, points: number, xenite: number, note: string, noteColor: Color3, share: number)
				HudIcons.show(sign, icon)
				word.Text, pays.Text, side.Text, side.TextColor3 = words, "+" .. points, note, noteColor
				crystal.Visible, gems.Visible, gems.Text = xenite > 0, xenite > 0, "+" .. xenite
				local x = 74 + 9 * #pays.Text + 16
				crystal.Position, gems.Position = UDim2.fromOffset(x, 38), UDim2.fromOffset(x + 11, 28)
				bar.Size = UDim2.new(share, -28 * share, 0, 3)
			end,
		}
	end
	local hot, cool = build(GOLD), build(Holo.CYAN)
	local was: string? = nil -- the event or order it shows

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
			local tank = (TankRules.FROM - 1) * RunRules.THREAT_STEP - time
			if order and (state:GetAttribute("PickupWait") or 1) <= 0 and tank > 0 then
				order = "TankSoon" -- a reason to stay, just when you may leave
			end
			local it = if order then ORDERS[order] else nil
			if order and it and (order ~= "TankSoon" or tank > 0) then
				id = order
				cool.show(it[1], it[2], it[3], it[4], if order == "Trooper" then `{player:GetAttribute("FieldCount") or 0}/3` elseif order == "TankSoon" then string.format("%d:%02d", tank // 60, tank % 60) else "", MUTED, 0)
			end
		end
		holder.Visible = id ~= nil
		local big = id ~= nil and EVENTS[id] ~= nil
		hot.card.Visible, cool.card.Visible = big, not big
		if id ~= was then
			was = id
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
