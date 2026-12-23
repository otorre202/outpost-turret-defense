--!strict
-- A circle of light on the ground, from four curved beams. Its attachments hang on `base`, around its middle.
local Ring = {}
export type Ring = { move: (radius: number) -> (), fade: (alpha: number) -> (), beams: { Beam } }

function Ring.new(base: BasePart, width: number, color: Color3, up: number?): Ring
	local points, beams = {}, {}
	for i = 0, 3 do
		local a = Instance.new("Attachment")
		a.Parent = base
		points[i] = a
	end
	for i = 0, 3 do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1, b.FaceCamera, b.LightEmission, b.LightInfluence, b.Segments = points[i], points[(i + 1) % 4], true, 1, 0, 16
		b.Width0, b.Width1, b.Color, b.Parent = width, width, ColorSequence.new(color), base
		table.insert(beams, b)
	end
	return {
		beams = beams,
		fade = function(alpha: number) -- 1 solid, 0 gone
			for _, b in beams do
				b.Transparency = NumberSequence.new(math.clamp(1 - alpha, 0, 1))
			end
		end,
		move = function(radius: number)
			for i = 0, 3 do
				local a = i * math.pi / 2
				points[i].Position = Vector3.new(math.cos(a) * radius, up or 0.35, math.sin(a) * radius)
				points[i].Axis = Vector3.new(-math.sin(a), 0, math.cos(a)) -- along the circle
			end
			for _, b in beams do
				b.CurveSize0, b.CurveSize1 = radius * 0.5523, radius * 0.5523 -- a quarter circle as a Bezier curve
			end
		end,
	}
end

return Ring
