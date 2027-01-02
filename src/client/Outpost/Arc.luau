--!strict
-- The light a sword leaves (SwordRules), drawn like an anime key frame: flat layers with hard edges, one over the other. A dark one under
-- it, the color of the suit torn into brush streaks, a pale one, and the white line the edge cut. It is eaten up from its tail, what is
-- left breaks into needles that fly on, and glints come off the tip. Beams, bent along the way the blade really went (SwordRules.pose), so
-- they hang on it at any frame rate, which a Trail behind something this fast does not. Pictures: vault Assets/Slash v01/slash.py (they run from the tail to the blade, the outside left).
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("SwordRules"))
local Sheets = require(script.Parent:WaitForChild("Sheets"))

local Arc = {}
type Layer = { picture: string, near: number, far: number, dark: number?, white: number?, glow: number, clear: number, late: number?, breaks: boolean?, extra: boolean? }
export type Arc = { ends: { Attachment }, beams: { Beam }, tip: Attachment, bits: ParticleEmitter, glint: ParticleEmitter, s: number, swept: number, shone: boolean }
local V, WHITE = Vector3.new, Color3.new(1, 1, 1)
local BODY, EDGE, BREAK = "rbxassetid://115329837194360", "rbxassetid://103602872131417", "rbxassetid://123239162036128"
local LAG, GOES, NEEDLES = 0.075, 0.17, 0.34 -- seconds its tail is behind, seconds it is eaten up in, and seconds the needles fly
local FLIES = 0.9 -- studs further out meanwhile
local TIP = 3.5 -- studs from the fist to the tip of the blade (SwordKit)
local EVERY = 0.07 -- of the sweep: from one lot of bits to the next
-- near, far: studs from the fist, along the blade. late: seconds behind. extra: not on a phone.
local LAYERS: { Layer } = {
	{ picture = BODY, near = 0.8, far = 3.85, dark = 0.72, glow = 0, clear = 0.2 },
	{ picture = BODY, near = 1.2, far = 3.7, glow = 0.25, clear = 0 },
	{ picture = BODY, near = 2.35, far = 3.65, white = 0.6, glow = 0.5, clear = 0 },
	{ picture = EDGE, near = 2.95, far = 3.75, white = 1, glow = 1, clear = 0 },
	{ picture = EDGE, near = 2.3, far = 2.6, white = 0.7, glow = 1, clear = 0.1, late = 0.02, extra = true },
	{ picture = BREAK, near = 1, far = 4.1, white = 0.45, glow = 0.8, clear = 0, breaks = true },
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

-- s: seconds into the cut. size: of whoever swings it. pose: where the blade is, that far through its sweep.
function Arc.set(self: Arc, cut: number, s: number, size: number, pose: (number) -> CFrame)
	local c = Rules.CUTS[cut]
	if s < self.s then
		self.swept, self.shone = 0, false
	end
	self.s = s
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local since = s - c.hit - 0.07
	local eaten, flown = math.clamp(since / GOES, 0, 1), math.clamp(since / NEEDLES, 0, 1)
	for l, layer in LAYERS do
		local late = s - (layer.late or 0)
		local head = math.min(1, Rules.swept(cut, late))
		local tail = math.clamp(Rules.swept(cut, math.max(c.wind, late - LAG)), 0, 0.3) -- it stays a crescent when the blade slows down
		if not layer.breaks then
			tail += (head - tail) * eaten ^ 1.6
		end
		local b = self.beams[l]
		b.Enabled = head > tail + 0.02 and not (layer.extra and touch) and (if layer.breaks then since > 0 and flown < 1 else eaten < 1)
		if not b.Enabled then
			continue
		end
		local out = FLIES * (if layer.breaks then flown * (2 - flown) else eaten)
		local wide = (layer.far - layer.near) * size * (if layer.breaks then 1 else 1 - 0.55 * eaten) -- it gets thin towards its edge
		local function on(swept: number): Vector3
			return pose(swept) * V(0, 0, wide / 2 - (layer.far + out) * size)
		end
		local bends = {}
		for i = 0, 1 do -- a curve that leaves each end the way the blade went there
			local swept = tail + (head - tail) * i
			local way = (on(swept + 0.01) - on(swept - 0.01)) / 0.02
			local blade, x = pose(swept).LookVector, way.Unit
			self.ends[l * 2 - 1 + i].WorldCFrame = CFrame.fromMatrix(on(swept), x, (blade - x * blade:Dot(x)).Unit)
			bends[i + 1] = way.Magnitude * (head - tail) / 3
		end
		b.CurveSize0, b.CurveSize1 = bends[1], bends[2]
		b.Width0, b.Width1 = wide, wide
		if layer.breaks then
			b.Transparency = NumberSequence.new(flown ^ 2)
		end
	end

	local swept = math.min(1, Rules.swept(cut, s))
	if s > c.long or swept <= 0 then
		return
	end
	local blade = pose(swept)
	local tip = blade * V(0, 0, -TIP * size)
	local out = blade.LookVector
	self.tip.WorldCFrame = CFrame.fromMatrix(tip, out, (-blade.UpVector * 0.9 + out * 0.4).Unit) -- its edge goes first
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
