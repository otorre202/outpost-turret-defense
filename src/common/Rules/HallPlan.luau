--!strict
-- The hall of honor (owner, 2026-12-30: "a room to display the suits, grand and awesome like a hall of fame"): a passage off the after end of
-- the bay into a round, domed hall of twelve sides. You walk past the suits from the first to the one nobody has yet; the place next to
-- the first is yours. Where things are, in the ship's own space, and what you bump into. Drawing: blender Hall_Kit_v01 (vault Assets).
local HallPlan = {}
local V, turn = Vector3.new, CFrame.Angles

HallPlan.CENTER = V(84.5, 0, 26.6) -- of its floor
HallPlan.APOTHEM = 20 -- from there to each side
HallPlan.WAY = { from = 28.4, to = 64.15, wide = 6.4, tall = 9, bay = 5 } -- the passage, along X, to the wall of the hall
HallPlan.FRONT = 27.5 -- the wall of the hangar its front stands in: from one column to the next (z 17.5 to 30.5)
HallPlan.STAND, HallPlan.TOP = 18.4, 1.7 -- a pedestal: from the middle, and how high
HallPlan.APEX = { at = 15.4, step = 1.5 } -- the last one stands on steps, in front of the sun
HallPlan.STEPS = { 9.4, 7.9, 6.4 } -- their radii about the middle of the last wall
HallPlan.SUITS = { 7, 9, 3, 11, 1, 0 } -- the side each suit (ArmorRules) has, counted from the far end; the way in is 6
HallPlan.YOU = 5
HallPlan.BANNERS = { 2, 4, 8, 10 }

-- Side k, seen from the middle: X goes out to it.
function HallPlan.side(k: number): CFrame
	return CFrame.new(HallPlan.CENTER) * turn(0, math.rad(30 * k), 0)
