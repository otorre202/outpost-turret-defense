--!strict
-- Where the marked target of a timed event is: its sign and how far, on the thing itself or on the edge of the screen to turn towards.
-- The tank and the dropship tell it which of their parts to follow (the client's own, which moves smoothly); one that stands still is in
-- the player's attribute InterceptAt.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Look = require(Shared:WaitForChild("Config"):WaitForChild("Look"))
local HudIcons = require(Shared.Config:WaitForChild("HudIcons"))
local Marker = require(Shared:WaitForChild("Rules"):WaitForChild("Marker"))

local player = Players.LocalPlayer
local AMBER = Look.AMBER
local SIGN = { Core = "lightning-bolt", Gunship = "rocket", Armor = "rocket", Boss = "crosshairs" }
local METRES = 0.28 -- a stud
local NEAR = 22 -- studs
local followed: { [Instance]: { heart: BasePart, height: number } } = {}

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder, gui.Enabled, gui.Parent = "Target", false, true, 6, false, player:WaitForChild("PlayerGui")
local spot = Instance.new("Frame")
spot.Size, spot.BackgroundTransparency, spot.AnchorPoint, spot.Parent = UDim2.fromOffset(80, 58), 1, Vector2.new(0.5, 1), gui
local scale = Instance.new("UIScale")
scale.Parent = spot
local back = HudIcons.new("haze", spot, Look.INK, 0.35)
back.AnchorPoint, back.Position, back.Size, back.ZIndex = Vector2.one / 2, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1.5, 1.6), 0
local sign = HudIcons.new("rocket", spot, AMBER, 0)
sign.AnchorPoint, sign.Position, sign.Size = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0), UDim2.fromOffset(34, 34)
local far = Instance.new("TextLabel")
far.FontFace, far.TextSize, far.TextColor3, far.TextStrokeTransparency, far.BackgroundTransparency = Fonts.display(), 16, AMBER, 0.4, 1
far.AnchorPoint, far.Position, far.Size, far.Parent = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1), UDim2.new(1, 0, 0, 20), spot

RunService:BindToRenderStep("Target", Enum.RenderPriority.Last.Value, function()
	local id, kind = player:GetAttribute("InterceptId"), player:GetAttribute("Intercept") :: string?
	local at = player:GetAttribute("InterceptAt") :: Vector3?
	if id and not at then
		for source, it in followed do
			if source:GetAttribute("Intercept") == id then
				at = it.heart.Position + Vector3.new(0, it.height, 0)
			end
		end
	elseif at then
		at += Vector3.new(0, 8, 0)
	end
	local camera = Workspace.CurrentCamera
	gui.Enabled = at ~= nil and kind ~= nil and SIGN[kind] ~= nil and camera ~= nil and player:GetAttribute("Aboard") == false and not player:GetAttribute("Knifing")
	if not gui.Enabled or not at or not kind then
		return
	end
	local away = (camera.CFrame.Position - at).Magnitude
	if away < NEAR then
		gui.Enabled = false -- you are there
		return
	end
	local screen = camera.ViewportSize
	local place = Marker.place(camera:WorldToViewportPoint(at), screen, Vector2.new(screen.X * (if screen.Y < 500 then 0.3 else 0.2), screen.Y * 0.28)) -- inside the HUD's corners
	HudIcons.show(sign, SIGN[kind])
	scale.Scale = Marker.scale(screen)
	spot.Position = UDim2.fromOffset(place.X, place.Y)
	far.Text = `{math.floor(away * METRES + 0.5)} m`
	sign.ImageTransparency = 0.12 + 0.12 * math.sin(os.clock() * 5)
end)

return function(source: Instance, heart: BasePart, height: number)
	followed[source] = { heart = heart, height = height }
	heart.Destroying:Once(function()
		followed[source] = nil
	end)
end
