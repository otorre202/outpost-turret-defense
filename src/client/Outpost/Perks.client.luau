--!strict
-- Three cards when the threat rises: take one with 4, 5 or 6, a tap, or the directional pad (PerkRules; the server decides). The fight
-- goes on, so they stay low and small. Under them, the ones you have.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Look = require(Shared:WaitForChild("Config"):WaitForChild("Look"))
local HudIcons = require(Shared.Config:WaitForChild("HudIcons"))
local Net = require(Shared:WaitForChild("Net"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("PerkRules"))
local Marker = require(Shared.Rules:WaitForChild("Marker"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any
local Holo = require(script.Parent:WaitForChild("Holo"))
local UiSound = require(script.Parent:WaitForChild("UiSound"))

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("GameState")
local GOLD, PALE = Look.AMBER, Look.IVORY
local KEYS = { { Enum.KeyCode.Four, Enum.KeyCode.DPadLeft }, { Enum.KeyCode.Five, Enum.KeyCode.DPadUp }, { Enum.KeyCode.Six, Enum.KeyCode.DPadRight } }
local WIDE, TALL, GAP = 216, 76, 14

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.ScreenInsets, gui.DisplayOrder, gui.Parent = "Perks", false, Enum.ScreenInsets.DeviceSafeInsets, 12, player:WaitForChild("PlayerGui")
local root, scale = Instance.new("Frame"), Instance.new("UIScale")
root.AnchorPoint, root.Size, root.BackgroundTransparency, root.Parent = Vector2.new(0.5, 1), UDim2.fromOffset(3 * WIDE + 2 * GAP, 150), 1, gui
scale.Parent = root
local offer = Instance.new("Frame")
offer.Size, offer.BackgroundTransparency, offer.Visible, offer.Parent = UDim2.new(1, 0, 0, 112), 1, false, root

local function text(parent: Instance, font: Font, size: number, color: Color3, x: number, y: number, w: number, h: number): TextLabel
	local t = Instance.new("TextLabel")
	t.FontFace, t.TextSize, t.TextColor3, t.BackgroundTransparency, t.TextStrokeColor3, t.TextStrokeTransparency = font, size, color, 1, Look.INK, 0.5
	t.TextXAlignment, t.TextYAlignment, t.TextWrapped, t.Text = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top, true, ""
	t.Position, t.Size, t.Parent = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), parent
	return t
end
local title = text(offer, Fonts.display(), 18, GOLD, 0, 0, 3 * WIDE + 2 * GAP, 22)
title.TextXAlignment, title.Text = Enum.TextXAlignment.Center, "PICK A POWER-UP"
local bar = Instance.new("Frame")
bar.AnchorPoint, bar.Position, bar.BorderSizePixel, bar.BackgroundColor3, bar.Parent = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 25), 0, GOLD, offer

local cards = {}
for i, keys in KEYS do
	local card, pop = Instance.new("TextButton"), Instance.new("UIScale")
	card.Name, card.Text, card.AutoButtonColor, card.BackgroundTransparency, card.AnchorPoint = "Perk" .. i, "", false, 1, Vector2.one / 2
	card.Position, card.Size, card.Parent = UDim2.fromOffset((i - 1) * (WIDE + GAP) + WIDE / 2, 34 + TALL / 2), UDim2.fromOffset(WIDE, TALL), offer
	pop.Parent = card
	Holo.plate(card, false, GOLD)
	local sign = HudIcons.new("cube", card, GOLD, 0)
	sign.AnchorPoint, sign.Position, sign.Size = Vector2.new(0, 0.5), UDim2.new(0, 12, 0.5, 0), UDim2.fromOffset(38, 38)
	local word, line = text(card, Fonts.display(), 16, PALE, 60, 9, WIDE - 64, 20), text(card, Fonts.body(), 15, PALE, 60, 30, WIDE - 70, 40)
	local hint = text(card, Fonts.body(Enum.FontWeight.Bold), 15, GOLD, 0, 0, 24, 22)
	hint.AnchorPoint, hint.Position, hint.TextXAlignment, hint.TextYAlignment = Vector2.new(1, 0), UDim2.new(1, -5, 0, 5), Enum.TextXAlignment.Center, Enum.TextYAlignment.Center
	H.shortcut(card, { key = keys[1], gamepad = keys[2], hint = hint }, function()
		UiSound.play("Buy")
		offer.Visible = false
		Net.fire("PickPerk", i)
	end)
	cards[i] = { button = card, pop = pop, sign = sign, word = word, line = line }
end

local owned = Instance.new("Frame")
owned.AnchorPoint, owned.Position, owned.Size, owned.BackgroundTransparency, owned.Parent = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1), UDim2.new(1, 0, 0, 28), 1, root
local list = Instance.new("UIListLayout")
list.FillDirection, list.HorizontalAlignment, list.Padding, list.Parent = Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, UDim.new(0, 8), owned

