--!strict
-- The Long Watch exists for you only while you are in it: it hangs over the map, and from the beach you could look up
-- and see it. And its indoor light: aboard, the map's sun and haze are off and the room's own lamps do the work.
-- This client only. Drop.client calls off() before it reads the map's light, so a drop never starts from the
-- ship's values. Judge changes in a playtest: Studio Edit keeps the haze, and draws no lamps on low graphics.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Fonts = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Fonts"))
local CinematicGrade = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("CinematicGrade"))

local ShipLight = {}
local player = Players.LocalPlayer
local ROOM = table.clone(CinematicGrade.INDOORS)
ROOM.ExposureCompensation = Lighting.ExposureCompensation + CinematicGrade.INDOOR_EXPOSURE

local kept: { [string]: any }? = nil
local bloom: BloomEffect? = nil
local savedIntensity = 0
local keptHaze: { number }? = nil

function ShipLight.on()
	if kept then
		return
	end
	local was: { [string]: any } = {}
	for k, v in ROOM do
		was[k] = (Lighting :: any)[k];
		(Lighting :: any)[k] = v
	end
	kept = was
	local effect = Lighting:FindFirstChildOfClass("BloomEffect")
	if effect then
		savedIntensity = effect.Intensity
		bloom = effect
		effect.Intensity *= 0.48
	end
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		keptHaze = { air.Density, air.Haze }
		air.Density, air.Haze = 0, 0
	end
end

function ShipLight.off()
	if not kept then
		return
	end
	for k, v in kept do
		(Lighting :: any)[k] = v
	end
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air and keptHaze then
		air.Density, air.Haze = keptHaze[1], keptHaze[2]
	end
	if bloom then
		bloom.Intensity = savedIntensity
		bloom = nil
	end
	kept, keptHaze = nil, nil
end

local ship: Instance? = nil

-- Below about graphics 7 of 10 Roblox leaves out metalness and draws the bare paint color, much paler: the steel turned white.
-- So those players get darker paint.
local METAL_FROM, PALE = 7, 0.66
local paint: { [BasePart]: Color3 } = {}
local function matchGraphics()
	local settings = UserSettings():GetService("UserGameSettings")
	local q = settings.SavedQualityLevel
	local low = if q == Enum.SavedQualitySetting.Automatic then UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled else q.Value < METAL_FROM
	for part, color in paint do
		part.Color = if low then Color3.new(color.R * PALE, color.G * PALE, color.B * PALE) else color
	end
end
-- Phones and weak machines: the light path.
function ShipLight.lowQuality(): boolean
	local ok, q = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	if not ok then
		return false
	end
	if q == Enum.SavedQualitySetting.Automatic then
		-- the default on phones: a touch-only device takes the light path
		return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	end
	return q.Value <= 3
end

-- Shows or hides the ship on this client. PodRide needs it for the boarding, then lets it go.
function ShipLight.present(on: boolean): Instance?
	if ship then
		ship.Parent = if on then Workspace else nil
	end
	return ship
end

-- Down on the planet with your eyes only (Outpost/Spectate): its light, and no ship over it. Your body stays aboard, anchored.
function ShipLight.visit(on: boolean)
	if on then
		ShipLight.off()
	end
	ShipLight.present(not on)
	if not on and ship and ship:GetAttribute("OwnLight") then
		ShipLight.on()
	end
end

-- Coming back up. After a jump this long, low graphics needs about 5 s before it draws any lamp around the new
-- camera Focus, and the room sits black. So the Focus goes up as soon as you die, behind a black screen that lifts
-- when the room is lit: most of the wait is the respawn's own.
local LIGHT_UP = 6.2 -- measured 5.5 to 5.8 on graphics level 1
local FADE = 0.7
local FOCUS = "ShipFocus"
local curtain: { gui: ScreenGui, parts: { [GuiObject]: string }, up: number? }? = nil

