--!strict
-- Every "press E" in the game in our own style (KeyTag) instead of Roblox's grey bubble. The prompts themselves stay Roblox's: they decide
-- who is near enough, the server hears them. A finger or the mouse may press the tag itself.
local Players = game:GetService("Players")
local PromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local KeyTag = require(script.Parent:WaitForChild("KeyTag"))
local UiSound = require(script.Parent:WaitForChild("UiSound"))
local Marker = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("Marker"))

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder, gui.Parent = "Prompts", false, true, 7, Players.LocalPlayer:WaitForChild("PlayerGui")
local AMBER = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Config"):WaitForChild("Look")).AMBER -- something to press

local function ours(d: Instance)
	if d:IsA("ProximityPrompt") then
		d.Style = Enum.ProximityPromptStyle.Custom
	end
end
Workspace.DescendantAdded:Connect(ours)
for _, d in Workspace:GetDescendants() do
	ours(d)
end

type Shown = { scale: UIScale, tag: KeyTag.KeyTag, on: ProximityPrompt?, held: number? }
local pool: { Shown } = {}
local function free(): Shown
	for _, s in pool do
		if not s.on then
			return s
		end
	end
	local tag = KeyTag(gui, AMBER)
	local scale = Instance.new("UIScale")
	scale.Parent = tag.frame
	local s: Shown = { scale = scale, tag = tag, on = nil, held = nil }
	tag.frame.InputBegan:Connect(function(input)
		if s.on and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			s.on:InputHoldBegin()
		end
	end)
	tag.frame.InputEnded:Connect(function(input)
		if s.on and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			s.on:InputHoldEnd()
		end
	end)
	table.insert(pool, s)
	return s
end

-- On the thing itself, but never off the screen: a thumb has to reach it. Nor on a phone's ammo plate.
local EDGE = 0.17
RunService:BindToRenderStep("Prompts", Enum.RenderPriority.Last.Value, function()
	local camera = Workspace.CurrentCamera :: Camera
	for _, s in pool do
		local on = s.on
		local at = if on then on.Parent :: any else nil
		local place = if not at then nil elseif at:IsA("Attachment") then at.WorldPosition elseif at:IsA("PVInstance") then at:GetPivot().Position else nil
		local spot = if place then camera:WorldToViewportPoint(place) else nil
		s.tag.frame.Visible = spot ~= nil and spot.Z > 0
		if spot then
			local size = camera.ViewportSize
			s.tag.frame.Position = UDim2.fromScale(math.clamp(spot.X / size.X, EDGE, 1 - EDGE), math.clamp(spot.Y / size.Y, 0.3, if size.Y < 500 then 0.6 else 0.78))
		end
	end
end)

PromptService.PromptTriggered:Connect(function()
	UiSound.play("Press")
end)
PromptService.PromptShown:Connect(function(prompt)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
		return
	end
	local s = free()
	s.on = prompt
	UiSound.play("Hover")
	local function say()
		s.tag.say(prompt.ActionText, prompt.ObjectText, prompt.KeyboardKeyCode, prompt.GamepadKeyCode)
	end
	say()
	s.tag.fill(0)
	local size = Marker.scale((Workspace.CurrentCamera :: Camera).ViewportSize)
	s.scale.Scale = size * 0.8
	TweenService:Create(s.scale, TweenInfo.new(0.14, Enum.EasingStyle.Back), { Scale = size }):Play()
	local began: number? = nil
	local links = {
		prompt:GetPropertyChangedSignal("ActionText"):Connect(say),
		prompt:GetPropertyChangedSignal("ObjectText"):Connect(say),
		prompt.PromptButtonHoldBegan:Connect(function()
			began = os.clock()
			while began and s.on == prompt do
				s.tag.fill(math.min(1, (os.clock() - began :: number) / math.max(0.05, prompt.HoldDuration)))
				task.wait()
			end
			s.tag.fill(0)
		end),
		prompt.PromptButtonHoldEnded:Connect(function()
			began = nil
		end),
	}
	prompt.PromptHidden:Wait()
	for _, link in links do
		link:Disconnect()
	end
	began, s.on = nil, nil
end)