end
-- What stands there looks along -Z, into the hall. Its feet.
function HallPlan.stand(k: number): CFrame
	local apex = k == HallPlan.SUITS[#HallPlan.SUITS]
	return HallPlan.side(k) * CFrame.new(if apex then HallPlan.APEX.at else HallPlan.STAND, HallPlan.TOP + (if apex then HallPlan.APEX.step else 0), 0) * turn(0, math.pi / 2, 0)
end
-- The plate that says who it is: on the floor, X away from who reads it.
function HallPlan.plate(k: number): CFrame
	return HallPlan.side(k) * CFrame.new(if k == HallPlan.SUITS[#HallPlan.SUITS] then 9.6 else 14.2, 0, 0)
end

-- The ship as it is built (BayPlan) gets a way in, and floors and walls to stand on and bump into.
function HallPlan.solids(ship: Model, origin: CFrame, solids: Instance)
	local way, z = HallPlan.WAY, HallPlan.CENTER.Z
	local near, far = z - way.wide / 2, z + way.wide / 2
	local function solid(name: string, cf: CFrame, size: Vector3, round: boolean?)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Material = name, size, origin * cf, Enum.Material.Marble -- for the footsteps
		p.Anchored, p.CanTouch, p.Transparency, p.CastShadow = true, false, 1, false
		if round then
			p.Shape, p.Size, p.CFrame = Enum.PartType.Cylinder, V(size.Y, size.X, size.Z), origin * cf * turn(0, 0, math.pi / 2)
		end
		p.Parent = solids
	end
	local function span(p: BasePart, from: number, to: number, across: Vector3) -- from, to: along Z. across: its own axis that lies there
		local at = origin:PointToObjectSpace(p.Position)
		p.Size += across * ((to - from) - p.Size:Dot(across))
		p.CFrame = p.CFrame.Rotation + origin:PointToWorldSpace(V(at.X, at.Y, (from + to) / 2))
	end
	for _, p in ship:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		local at, group = origin:PointToObjectSpace(p.Position), (p.Parent :: Instance).Name
		if group == "Bay_Shell_Structure" and p.Name:match("^Wall_Panel") and at.X > 27 and at.X < 29.2 and math.abs(at.Z - 24) < 0.7 then
			p:Destroy() -- the front (Assets.HallKit) fills this wall from column to column
		elseif group == "Bay_Shell_Structure" and p.Name:match("^Wall_Panel") and at.X > 30 and at.X < 32 and math.abs(at.Z - 21.5) < 0.7 then
			span(p, 15, 21.7, Vector3.xAxis) -- the turret bay's wall ran on behind it
		elseif group == "Props" and p.Name:match("^Crate") and at.X > 20 and math.abs(at.Z - 20.8) < 0.8 then
			p.CFrame += origin:VectorToWorldSpace(V(0.3, 0, 22)) -- and two more before its panel
		elseif group == "OuterShell" and at.X > 37 and at.X < 39 and at.Z > 30 then
			span(p, far + 1.2, at.Z + p.Size.Z / 2, Vector3.zAxis)
		elseif group == "OuterShell" and at.X > 45 and at.X < 53 and math.abs(at.Z - 23.2) < 0.3 then
			span(p, near - 1.1, near - 0.8, Vector3.zAxis)
		elseif group == "Props" and p.Name:match("^Crate") and at.X > 20 and math.abs(at.Z - 25.3) < 0.8 then
			p.CFrame += origin:VectorToWorldSpace(V(0.6, 0, 12.6)) -- two boxes stood in the way
		elseif group == "Collision" and p.Name == "Wall" and at.X > 0 and at.Z > 12.5 then
			local rest, stop = p:Clone(), at.Z + p.Size.Z / 2
			span(p, at.Z - p.Size.Z / 2, near, Vector3.zAxis)
			span(rest, far, stop, Vector3.zAxis)
			rest.Parent = solids
		end
	end
	local long, mid = way.to - way.from, (way.from + way.to) / 2
	solid("HallWay", CFrame.new(mid, -1, z), V(long, 2, way.wide + 2))
	solid("HallWay", CFrame.new(mid, way.tall + 1, z), V(long, 2, way.wide + 2))
	for _, s in { -1, 1 } do
		solid("HallWay", CFrame.new(mid + 1, way.tall / 2, z + s * (way.wide / 2 + 0.5)), V(long - 2, way.tall, 1))
	end
	for _, at in { { 16.5, 22.1 }, { 22.1, 23.3 }, { 29.9, 31 } } do -- the ledge and panel, and the frame round the door
		solid("HallFront", CFrame.new(HallPlan.FRONT - 0.45, 5, (at[1] + at[2]) / 2), V(1.3, 10, at[2] - at[1]))
	end
	local wall = HallPlan.APOTHEM * math.tan(math.pi / 12) * 2 + 0.8
	solid("HallFloor", CFrame.new(HallPlan.CENTER - V(0, 1, 0)), V(42, 2, 42))
	solid("HallRoof", CFrame.new(HallPlan.CENTER + V(0, 28.5, 0)), V(42, 2, 42))
	for k = 0, 11 do
		local side = HallPlan.side(k)
		if k == 6 then
			for _, s in { -1, 1 } do
				local w = (wall - way.wide) / 2
				solid("HallWall", side * CFrame.new(21.2, 7, s * (way.wide / 2 + w / 2)), V(2, 14, w))
			end
			solid("HallWall", side * CFrame.new(21.2, 11.4, 0), V(2, 5.2, wall))
		else
			solid("HallWall", side * CFrame.new(21.2, 7, 0), V(2, 14, wall))
		end
	end
	for i, r in HallPlan.STEPS do
		solid("HallStep", HallPlan.side(0) * CFrame.new(HallPlan.APOTHEM + 0.2, i * 0.5 - 0.25, 0), V(2 * r, 0.5, 2 * r), true)
	end
	for _, k in { HallPlan.YOU, table.unpack(HallPlan.SUITS) } do
		local at = HallPlan.stand(k)
		solid("HallStand", at * CFrame.new(0, -HallPlan.TOP / 2, 0), V(5.2, HallPlan.TOP, 5.2) * (if k == 0 then V(1.3, 1, 1.3) else Vector3.one), true)
		solid("HallStand", at * CFrame.new(0, 5, 0), V(4, 10, 2.6))
		solid("HallPlate", HallPlan.plate(k) * CFrame.new(0, 1.3, 0), V(1.2, 2.6, 3.4))
	end
end

return table.freeze(HallPlan)
