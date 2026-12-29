--!strict
-- What the mission paid, when you are back aboard: the points and the Xenite counting up, the five big ones with those you got lit,
-- one line about the run, and your level: the bar fills, what it opened, and what comes next. OutpostUI makes the dialog round it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local HudIcons = require(Shared.Config:WaitForChild("HudIcons"))
local Progression = require(Shared.Config:WaitForChild("Progression"))
local UnlockRules = require(Shared:WaitForChild("Rules"):WaitForChild("UnlockRules"))
local RunRules = require(Shared:WaitForChild("Rules"):WaitForChild("RunRules"))
local ShopRules = require(Shared.Rules:WaitForChild("ShopRules"))
local Holo = require(script.Parent:WaitForChild("Holo"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local UiSound = require(script.Parent:WaitForChild("UiSound"))

local GOLD, PALE, MUTED = Color3.fromRGB(255, 190, 72), Color3.fromRGB(239, 245, 249), Color3.fromRGB(150, 178, 194)
local BIG = { { "Core", "lightning-bolt", "CORE" }, { "Gunship", "rocket", "GUNSHIP" }, { "Armor", "rocket", "TANK" }, { "Boss", "crosshairs", "CRAWLER" }, { "Assault", "shield-check", "SURVIVED" } }
local WIDE, TALL = 560, 390
local COUNT = 1.3 -- seconds

export type Result = {
	outcome: string, seconds: number, threat: number, haul: number, points: number, claimed: { [string]: boolean }?,
	foundXenite: number, xenite: number, xp: number, streak: number, level: number, levelXP: number, kills: number, chain: number,
}
export type Card = { frame: Frame, foot: Frame, show: (r: Result) -> (), fit: (room: Vector2) -> () }

-- parent: gets the size it needs, also on a phone.
return function(parent: Frame): Card
	local frame = Instance.new("Frame")
	frame.Name, frame.Size, frame.BackgroundTransparency, frame.Parent = "Result", UDim2.fromOffset(WIDE, TALL), 1, parent
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	Holo.plate(frame)
	local function box(x: number, y: number, w: number, h: number, on: Instance?): Frame
		local f = Instance.new("Frame")
		f.Position, f.Size, f.BackgroundTransparency, f.BorderSizePixel, f.Parent = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), 1, 0, on or frame
		return f
	end
	local function text(on: Instance, font: Font, size: number, color: Color3, x: number, y: number, w: number, align: Enum.TextXAlignment?): TextLabel
		local t = Instance.new("TextLabel")
		t.FontFace, t.TextSize, t.TextColor3, t.BackgroundTransparency, t.Text = font, size, color, 1, ""
		t.Position, t.Size, t.TextXAlignment, t.Parent = UDim2.fromOffset(x, y), UDim2.fromOffset(w, size * 1.25), align or Enum.TextXAlignment.Center, on
		return t
	end

	local title = text(frame, Fonts.display(), 26, Holo.CYAN, 0, 14, WIDE)
	Holo.glow(title)

	-- what you take home
	local pay = box(0, 54, WIDE, 58)
	local row = Instance.new("UIListLayout")
	row.FillDirection, row.Padding, row.HorizontalAlignment, row.VerticalAlignment, row.SortOrder, row.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 12), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center, Enum.SortOrder.LayoutOrder, pay
	local function money(order: number, color: Color3, crystal: boolean): TextLabel
		if crystal then
			local sign = HudIcons.new("diamond", pay, color, 0)
			sign.Size, sign.LayoutOrder = UDim2.fromOffset(36, 36), order
		else
			local sign, round = box(0, 0, 28, 28, pay), Instance.new("UICorner")
			sign.BackgroundTransparency, sign.BackgroundColor3, sign.LayoutOrder = 0, color, order
			round.CornerRadius, round.Parent = UDim.new(1, 0), sign
		end
		local n = text(pay, Fonts.display(), 44, color, 0, 0, 0)
		n.AutomaticSize, n.LayoutOrder = Enum.AutomaticSize.X, order + 1
		return n
	end
	local points = money(1, GOLD, false)
	local gap = box(0, 0, 14, 1, pay)
	gap.LayoutOrder = 3
	local gems = money(4, Holo.CYAN, true)

	-- the five big ones
	local badges: { [string]: { sign: ImageLabel, name: TextLabel, worth: TextLabel, tint: Frame } } = {}
	for i, it in BIG do
		local tile = box(22 + (i - 1) * 104, 122, 100, 92)
		tile.BackgroundTransparency = 0.88
		local corner = Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = UDim.new(0, 8), tile
		local sign = HudIcons.new(it[2], tile, GOLD, 0)
		sign.AnchorPoint, sign.Position, sign.Size = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 7), UDim2.fromOffset(38, 38)
		badges[it[1]] = { tint = tile, sign = sign, name = text(tile, Fonts.display(), 13, PALE, 0, 48, 100), worth = text(tile, Fonts.body(), 17, GOLD, 0, 66, 100) }
		badges[it[1]].name.Text = it[3]
	end

	local line = text(frame, Fonts.body(), 18, MUTED, 0, 226, WIDE)
	-- your level
	local rank = text(frame, Fonts.display(), 20, GOLD, 22, 258, 70, Enum.TextXAlignment.Left)
	local track = box(96, 268, 442, 8)
	track.BackgroundTransparency, track.BackgroundColor3 = 0.55, Color3.fromRGB(60, 78, 94)
	local fill = box(0, 0, 0, 8, track)
	fill.BackgroundTransparency, fill.BackgroundColor3 = 0, GOLD
	local prize = text(frame, Fonts.body(), 18, PALE, 22, 288, WIDE - 44)
	local foot = box(0, 324, WIDE, 52) -- the button goes here

	local turn = 0
	return {
		frame = frame, foot = foot,
		fit = function(room)
			local k = math.min(1.25, (room.X - 40) / WIDE, (room.Y - 24) / TALL)
			scale.Scale = k
			parent.Size = UDim2.fromOffset(WIDE * k, TALL * k)
		end,
		show = function(r)
			turn += 1
			local mine, home = turn, r.outcome == "extracted"
			title.Text, title.TextColor3 = if home then "YOU MADE IT HOME" else "MISSION FAILED", if home then Holo.CYAN else PALE
			for kind, badge in badges do
				local got = r.claimed ~= nil and r.claimed[kind] == true
				local lit = got and home
				badge.tint.BackgroundColor3 = if lit then GOLD else MUTED
				badge.sign.ImageColor3, badge.sign.ImageTransparency = if lit then GOLD else MUTED, if lit then 0 else 0.45
				badge.name.TextColor3 = if lit then PALE else MUTED
				badge.worth.Text = if lit then "+" .. RunRules.EVENTS[kind].points elseif got then "LOST" else "NOT YET"
				badge.worth.TextColor3 = if lit then GOLD else MUTED
			end
			local minutes = string.format("%d:%02d", r.seconds // 60, r.seconds % 60)
			line.Text = if home
				then `{minutes}  •  {r.kills} kills  •  Best chain x{r.chain}  •  +{r.xp} XP  •  Next pays x{string.format("%.1f", r.streak)}`
				else `You kept {r.points} of {r.haul} points{if r.foundXenite > 0 then " and lost the Xenite" else ""}  •  +{r.xp} XP`
			local function level(share: number): number -- as if you had only this share of the XP yet
				local at, xp = r.level, r.levelXP + math.floor(r.xp * share + 0.5)
				while xp >= Progression.xpToNext(at) do
					xp -= Progression.xpToNext(at)
					at += 1
				end
				rank.Text, fill.Size = "LV " .. at, UDim2.fromScale(xp / Progression.xpToNext(at), 1)
				return at
			end
			local before = level(0)
			local reached = level(1)
			local new, next = UnlockRules.between(before, reached), UnlockRules.next(reached)
			local soon = if next then `Next: {next.word} at level {next.level}` else ""
			prize.Text, prize.TextColor3 = soon, PALE
			level(0)
			task.spawn(function()
				local at, start = before, os.clock()
				repeat
					local u = math.min(1, (os.clock() - start) / (COUNT * 1.4))
					local now = level(1 - (1 - u) ^ 2)
					if now > at and mine == turn then
						at = now
						UiSound.play("Tier")
					end
					RunService.PreRender:Wait()
				until u >= 1 or mine ~= turn
				if mine == turn and new[1] then
					local words = {}
					for i, look in new do
						words[i] = look.word
					end
					prize.Text, prize.TextColor3 = "NEW: " .. table.concat(words, ", ") .. "  (Looks)", GOLD
				end
			end)
			task.spawn(function()
				local began = os.clock()
				repeat
					local u = if home then math.min(1, (os.clock() - began) / COUNT) else 1
					u = 1 - (1 - u) ^ 3
					points.Text, gems.Text = ShopRules.number(math.floor(r.points * u + 0.5)), tostring(math.floor(r.xenite * u + 0.5))
					RunService.PreRender:Wait()
				until u >= 1 or mine ~= turn
				if home and mine == turn then
					SoundRecipes.play("ObjectiveDone")
				end
			end)
		end,
	}
end
