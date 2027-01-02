--!strict
-- What the mission paid, when you are back aboard: a chord, then the points count up with a ding for every step, the Xenite one by one,
-- and those of the five big ones you got light up. One line about the run, and your level: the bar fills, and the suit that comes next. OutpostUI makes the dialog round it.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local HudIcons = require(Shared.Config:WaitForChild("HudIcons"))
local Progression = require(Shared.Config:WaitForChild("Progression"))
local ArmorRules = require(Shared:WaitForChild("Rules"):WaitForChild("ArmorRules"))
local RunRules = require(Shared.Rules:WaitForChild("RunRules"))
local ShopRules = require(Shared.Rules:WaitForChild("ShopRules"))
local Holo = require(script.Parent:WaitForChild("Holo"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local UiSound = require(script.Parent:WaitForChild("UiSound"))

local GOLD, PALE, MUTED = Color3.fromRGB(255, 190, 72), Color3.fromRGB(239, 245, 249), Color3.fromRGB(150, 178, 194)
local BIG = { { "Core", "lightning-bolt", "CORE" }, { "Gunship", "rocket", "GUNSHIP" }, { "Armor", "rocket", "TANK" }, { "Boss", "crosshairs", "CRAWLER" }, { "Assault", "shield-check", "ASSAULT" } }
local WIDE, TALL = 560, 390
local AFTER = 0.9 -- seconds of the chord before anything counts
local COUNT = { 1, 2.6 } -- seconds: a handful of points, and a thousand or more
local STEP, EACH = 0.06, 0.16 -- seconds between two dings at least, and from one crystal or badge to the next
local LADDER = { 1, 9 / 8, 5 / 4, 3 / 2, 5 / 3, 2 } -- the dings climb it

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
				badge.tint.BackgroundColor3, badge.sign.ImageColor3, badge.sign.ImageTransparency = MUTED, MUTED, 0.45 -- they light up in turn, below
				badge.name.TextColor3, badge.worth.TextColor3 = MUTED, MUTED
				badge.worth.Text = if got and not home then "LOST" else "NOT YET"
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
			local new, soon = nil :: string?, ""
			for _, suit in ArmorRules.LIST do
				if suit.level > before and suit.level <= reached then
					new = suit.word
				elseif suit.level > reached and soon == "" then
					soon = `Next: the {suit.word} suit at level {suit.level}`
				end
			end
			prize.Text, prize.TextColor3 = soon, PALE
			level(0)
			local function rise(at: number) -- a level, each one a step higher than the last
				UiSound.play("Level", 1 + math.min(2, at - before - 1) / 8)
				prize.Text, prize.TextColor3 = `LEVEL {at}`, GOLD
				fill.BackgroundColor3 = PALE
				TweenService:Create(fill, TweenInfo.new(0.7), { BackgroundColor3 = GOLD }):Play()
				if not GuiService.ReducedMotionEnabled then
					rank.TextSize = 29
					TweenService:Create(rank, TweenInfo.new(0.5, Enum.EasingStyle.Back), { TextSize = 20 }):Play()
				end
			end
			local long = COUNT[1] + (COUNT[2] - COUNT[1]) * math.clamp(math.log10(math.max(1, r.points)) / 3, 0, 1)
			task.delay(if home then AFTER else 0, function()
				local at, start = before, os.clock()
				repeat
					local u = math.min(1, (os.clock() - start) / (long * 1.2))
					local now = level(1 - (1 - u) ^ 2)
					if now > at and mine == turn then
						at = now
						rise(at)
					end
					RunService.PreRender:Wait()
				until u >= 1 or mine ~= turn
				if at > before then
					task.wait(0.9) -- its notes first
				end
				if mine ~= turn then
					return
				elseif new then
					prize.Text, prize.TextColor3 = `NEW: the {new} suit is ready for you`, GOLD
					UiSound.play("Suit")
					SoundRecipes.play("SuitWon")
				else
					prize.Text, prize.TextColor3 = soon, PALE
				end
			end)
			points.Text, gems.Text = if home then "0" else ShopRules.number(r.points), if home then "0" else tostring(r.xenite)
			if not home then
				SoundRecipes.play("MissionLost")
				return
			end
			UiSound.play("Won")
			task.delay(AFTER, function()
				local began, was, rang = os.clock(), 0, 0
				while mine == turn and was < r.points do
					local u = math.min(1, (os.clock() - began) / long)
					local now = math.floor(r.points * (1 - (1 - u) ^ 2.2) + 0.5)
					if now > was and os.clock() - rang >= STEP then
						was, rang = now, os.clock()
						points.Text = ShopRules.number(now)
						UiSound.play("Ding", LADDER[1 + math.floor(u * (#LADDER - 1) + 0.5)])
					end
					RunService.PreRender:Wait()
				end
				for n = 1, r.xenite do
					task.wait(math.min(EACH, 2 / r.xenite))
					if mine ~= turn then
						return
					end
					gems.Text = tostring(n)
					UiSound.play("Gem")
				end
				for _, it in BIG do
					local badge = badges[it[1]]
					if r.claimed and r.claimed[it[1]] then
						task.wait(EACH * 1.5)
						if mine ~= turn then
							return
						end
						badge.tint.BackgroundColor3, badge.sign.ImageColor3, badge.sign.ImageTransparency = GOLD, GOLD, 0
						badge.name.TextColor3, badge.worth.TextColor3, badge.worth.Text = PALE, GOLD, "+" .. RunRules.EVENTS[it[1]].points
						badge.sign.Size = UDim2.fromOffset(54, 54)
						TweenService:Create(badge.sign, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(38, 38) }):Play()
						UiSound.play("Gem", 0.75)
					end
				end
				task.wait(0.2)
				if mine == turn then
					UiSound.play("Sum")
				end
			end)
		end,
	}
end
