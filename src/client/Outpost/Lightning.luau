--!strict
-- A jagged bolt of electricity: a white thread in a soft glow, bent anew every time you strike it. Reused, never rebuilt.
local Lightning = {}
export type Bolt = { strike: (from: Vector3, to: Vector3, rough: number) -> (), show: (alpha: number) -> (), destroy: () -> () }

local WHITE = Color3.fromRGB(244, 240, 255)

-- base: an anchored part that doesn't turn; places are in the world.
function Lightning.new(base: BasePart, bends: number, width: number, color: Color3): Bolt
	local points: { Attachment }, beams: { Beam }, shown = {}, {}, -1
	for i = 1, bends + 2 do
		local a = Instance.new("Attachment")
		a.Parent = base
		points[i] = a
	end
	for i = 1, bends + 1 do
		local thin = 1 - 0.65 * (i / (bends + 1)) -- it runs out to a point
		for _, layer in { { 1, WHITE, 1 }, { 3.6, color, 0.24 } } :: { { any } } do
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1, b.Segments, b.FaceCamera, b.LightEmission, b.LightInfluence = points[i], points[i + 1], 1, true, 1, 0
			b.Width0, b.Width1, b.Color = width * layer[1] * (thin + 0.65 / (bends + 1)), width * layer[1] * thin, ColorSequence.new(layer[2])
			b:SetAttribute("Share", layer[3])
			b.Parent = base
			table.insert(beams, b)
		end
	end
	return {
		strike = function(from, to, rough) -- rough: studs a bend may stand out
			for i, a in points do
				local u = (i - 1) / (#points - 1)
				local off = if i == 1 or i == #points then Vector3.zero else Vector3.new(math.random() - 0.5, (math.random() - 0.5) * 0.7, math.random() - 0.5) * 2 * rough
				a.WorldPosition = from:Lerp(to, u) + off
			end
		end,
		show = function(alpha) -- 1 bright, 0 gone
			if alpha == shown then
				return
			end
			shown = alpha
			for _, b in beams do
				b.Enabled = alpha > 0.02
				b.Transparency = NumberSequence.new(1 - alpha * (b:GetAttribute("Share") :: number))
			end
		end,
		destroy = function()
			for _, a in points do
				a:Destroy()
			end
			for _, b in beams do
				b:Destroy()
			end
		end,
	}
end

return Lightning
