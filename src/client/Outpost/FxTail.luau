--!strict
-- VFX tails. Every effect in the pod film is registered here with an envelope over story time and is driven to its level
-- each frame, so nothing can stop dead on a cut. When the film ends early, drain() lets everything run out from
-- wherever it is. Emitters only ever lose their Rate: particles already in the air live out their lives.
local RunService = game:GetService("RunService")
local Cine = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Rules.Cine)

local FxTail = {}
export type Apply = (level: number) -> ()
type Item = { apply: Apply, keys: Cine.Keys, level: number }
export type Tail = {
	add: (keys: Cine.Keys, apply: Apply) -> (),
	rate: (keys: Cine.Keys, peak: number, emitters: { ParticleEmitter }) -> (),
	light: (keys: Cine.Keys, peak: number, light: Light) -> (),
	part: (keys: Cine.Keys, clear: number, solid: number, part: BasePart) -> (),
	step: (s: number) -> (),
	drain: (seconds: number) -> (),
}

-- A flame's flicker, 0.8 to 1.2. Noise, not a fast sine: that beats against the frame rate and strobes.
function FxTail.flicker(s: number, seed: number): number
	return 1 + 0.4 * math.clamp(math.noise(s * 11, seed), -0.5, 0.5)
end

function FxTail.new(): Tail
	local items: { Item } = {}
	local tail = {} :: Tail
	function tail.add(keys, apply)
		table.insert(items, { apply = apply, keys = keys, level = 0 })
		apply(0)
	end
	function tail.rate(keys, peak, emitters)
		tail.add(keys, function(k)
			for _, e in emitters do
				e.Rate = peak * k
			end
		end)
	end
	function tail.light(keys, peak, light)
		tail.add(keys, function(k)
			light.Brightness = peak * k
			light.Enabled = k > 0.001
		end)
	end
	function tail.part(keys, clear, solid, part)
		tail.add(keys, function(k)
			part.Transparency = clear + (solid - clear) * k
		end)
	end
	function tail.step(s)
		for _, it in items do
			local k = Cine.ramp(it.keys, s)
			if k ~= it.level or k > 0 then
				it.level = k
				it.apply(k)
			end
		end
	end
	function tail.drain(seconds)
		local left = items
		items = {} -- step() has nothing to fight over any more
		local t0 = os.clock()
		local conn: RBXScriptConnection? = nil
		local function run()
			local k = if seconds <= 0 then 0 else 1 - math.clamp((os.clock() - t0) / seconds, 0, 1)
			for _, it in left do
				if it.level > 0 then
					it.apply(it.level * k * k)
				end
			end
			if k == 0 and conn then
				conn:Disconnect()
			end
		end
		run()
		if seconds > 0 then
			conn = RunService.Heartbeat:Connect(run)
		end
	end
	return tail
end

-- ===== the heat wake =====
-- Beams from the shield back along the path the pod really flew. A Trail is laid down in the world: switch it off, or
-- cut to another place, and its end hangs in the air with a square edge while the pod flies on. This one is always
-- joined to the pod, and gets shorter by itself as the pod slows.
export type Layer = { width: number, spread: number, seconds: number, color: ColorSequence, alpha: number }
export type Wake = { level: Apply, step: (path: (s: number) -> CFrame, s: number) -> () }

function FxTail.wake(hull: BasePart, nose: CFrame, holder: Instance, layers: { Layer }): Wake
	local front = Instance.new("Attachment")
	front.Name, front.Parent = "WakeFront", hull
	front.WorldPosition = nose.Position
	local anchor = Instance.new("Part")
	anchor.Name, anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.Transparency, anchor.Size = "WakeTail", true, false, false, false, 1, Vector3.one * 0.05
	anchor.Parent = holder
	type Strip = { beam: Beam, layer: Layer, tail: Attachment }
	local strips: { Strip } = {}
	for _, l in layers do
		local a = Instance.new("Attachment")
		a.Parent = anchor
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1, b.FaceCamera, b.Segments, b.Enabled = front, a, true, 12, false
		b.LightEmission, b.LightInfluence, b.Color = 1, 0, l.color
		b.Width0, b.Width1 = l.width * 0.7, l.width * l.spread
		b.Parent = hull
		table.insert(strips, { beam = b, layer = l, tail = a })
	end
	local shown = -1
	local wake = {} :: Wake
	function wake.level(k)
		k = math.round(k * 40) / 40
		if k == shown then
			return
		end
		shown = k
		for _, st in strips do
			local a = st.layer.alpha * k
			st.beam.Enabled = k > 0
			st.beam.Transparency = NumberSequence.new({ -- its front is inside the hull; its end is gone before it ends
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.16, 1 - a), NumberSequenceKeypoint.new(0.45, 1 - a * 0.6), NumberSequenceKeypoint.new(1, 1),
			})
		end
	end
	function wake.step(path, s)
		if shown <= 0 then
			return
		end
		local here = path(s)
		local back = here.UpVector
		front.WorldAxis = back
		anchor.CFrame = CFrame.new(here.Position)
		for _, st in strips do
			local there = path(s - st.layer.seconds)
			st.tail.WorldPosition, st.tail.WorldAxis = there.Position, there.UpVector
			local pull = (there.Position - front.WorldPosition).Magnitude / 3
			st.beam.CurveSize0, st.beam.CurveSize1 = pull, pull
		end
	end
	return wake
end

return FxTail
