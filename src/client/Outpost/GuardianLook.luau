--!strict
-- Our gunship as an object: its parts, engines, flames, gun light and the engine that can burn. Guardian.client, Strike.client and Ferry.client fly it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("AirRules"))
local Burning = require(script.Parent:WaitForChild("Burning"))
local Debris = require(script.Parent:WaitForChild("Debris"))
local kit = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Guardian")

local V, turn = Vector3.new, CFrame.Angles
local CYAN, PALE = Color3.fromRGB(70, 225, 255), Color3.fromRGB(210, 248, 255)
local WRECK = 14 -- seconds its pieces lie there
local PODS = { V(7, 4.48, 0), V(8.5, 4.22, 0) } -- the rocket pods, on the right

export type Piece = { at: CFrame, parts: { BasePart }, rel: { CFrame } }
export type Look = {
	model: Model, heart: Part, muzzle: Attachment, shine: PointLight, spark: ParticleEmitter, burn: Part, flame: ParticleEmitter, smoke: ParticleEmitter, rails: { Piece },
	place: (ship: CFrame, tilt: number, spin: number, gaze: number, gun: number) -> (), -- engines down by tilt, barrels turned by spin, its top turret by gaze; gun: 1 the right one fires, -1 the left
	shatter: (at: Vector3) -> (), -- it comes apart; destroy the model after it
}

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
end