local function fadeTo(value: number, seconds: number)
	for g, prop in (curtain :: any).parts do
		TweenService:Create(g, TweenInfo.new(seconds), { [prop] = value }):Play()
	end
end

local function drawCurtain(seconds: number)
	if curtain or not ship then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "ShipReturn", true, false, 60
	local black = Instance.new("Frame")
	black.BackgroundColor3, black.BackgroundTransparency, black.BorderSizePixel, black.Size = Color3.new(0, 0, 0), 1, 0, UDim2.fromScale(1, 1)
	black.Parent = gui
	local word = Instance.new("TextLabel")
	word.BackgroundTransparency, word.TextTransparency, word.Position, word.Size = 1, 1, UDim2.fromScale(0, 0.05), UDim2.fromScale(1, 0.1) -- above the mission result
	word.Text, word.TextSize, word.TextColor3 = "RETURNING TO THE LONG WATCH", 22, Color3.fromRGB(150, 235, 255)
	word.FontFace = Fonts.display()
	word.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	local mine = { gui = gui, parts = { [black] = "BackgroundTransparency", [word] = "TextTransparency" } :: { [GuiObject]: string }, up = nil :: number? }
	curtain = mine
	fadeTo(0, seconds)
	task.delay(seconds, function()
		if curtain ~= mine then
			return
		end
		mine.up = os.clock()
		local there = (ShipLight.present(true) :: Model):GetPivot()
		RunService:BindToRenderStep(FOCUS, Enum.RenderPriority.Last.Value, function()
			(Workspace.CurrentCamera :: Camera).Focus = there
		end)
	end)
end

local function liftCurtain(seconds: number)
	local mine = curtain
	if not mine then
		return
	end
	RunService:UnbindFromRenderStep(FOCUS)
	fadeTo(1, seconds)
	curtain = nil
	task.delay(seconds, function()
		mine.gui:Destroy()
	end)
end

local function liftWhenLit()
	local mine = curtain
	while mine and curtain == mine and (not mine.up or os.clock() - mine.up < LIGHT_UP) do
		task.wait(0.1)
	end
	if mine and curtain == mine then
		liftCurtain(FADE)
	end
end

local wasAboard = true -- joining is not coming back
local function sync()
	local aboard, dropping = player:GetAttribute("Aboard") == true, player:GetAttribute("Dropping") == true
	if dropping then
		liftCurtain(0) -- deployed before it lifted: the drop has its own picture
	elseif aboard and not wasAboard then
		drawCurtain(0) -- already drawn if you died; "Play again" comes up without dying
		task.spawn(liftWhenLit)
	end
	wasAboard = aboard
	if aboard then
		ShipLight.present(true)
	elseif not dropping then
		ShipLight.present(false)
	end
	if ship and ship:GetAttribute("OwnLight") and aboard and not dropping then
		ShipLight.on()
	else
		ShipLight.off()
	end
end
-- deferred: the server changes both at once, and between the two you are neither aboard nor dropping
for _, name in { "Aboard", "Dropping" } do
	player:GetAttributeChangedSignal(name):Connect(function()
		task.defer(sync)
	end)
end
local function watch(char: Model)
	local humanoid = char:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Once(function()
			if not player:GetAttribute("Aboard") and not player:GetAttribute("Dropping") then
				drawCurtain(FADE)
			end
		end)
	end
end
player.CharacterAdded:Connect(watch)
if player.Character then
	task.spawn(watch, player.Character)
end
task.spawn(function()
	ship = Workspace:WaitForChild("LongWatch", 60) -- the ship can arrive after this script
	for _, part in (ship :: Instance):GetDescendants() do
		if part:IsA("BasePart") and part.MaterialVariant ~= "" then
			paint[part] = part.Color
		end
	end
	matchGraphics()
	UserSettings():GetService("UserGameSettings"):GetPropertyChangedSignal("SavedQualityLevel"):Connect(matchGraphics)
	sync()
end)

return ShipLight
