--!strict
-- The sign over a partner who is down: a beating heart in a ring, REVIVE, who it is, how far, and a line that runs out with their time.
-- Amber: go. Cyan: somebody has them. Down.client says where it goes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Look = require(Shared:WaitForChild("Config"):WaitForChild("Look"))
local HudIcons = require(Shared.Config:WaitForChild("HudIcons"))
local Marker = require(Shared:WaitForChild("Rules"):WaitForChild("Marker"))
local RunRules = require(Shared.Rules:WaitForChild("RunRules"))
local Holo = require(script.Parent:WaitForChild("Holo"))

local AMBER, PALE, DARK = Look.AMBER, Look.IVORY, Look.INK
local HURRY = 7 -- seconds left: the heart beats faster
local METRES = 0.28 -- a stud

export type Look = { at: Vector2, screen: Vector2, who: string, left: number, away: number, helped: boolean, near: boolean } -- near: the prompt says the rest
export type Sign = { show: (Look?) -> () }

return function(gui: ScreenGui): Sign
	local frame, scale = Instance.new("Frame"), Instance.new("UIScale")
	frame.Name, frame.AnchorPoint, frame.Size, frame.BackgroundTransparency, frame.Visible = "Revive", Vector2.one / 2, UDim2.fromOffset(150, 122), 1, false
	scale.Parent, frame.Parent = frame, gui
	local haze = Holo.haze(frame, 0.42)
	local function ring(size: number, thick: number): (Frame, UIStroke)
		local f, round, edge = Instance.new("Frame"), Instance.new("UICorner"), Instance.new("UIStroke")
		f.AnchorPoint, f.Position, f.Size, f.BackgroundTransparency = Vector2.one / 2, UDim2.new(0.5, 0, 0, 32), UDim2.fromOffset(size, size), 1
		round.CornerRadius, round.Parent = UDim.new(1, 0), f
		edge.Thickness, edge.Parent = thick, f
		f.Parent = frame
		return f, edge
	end
	local wave, waveEdge = ring(56, 2)
	local disc, discEdge = ring(56, 3)
	disc.BackgroundColor3, disc.BackgroundTransparency = DARK, 0.25
	local heart = HudIcons.new("heart-pulse", disc, AMBER, 0)
	heart.AnchorPoint, heart.Position = Vector2.one / 2, UDim2.fromScale(0.5, 0.5)
	local words = Instance.new("Frame")
	words.BackgroundTransparency, words.Position, words.Size, words.Parent = 1, UDim2.fromOffset(0, 66), UDim2.new(1, 0, 0, 56), frame
	local function text(font: Font, size: number, y: number): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency, l.FontFace, l.TextSize, l.TextStrokeTransparency, l.TextStrokeColor3 = 1, font, size, 0.45, DARK
		l.AnchorPoint, l.Position, l.Size, l.Parent = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, y), UDim2.fromOffset(240, size + 4), words
		return l
	end
	local word, line = text(Fonts.display(), 21, 0), text(Fonts.body(), 17, 24)
	line.TextColor3 = PALE
	local track, fill = Instance.new("Frame"), Instance.new("Frame")
	track.AnchorPoint, track.Position, track.Size, track.BackgroundColor3, track.BackgroundTransparency, track.BorderSizePixel, track.Parent = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 48), UDim2.fromOffset(110, 5), DARK, 0.35, 0, words
	fill.BorderSizePixel, fill.Parent = 0, track

	return {
		show = function(look)
			frame.Visible = look ~= nil
			if not look then
				return
			end
			local color, beats = if look.helped then Holo.CYAN else AMBER, if look.left <= HURRY and not look.helped then 2.2 else 1.1
			local beat = os.clock() * beats % 1
			frame.Position, scale.Scale = UDim2.fromOffset(look.at.X, look.at.Y), Marker.sign(look.screen)
			wave.Size, waveEdge.Transparency, waveEdge.Color = UDim2.fromOffset(56 + 40 * beat, 56 + 40 * beat), 0.25 + 0.75 * beat, color
			heart.Size = UDim2.fromOffset(34 + 6 * (1 - beat) ^ 3, 34 + 6 * (1 - beat) ^ 3)
			discEdge.Color, heart.ImageColor3, word.TextColor3, fill.BackgroundColor3 = color, color, color, color
			words.Visible, haze.Visible = not look.near, not look.near
			word.Text = if look.helped then "GETTING UP" else "REVIVE"
			line.Text = `{look.who}   {look.left} s   {math.floor(look.away * METRES + 0.5)} m`
			fill.Size = UDim2.fromScale(math.clamp(look.left / RunRules.REVIVE_WINDOW, 0, 1), 1)
		end,
	}
end
