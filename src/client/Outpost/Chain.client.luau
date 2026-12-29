--!strict
-- The kill chain beside the crosshair (ChainRules): how long it is, how long it still holds, its name when it earns one, and a note that
-- climbs with every kill.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("ChainRules"))
local Marker = require(Shared.Rules:WaitForChild("Marker"))
local Holo = require(script.Parent:WaitForChild("Holo"))
local UiSound = require(script.Parent:WaitForChild("UiSound"))

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("GameState")
local PALE, GOLD, HOT = Color3.fromRGB(239, 245, 249), Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 104, 48)

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder, gui.Enabled, gui.Parent = "KillChain", false, true, 13, false, player:WaitForChild("PlayerGui")
local holder, size = Instance.new("Frame"), Instance.new("UIScale")
holder.AnchorPoint, holder.Position, holder.Size, holder.BackgroundTransparency, holder.Parent = Vector2.new(0, 0.5), UDim2.new(0.5, 96, 0.5, -44), UDim2.fromOffset(240, 96), 1, gui
size.Parent = holder
local function text(points: number, x: number, y: number, tall: number): (TextLabel, UIScale)
	local t, pop = Instance.new("TextLabel"), Instance.new("UIScale")
	t.FontFace, t.TextSize, t.TextXAlignment, t.BackgroundTransparency, t.TextStrokeColor3, t.TextStrokeTransparency = Fonts.display(), points, Enum.TextXAlignment.Left, 1, Color3.fromRGB(6, 14, 24), 0.35
	t.AnchorPoint, t.Position, t.Size, t.Parent = Vector2.new(0, 0.5), UDim2.fromOffset(x, y), UDim2.fromOffset(240, tall), holder
	pop.Parent = t
	return t, pop
end
local count, countPop = text(50, 0, 50, 52)
local word, wordPop = text(20, 0, 14, 22)
local more = text(18, 0, 50, 22)
local glow = Holo.glow(count, GOLD, 0.4)
local back, fill = Instance.new("Frame"), Instance.new("Frame")
back.Position, back.Size, back.BorderSizePixel, back.BackgroundColor3, back.BackgroundTransparency, back.Parent = UDim2.fromOffset(0, 82), UDim2.fromOffset(110, 4), 0, Color3.fromRGB(6, 14, 24), 0.5, holder
fill.Size, fill.BorderSizePixel, fill.Parent = UDim2.fromScale(1, 1), 0, back

local left, whole, named = 0, 1, 0 -- seconds the chain and its name still hold

ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("KillChain").OnClientEvent:Connect(function(n: any, bonus: any, window: any)
	if type(n) ~= "number" or type(bonus) ~= "number" or type(window) ~= "number" then
		return
	end
	left, whole = if n >= 2 then window else 0, window
	if n < 2 then
		return
	end
	local heat = Rules.heat(n)
	local color = if heat < 0.4 then PALE:Lerp(GOLD, heat / 0.4) else GOLD:Lerp(HOT, (heat - 0.4) / 0.6)
	count.Text, count.TextColor3, glow.Color, fill.BackgroundColor3 = "x" .. n, color, color, color
	more.Text, more.TextColor3 = "+" .. bonus, color
	local stand = 1 + 0.35 * heat
	countPop.Scale = stand * 1.55
	TweenService:Create(countPop, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = stand }):Play()
	UiSound.play("Chain", Rules.pitch(n))
	local name = Rules.named(n)
	if name then
		word.Text, word.TextColor3, named, wordPop.Scale = name, color, 1.8, 1.7
		TweenService:Create(wordPop, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		UiSound.play("Tier")
	end
end)

RunService.PreRender:Connect(function(dt)
	if state:GetAttribute("Paused") then
		return
	end
	left, named = math.max(0, left - dt), math.max(0, named - dt)
	gui.Enabled = left > 0 and player:GetAttribute("Aboard") == false and not player:GetAttribute("Menu")
	if gui.Enabled then
		size.Scale = Marker.scale((Workspace.CurrentCamera :: Camera).ViewportSize)
		fill.Size = UDim2.fromScale(left / whole, 1)
		more.Position = UDim2.fromOffset(count.TextBounds.X / math.max(0.1, size.Scale) + 12, 54) -- the number's size on screen, its punch included
		local fade = math.clamp(1 - left / 0.6, 0, 1)
		count.TextTransparency, more.TextTransparency, word.TextTransparency = fade, fade, math.max(fade, math.clamp(1 - named / 0.4, 0, 1))
		word.TextStrokeTransparency = math.max(0.35, word.TextTransparency)
	end
end)