local function fit()
	local screen = (Workspace.CurrentCamera :: Camera).ViewportSize
	local small = screen.Y < 500 -- a phone: between the thumbstick and the buttons
	scale.Scale = if small then math.min(0.62, screen.X * 0.5 / root.Size.X.Offset) else Marker.scale(screen)
	root.Position = UDim2.new(0.5, 0, 1, if small then -4 else -12)
end
(Workspace.CurrentCamera :: Camera):GetPropertyChangedSignal("ViewportSize"):Connect(fit)
fit()

local was: any = nil
local function refresh()
	local three = player:GetAttribute("PerkOffer")
	if three ~= was then
		was = three
		local ids = Rules.split(three)
		offer.Visible = #ids > 0
		for i, card in cards do
			local perk = if ids[i] then Rules.get(ids[i]) else nil
			card.button.Visible = perk ~= nil
			if perk then
				HudIcons.show(card.sign, perk.icon)
				card.word.Text, card.line.Text = perk.word, perk.line
				card.pop.Scale = 0.6
				TweenService:Create(card.pop, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.07 * (i - 1)), { Scale = 1 }):Play()
			end
		end
		if #ids > 0 then
			UiSound.play("Tier")
		end
	end
	local ends, now = player:GetAttribute("PerkEnd"), (state:GetAttribute("RunTime") or 0) :: number
	bar.Size = UDim2.fromOffset(240 * (if type(ends) == "number" then math.clamp((ends - now) / Rules.TIME, 0, 1) else 0), 3)
	gui.Enabled = player:GetAttribute("Aboard") == false and not player:GetAttribute("Menu")
end
local function mine()
	for _, d in owned:GetChildren() do
		if d:IsA("ImageLabel") then
			d:Destroy()
		end
	end
	for _, id in Rules.split(player:GetAttribute("Perks")) do
		local perk = Rules.get(id)
		if perk then
			HudIcons.new(perk.icon, owned, GOLD, 0.15).Size = UDim2.fromOffset(26, 26)
		end
	end
end
for _, name in { "PerkOffer", "PerkEnd", "Aboard", "Menu" } do
	player:GetAttributeChangedSignal(name):Connect(refresh)
end
state:GetAttributeChangedSignal("RunTime"):Connect(refresh)
player:GetAttributeChangedSignal("Perks"):Connect(mine)
refresh()
mine()

-- the dash that filled your gun says so
local dashed = -math.huge
player:GetAttributeChangedSignal("Pace"):Connect(function()
	if player:GetAttribute("Pace") == "dash" then
		dashed = os.clock()
	end
end)
player:GetAttributeChangedSignal("CurrentAmmo"):Connect(function()
	if os.clock() - dashed < 0.7 and Rules.has(player, "Dash") and player:GetAttribute("CurrentAmmo") == player:GetAttribute("MaxAmmo") then
		UiSound.play("Ready")
	end
end)
