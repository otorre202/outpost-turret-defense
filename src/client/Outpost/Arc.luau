--!strict
-- The light a sword leaves (SwordRules), drawn like an anime key frame: flat layers with hard edges, one over the other. A dark one under
-- it, the color of the suit torn into brush streaks, a pale one, and the white line the edge cut. It is eaten up from its tail, what is
-- left breaks into needles that fly on, and glints come off the tip. Beams, bent along the circle: smooth at any frame rate, which a
-- Trail behind something this fast is not. Pictures: vault Assets/Slash v01/slash.py (they run from the tail to the blade, the outside left).
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("SwordRules"))
local Sheets = require(script.Parent:WaitForChild("Sheets"))

local Arc = {}
type Layer = { picture: string, out: number, wide: number, dark: number?, white: number?, glow: number, clear: number, roll: number?, late: number?, breaks: boolean?, extra: boolean? }
export type Arc = { ends: { Attachment }, beams: { Beam }, tip: Attachment, bits: ParticleEmitter, glint: ParticleEmitter, s: number, swept: number, shone: boolean }
local V, WHITE = Vector3.new, Color3.new(1, 1, 1)
local BODY, EDGE, BREAK = "rbxassetid://115329837194360", "rbxassetid://103602872131417", "rbxassetid://123239162036128"
local LAG, GOES, NEEDLES = 0.075, 0.17, 0.34 -- seconds its tail is behind, seconds it is eaten up in, and seconds the needles fly
local FLIES = 0.22 -- how much bigger it gets meanwhile
local TIP, OWN = 5, 4.5 -- studs from what it turns round to the tip of the blade; and of your own, from your eyes
local EVERY = 0.07 -- of the sweep: from one lot of bits to the next
-- out, wide: of TIP. late: seconds behind. extra: not on a phone.
local LAYERS: { Layer } = {
	{ picture = BODY, out = 1.09, wide = 0.68, dark = 0.72, glow = 0, clear = 0.2 },
	{ picture = BODY, out = 1.05, wide = 0.56, glow = 0.25, clear = 0 },
	{ picture = BODY, out = 1.04, wide = 0.27, white = 0.6, glow = 0.5, clear = 0 },
	{ picture = EDGE, out = 1.07, wide = 0.17, white = 1, glow = 1, clear = 0 },
	{ picture = EDGE, out = 0.8, wide = 0.08, white = 0.7, glow = 1, clear = 0.1, roll = 7, late = 0.02, extra = true },
	{ picture = BREAK, out = 1.12, wide = 0.66, white = 0.45, glow = 0.8, clear = 0, breaks = true },
}
task.spawn(function()
	local pictures: { Instance } = {}
	for _, id in { BODY, EDGE, BREAK } do
		local b = Instance.new("Beam")
		b.Texture = id
		table.insert(pictures, b)
	end
	ContentProvider:PreloadAsync(pictures)
end)

