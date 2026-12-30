--!strict
-- The light a sword leaves (SwordRules): a crescent that grows behind the blade, bright at the edge, and flies on a little when the cut
-- is over. Beams, bent along the circle: smooth at any frame rate, which a Trail behind something this fast is not.
local Workspace = game:GetService("Workspace")
local Rules = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("SwordRules"))

local Arc = {}
export type Arc = { ends: { Attachment }, beams: { Beam } }
local V = Vector3.new
local LAG, GOES, FLIES = 0.075, 0.2, 0.75 -- seconds its tail is behind, seconds it fades in, and how much bigger it gets
local LAYERS = { { at = 4.4, wide = 4, clear = 0.8, white = 0 }, { at = 5.6, wide = 1.7, clear = 0.45, white = 0.35 }, { at = 6.3, wide = 0.4, clear = 0, white = 0.9 } } -- from the fist out

function Arc.new(color: Color3): Arc
	local self: Arc = { ends = {}, beams = {} }
	for _, layer in LAYERS do
		local ends = {}
		for i = 1, 3 do
			ends[i] = Instance.new("Attachment")
			ends[i].Name, ends[i].Parent = "SwordArc", Workspace.Terrain
			table.insert(self.ends, ends[i])
		end
		for i = 1, 2 do
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1, b.FaceCamera, b.Segments, b.LightEmission, b.LightInfluence = ends[i], ends[i + 1], false, 16, 1, 0
			b.Color, b.Enabled, b.Parent = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), layer.white)), false, ends[i]
			table.insert(self.beams, b)
		end
	end
	return self
end

-- frame: the chest it is swung from. s: seconds into the cut. size: of whoever swings it.
function Arc.set(self: Arc, frame: CFrame, cut: number, s: number, size: number)
	local c = Rules.CUTS[cut]
	local head, tail = Rules.swept(s), Rules.swept(math.max(Rules.WIND, s - LAG))
	local gone = math.clamp((s - Rules.HIT - 0.07) / GOES, 0, 1)
	tail = math.max(0, math.min(tail, 0.45 + 0.2 * gone)) -- it stays a crescent when the blade slows down
	local plane = frame * CFrame.new(0, 0.15 * size, 0) * CFrame.Angles(0, 0, math.rad(c.roll)) * CFrame.new(V(0.35, 0, -0.25) * size)
	local way = math.sign(c.to - c.from)
	local far = size * (1 + FLIES * gone * (2 - gone))
	for l, layer in LAYERS do
		local r = layer.at * far
		for i = 0, 2 do
			local a = math.rad(c.from + (c.to - c.from) * (tail + (head - tail) * i / 2))
			local out, on = V(math.sin(a), 0, -math.cos(a)), V(math.cos(a), 0, math.sin(a)) * way
			self.ends[(l - 1) * 3 + i + 1].WorldCFrame = plane * CFrame.fromMatrix(out * r, on, on:Cross(out):Cross(on), on:Cross(out)) -- X along the circle, Y out: the ribbon lies in the cut
		end
		local bend = 4 / 3 * math.tan(math.rad(math.abs(c.to - c.from) * (head - tail) / 2) / 4) * r
		for i = 0, 1 do
			local b = self.beams[(l - 1) * 2 + i + 1]
			b.Enabled = head > tail + 0.01 and gone < 1
			b.CurveSize0, b.CurveSize1 = bend, bend
			local w = layer.wide * size * (1 - 0.6 * gone)
			b.Width0, b.Width1 = w * (if i == 0 then 0.15 else 0.75), w * (if i == 0 then 0.75 else 1)
			local show = (1 - layer.clear) * (1 - gone)
			b.Transparency = NumberSequence.new(1 - show * (if i == 0 then 0 else 0.55), 1 - show * (if i == 0 then 0.55 else 1))
		end
	end
end

function Arc.destroy(self: Arc)
	for _, a in self.ends do
		a:Destroy()
	end
end

return Arc
