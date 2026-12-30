--!strict
-- What a blast throws about: broken stones and torn plate, never boxes (owner, 2026-12-29). Three rocks from Blender, squashed, turned and
-- tinted another way each time; hammered flat they are scraps of armour. Debris flies them; the big ones drag dust or fire behind them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = require(script.Parent:WaitForChild("Debris"))
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local curve = Sheets.curve

local Rubble = {}
local V, C = Vector3.new, Color3.fromRGB
local HOT, IRON = C(255, 138, 48), C(58, 54, 50)
local rocks: { MeshPart } = {}
for _, r in ReplicatedStorage:WaitForChild("Assets"):WaitForChild("DropRocks"):GetChildren() do
	if r:IsA("MeshPart") then
		table.insert(rocks, r)
	end
end

local function any(from: number, to: number): number
	return from + (to - from) * math.random()
end

local function piece(size: Vector3, material: Enum.Material, color: Color3, at: Vector3): MeshPart
	local p = rocks[math.random(#rocks)]:Clone()
	p.Size, p.Material, p.Color = size, material, color
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, size.Magnitude > 1.2
	p.CFrame = CFrame.new(at) * CFrame.Angles(any(0, 6), any(0, 6), any(0, 6))
	return p
end

-- size: studs across.
function Rubble.stone(at: Vector3, size: number, color: Color3): MeshPart
	return piece(V(size * any(0.75, 1.25), size * any(0.5, 0.9), size * any(0.85, 1.4)), Enum.Material.Rock, color:Lerp(Color3.new(), any(0.1, 0.45)), at)
end

-- hot: it glows when it leaves, and cools on the way.
function Rubble.shard(at: Vector3, size: number, hot: boolean?): MeshPart
	local p = piece(V(size * any(0.6, 1.1), size * any(0.08, 0.2), size * any(0.9, 1.9)), if hot then Enum.Material.Neon else Enum.Material.CorrodedMetal, if hot then HOT else IRON:Lerp(Color3.new(), any(0, 0.4)), at)
	if hot then
		TweenService:Create(p, TweenInfo.new(any(0.7, 1.3), Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Color = C(70, 22, 10) }):Play()
		task.delay(1.35, function()
			p.Material, p.Color = Enum.Material.CorrodedMetal, IRON
		end)
	end
	return p
end

-- Earth that comes off it on the way. seconds: until it stops.
function Rubble.dust(p: BasePart, size: number, color: Color3, seconds: number)
	local e = Sheets.emitter(p, Sheets.SMOKE, {
		Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(0, 1.5), SpreadAngle = Vector2.new(180, 180), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), Rate = 26,
		Size = curve({ 0, size * 0.8, 1, size * 2.4 }), Color = ColorSequence.new(color), LightInfluence = 1, Transparency = curve({ 0, 0.35, 0.4, 0.6, 1, 1 }),
	})
	task.delay(seconds, function()
		e.Rate = 0
	end)
end

-- Out of the ground at `at`: many small ones that go far, a few big ones that don't. count: with the big ones. trails: how many drag dust.
function Rubble.spray(at: Vector3, count: number, big: number, push: number, color: Color3, trails: number)
	for i = 1, count do
		local u = math.random() ^ 2.4 -- most are gravel
		local size = big * (0.16 + 0.84 * u)
		local side, steep = math.random() * 2 * math.pi, any(0.55, 1.35) -- radians up from flat
		local way = V(math.cos(side) * math.cos(steep), math.sin(steep), math.sin(side) * math.cos(steep))
		local stone = Rubble.stone(at + way * any(0.2, 1) + V(0, 0.4, 0), size, color)
		if i <= trails then
			Rubble.dust(stone, size, color, any(0.7, 1.1))
		end
		Debris.throw({ stone }, way * push * any(0.6, 1.15) * (1.25 - 0.55 * u), V(any(-1, 1), any(-1, 1), any(-1, 1)) * (22 - 12 * u), any(5, 10))
	end
end

return Rubble