function Arc.new(color: Color3): Arc
	local ends, beams = {}, {}
	for _, layer in LAYERS do
		for _ = 1, 2 do
			local a = Instance.new("Attachment")
			a.Name, a.Parent = "SwordArc", Workspace.Terrain
			table.insert(ends, a)
		end
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1, b.FaceCamera, b.Segments, b.LightEmission, b.LightInfluence = ends[#ends - 1], ends[#ends], false, 26, layer.glow, 0
		b.Texture, b.TextureMode, b.TextureLength, b.TextureSpeed = layer.picture, Enum.TextureMode.Stretch, 1, 0
		local h, s, v = color:ToHSV()
		b.Color = ColorSequence.new(if layer.dark then Color3.fromHSV(h, math.min(1, s * 1.15), v * (1 - layer.dark)) else color:Lerp(WHITE, layer.white or 0))
		b.Transparency, b.Enabled, b.Parent = NumberSequence.new(layer.clear), false, ends[#ends]
		table.insert(beams, b)
	end
	local tip = Instance.new("Attachment")
	tip.Name, tip.Parent = "SwordTip", Workspace.Terrain
	local pale = ColorSequence.new(WHITE, color:Lerp(WHITE, 0.25))
	return {
		ends = ends, beams = beams, tip = tip, s = math.huge, swept = 0, shone = true,
		bits = Sheets.emitter(tip, Sheets.SLASH_BITS, {
			Lifetime = NumberRange.new(0.16, 0.42), Speed = NumberRange.new(5, 24), SpreadAngle = Vector2.new(26, 26), Drag = 5, Orientation = Enum.ParticleOrientation.VelocityParallel,
			Size = Sheets.curve({ 0, 0.34, 0.25, 0.24, 1, 0 }), Squash = NumberSequence.new(0.4), Color = pale, LightEmission = 1, LightInfluence = 0, Brightness = 1.2, ZOffset = 0.2,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.Loop, FlipbookStartRandom = true, FlipbookFramerate = NumberRange.new(0),
		}),
		glint = Sheets.emitter(tip, Sheets.SLASH_BITS, {
			Lifetime = NumberRange.new(0.24), Speed = NumberRange.new(0), Rotation = NumberRange.new(-12, 12), RotSpeed = NumberRange.new(90),
			Size = Sheets.curve({ 0, 0.4, 0.22, 1.7, 0.5, 0.8, 1, 0 }), Color = pale, LightEmission = 1, LightInfluence = 0, Brightness = 1.6, ZOffset = 0.6,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.Loop, FlipbookFramerate = NumberRange.new(0),
		}),
	}
end

-- frame: the chest it is swung from; mine: your own, the frame your eyes see it cut in. s: seconds into the cut. size: of whoever swings it.
function Arc.set(self: Arc, frame: CFrame, cut: number, s: number, size: number, mine: boolean?)
	local c = Rules.CUTS[cut]
	if s < self.s then
		self.swept, self.shone = 0, false
	end
	self.s = s
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local way, tip = math.sign(c.to - c.from), (if mine then OWN else TIP) * size
	local from, through = c.from, c.to - c.from
	if mine and cut < 3 then -- as SwordRules.hand cuts it short
		from, through = from * 0.78, through * 0.78
	end
	local lean = if mine and cut == 3 then -24 else 0 -- your own from above: you look along it, and would only see a line
	local base = frame * CFrame.new(0, 0.15 * size, 0)
	local function at(roll: number, share: number): (CFrame, Vector3, Vector3)
		local a = math.rad(from + through * share)
		return base * CFrame.Angles(0, 0, math.rad(c.roll + roll + lean)) * CFrame.new((if mine then Vector3.zero else V(0.2, 0, -0.25)) * size), V(math.sin(a), 0, -math.cos(a)), V(math.cos(a), 0, math.sin(a)) * way
	end
	local since = s - Rules.HIT - 0.07
	local eaten, flown = math.clamp(since / GOES, 0, 1), math.clamp(since / NEEDLES, 0, 1)
	for l, layer in LAYERS do
		local late = s - (layer.late or 0)
		local head = math.min(1, Rules.swept(late))
		local tail = math.clamp(Rules.swept(math.max(Rules.WIND, late - LAG)), 0, 0.3) -- it stays a crescent when the blade slows down
		if not layer.breaks then
			tail += (head - tail) * eaten ^ 1.6
		end
		local b = self.beams[l]
		b.Enabled = head > tail + 0.02 and not (layer.extra and touch) and (if layer.breaks then since > 0 and flown < 1 else eaten < 1)
		if not b.Enabled then
			continue
		end
		local grown = 1 + FLIES * (if layer.breaks then flown * (2 - flown) else eaten)
		local wide = layer.wide * tip * (if layer.breaks then 1 else 1 - 0.55 * eaten) -- it gets thin towards its edge
		local r = layer.out * tip * grown - wide / 2
		for i = 0, 1 do
			local plane, out, on = at(layer.roll or 0, tail + (head - tail) * i)
			self.ends[l * 2 - 1 + i].WorldCFrame = plane * CFrame.fromMatrix(out * r, on, out) -- X along the circle, Y out: the ribbon lies in the cut
		end
		local bend = 4 / 3 * math.tan(math.rad(math.abs(through) * (head - tail)) / 4) * r
		b.CurveSize0, b.CurveSize1 = bend, bend
		b.Width0, b.Width1 = wide, wide
		if layer.breaks then
			b.Transparency = NumberSequence.new(flown ^ 2)
		end
	end

	local swept = math.min(1, Rules.swept(s))
	if s > Rules.LONG or swept <= 0 then
		return
	end
	local plane, out, on = at(0, swept)
	self.tip.WorldCFrame = plane * CFrame.fromMatrix(out * tip * 0.96, out, (on * 0.9 + out * 0.4).Unit)
	if swept - self.swept > EVERY then
		self.swept = swept
		self.bits:Emit(if touch then 1 else 2)
	end
	if not self.shone and since > 0 then
		self.shone = true
		self.glint:Emit(1)
	end
end

function Arc.destroy(self: Arc)
	for _, a in self.ends do
		a:Destroy()
	end
	self.tip:Destroy()
end

return Arc
