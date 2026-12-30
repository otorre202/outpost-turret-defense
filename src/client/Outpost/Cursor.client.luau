--!strict
-- The mouse arrow only shows when there is something to click (owner, 2026-12-24): a menu, a window, Roblox's own menu. While you play,
-- aboard and on the planet, it is gone. In a film it comes for as long as you move the mouse, for the Skip button.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local FILM = 1.6 -- seconds it stays after the mouse last moved

local modals: { [GuiButton]: true } = {} -- a visible one frees the mouse
local function add(d: Instance)
	if d:IsA("GuiButton") then
		d:GetPropertyChangedSignal("Modal"):Connect(function()
			modals[d] = d.Modal or nil
		end)
		modals[d] = d.Modal or nil
	end
end
playerGui.DescendantAdded:Connect(add)
playerGui.DescendantRemoving:Connect(function(d)
	modals[d :: any] = nil
end)
for _, d in playerGui:GetDescendants() do
	add(d)
end

local moved, last = -math.huge, Vector2.zero -- by where it is: a mouse that isn't locked may report no Delta

local function shows(button: GuiObject): boolean
	local at: Instance? = button
	while at and at ~= playerGui do
		if (at:IsA("GuiObject") and not at.Visible) or (at:IsA("LayerCollector") and not at.Enabled) then
			return false
		end
		at = at.Parent
	end
	return at ~= nil
end

RunService:BindToRenderStep("Cursor", Enum.RenderPriority.Last.Value, function()
	local free = GuiService.MenuIsOpen
	for button in modals do
		free = free or shows(button)
	end
	local at = UserInputService:GetMouseLocation()
	if (at - last).Magnitude > 1 then
		moved, last = os.clock(), at
	end
	if free and not GuiService.MenuIsOpen and (player:GetAttribute("Dropping") or player:GetAttribute("Riding")) then
		free = os.clock() - moved < FILM
	end
	if UserInputService.MouseIconEnabled ~= free then
		UserInputService.MouseIconEnabled = free
	end
end)