-- load: the mesh under its wings, "Missile" or "Bomb"; nil: nothing hangs there, it carries people (Ferry.client).
return function(load: string?): Look
	local look = Instance.new("Model")
	look.Name = "GuardianLook"
	local parts, places = {} :: { BasePart }, {} :: { CFrame }
	local function piece(name: string, at: CFrame): Piece
		local it: Piece = { at = at, parts = {}, rel = {} }
		for _, mesh in { name, name .. "Glow" } do
			local src = kit:FindFirstChild(mesh)
			if src and src:IsA("BasePart") then
				local p = src:Clone()
				still(p)
				p.CastShadow, p.Parent = not mesh:find("Glow"), look
				table.insert(it.parts, p)
				table.insert(it.rel, src.PivotOffset:Inverse())
			end
		end
		return it
	end
	local body = { piece("Nose", CFrame.identity), piece("Glass", CFrame.identity), piece("Core", CFrame.identity), piece("Tail", CFrame.identity), piece("WingL", CFrame.new(-5.5, 6.1, 0)), piece("WingR", CFrame.new(5.5, 6.1, 0)) }
	for _, at in if load then PODS else {} do
		for _, s in { 1, -1 } do
			table.insert(body, piece("RocketPod", CFrame.new(at * V(s, 1, 1))))
		end
	end
	local rails = {}
	for i, at in if load then Rules.RAILS else {} do
		rails[i] = piece(load :: string, CFrame.new(at.X, 4.21, 0))
	end
	local engines = { piece("Engine", CFrame.new(-4.05, 2.95, 2.6)), piece("Engine", CFrame.new(4.05, 2.95, 2.6)) }
	local barrels = { [-1] = piece("Barrels", CFrame.new(-2.3, 0.9, -14.2)), [1] = piece("Barrels", CFrame.new(2.3, 0.9, -14.2)) }
	local top = piece("Turret", CFrame.new(0, 9.3, 0))

	local heart = Instance.new("Part") -- carries its lights, its noise and its fire
	heart.Name, heart.Size, heart.Transparency, heart.CastShadow = "Heart", V(4, 1, 4), 1, false
	still(heart)
	heart.Parent = look
	local muzzle = Instance.new("Attachment") -- OutpostSound's bolts start here
	muzzle.Name, muzzle.Parent = "Muzzle", heart
	local shine, spark = Instance.new("PointLight"), Instance.new("ParticleEmitter")
	shine.Color, shine.Range, shine.Brightness, shine.Parent = CYAN, 24, 0, muzzle
	spark.Texture, spark.Rate, spark.Lifetime, spark.Speed, spark.LightEmission, spark.LightInfluence = "rbxasset://textures/particles/sparkles_main.dds", 0, NumberRange.new(0.04, 0.09), NumberRange.new(0, 5), 1, 0
	spark.Size, spark.Color, spark.Rotation, spark.Parent = NumberSequence.new(3.4, 0.8), ColorSequence.new(PALE, CYAN), NumberRange.new(0, 360), muzzle
	local under = Instance.new("PointLight")
	under.Color, under.Range, under.Brightness, under.Parent = CYAN, 22, 1.4, heart
	local plumes = {} :: { Attachment }
	for i = 1, 2 do -- the plasma out of an engine
		local jet, flame = Instance.new("Attachment"), Instance.new("ParticleEmitter")
		flame.Texture, flame.Rate, flame.Lifetime, flame.Speed, flame.SpreadAngle = "rbxasset://textures/particles/fire_main.dds", 70, NumberRange.new(0.1, 0.2), NumberRange.new(26, 34), Vector2.new(4, 4)
		flame.Size, flame.Rotation, flame.RotSpeed = NumberSequence.new(2.5, 0.7), NumberRange.new(0, 360), NumberRange.new(-200, 200)
		flame.Color, flame.Transparency = ColorSequence.new(PALE, Color3.fromRGB(30, 130, 255)), NumberSequence.new(0.35, 1)
		flame.LightEmission, flame.LightInfluence, flame.Brightness, flame.LockedToPart, flame.Parent, jet.Parent = 1, 0, 2.5, true, jet, heart
		plumes[i] = jet
	end
	local burn = Instance.new("Part") -- the engine that catches it
	burn.Name, burn.Size, burn.Transparency, burn.CastShadow = "Burn", V(2, 1, 2), 1, false
	still(burn)
	burn.Parent = look
	local flame, smoke = Burning.emitters(burn, 3)
	local nozzles = {} :: { CFrame }
	local function put(it: Piece, at: CFrame)
		for i, p in it.parts do
			table.insert(parts, p)
			table.insert(places, at * it.rel[i])
		end
	end
	local function place(ship: CFrame, tilt: number, spin: number, gaze: number, gun: number)
		table.clear(parts)
		table.clear(places)
		for _, it in body do
			put(it, ship * it.at)
		end
		for _, it in rails do
			put(it, ship * it.at)
		end
		for i, it in engines do
			local jet = ship * it.at * turn(tilt, 0, 0)
			put(it, jet)
			nozzles[i] = jet * CFrame.new(0, 0, 3.6) * turn(math.pi / 2, 0, 0)
		end
		for s, it in barrels do
			put(it, ship * it.at * turn(0, 0, spin * s))
		end
		put(top, ship * top.at * turn(0, gaze, 0))
		Workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
		heart.CFrame = ship * CFrame.new(0, 2, 0)
		burn.CFrame = CFrame.new(ship * V(4.05, 4, 3))
		for i, jet in plumes do
			jet.WorldCFrame = nozzles[i]
		end
		muzzle.WorldPosition = ship * (Rules.GUN * V(gun, 1, 1))
	end
	local function shatter(at: Vector3)
		local all = { top, engines[1], engines[2], barrels[-1], barrels[1] }
		for _, list in { body, rails } do
			for _, it in list do
				table.insert(all, it)
			end
		end
		for _, it in all do
			for _, p in it.parts do
				if p.Name:find("Glow") then -- no power
					p.Material, p.Color = Enum.Material.Metal, Color3.fromRGB(22, 34, 38)
				end
			end
			if it.parts[1] then
				Debris.scatter(it.parts, at, Vector3.zero, 24 + 10 * math.random(), WRECK + 3 * math.random())
			end
		end
	end
	return { model = look, heart = heart, muzzle = muzzle, shine = shine, spark = spark, burn = burn, flame = flame, smoke = smoke, rails = rails, place = place, shatter = shatter }
end
