--!strict
-- The Long Watch as it stands in the place (tests/Tools/LongWatchBuild), and where BayPlan, HallPlan and Loader say things are.
return function(_Shared: any)
	local slide = require(_Shared.Config.ChutePath)
	local bay, hall, loader = require(_Shared.Rules.BayPlan), require(_Shared.Rules.HallPlan), require(_Shared.Rules.Loader)
	local ship = workspace:FindFirstChild("LongWatch") :: Model
	local O = ship:GetPivot()
	local solid = RaycastParams.new()
	solid.FilterType, solid.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { (ship :: any).Collision }
	local V = Vector3.new
	local function floor(x: number, z: number): number? -- how high you stand there
		local hit = workspace:Raycast(O * V(x, 9, z), V(0, -12, 0), solid)
		return hit and O:PointToObjectSpace(hit.Position).Y
	end
	local function free(from: Vector3, to: Vector3): boolean -- a soldier fits through
		return workspace:Spherecast(O * from, 1, O:VectorToWorldSpace(to - from), solid) == nil
	end
	return {
		["the chutes mirror each other, stay apart and leave under the ship"] = function(t)
			local a, b = slide.left, slide.right
			t.eq(#a, #b)
			for i, row in a do
				t.near(row[2], -b[i][2], 0.01, "mirrored")
				t.ok(b[i][2] > 7, "clear of the centre line")
			end
			t.ok(a[#a][3] < -45, "out of the belly")
		end,
		["the shaft is a straight shot down once the lean is out of it"] = function(t)
			for _, side in { "left", "right" } do
				for _, row in slide[side] do
					if row[1] >= 24 then
						t.near(row[9], 1, 1e-3, `{side} {row[1]}: straight down`)
					end
				end
			end
		end,
		["no holes in the deck or the rooms, but the pits"] = function(t)
			for x = -58, 58, 2 do
				for z = -28, 46, 2 do
					local pit = math.abs(x) > 6.5 and math.abs(x) < 20 and (z < -9 or z > 25)
					local inside = math.abs(x) < 28.5 or z > -5 and z < 21 or x > 31 and z > 23 and z < 31
					if inside and not pit then
						t.ok(floor(x, z), `a hole at {x}, {z}`)
					end
				end
			end
		end,
		["you can walk from room to room"] = function(t)
			for name, way in {
				armory = { V(-20, 3, 8), V(-52, 3, 8) }, workshop = { V(20, 3, 8), V(56, 3, 8) }, out = { V(44, 3, 8), V(44, 3, 26.5) }, passage = { V(44, 3, 27), V(95, 3, 27) },
				forward = { V(0, 6.5, -11), V(0, 6.5, -17) }, after = { V(0, 6.5, 27), V(0, 6.5, 33) },
			} do
				t.ok(free(way[1], way[2]), name)
			end
		end,
		["four arrivals, on the open deck, facing the nearer pods"] = function(t)
			local spots = 0
			for _, d in ship:GetChildren() do
				if d:HasTag("ShipSpot") and d:IsA("BasePart") then
					spots += 1
					local at = O:ToObjectSpace(d.CFrame)
					t.near(floor(at.X, at.Z) or 9, 0, 0.1, "on the deck")
					t.ok(at.LookVector.Z * (at.Z - 8) > 0.99 * math.abs(at.Z - 8), `{d.Name} looks the wrong way`)
				end
			end
			t.eq(spots, 4)
		end,
		["every pod hangs on its own side of its own end, by a bridge you can stand on"] = function(t)
			for index = 1, 4 do
				local turn, side = bay.pod(index)
				local pod = ship:FindFirstChild("Pod" .. index, true) :: Model
				local at = turn:PointToObjectSpace(O:PointToObjectSpace(pod:GetPivot().Position))
				t.ok(at.X * side > 8 and at.Z < -14, `pod {index}`)
				local edge = turn * V(side * 7.8, 0, -16.5)
				t.ok((floor(edge.X, edge.Z) or 0) > 3, `bridge {index}`)
				for _, name in { "Bridge" .. index, `Clamp{index}_ArmL`, `Clamp{index}_ArmR`, "Hoist_Cables_A" .. index } do
					t.ok((ship :: any).Moving:FindFirstChild(name), name)
				end
			end
		end,
		["every station is there and you can stand at it"] = function(t)
			for _, name in { "Armory", "ArmoryBench", "TurretWorkshop", "WeaponsLocker", "Gunsmith" } do
				local s = ship:FindFirstChild(name) :: BasePart
				t.ok(s and s:FindFirstChildOfClass("ProximityPrompt"), name)
			end
		end,
		["the loader keeps his feet on the deck and out of the furniture"] = function(t)
			for i = 0, math.floor(loader.ROUND * 2 / 0.1) do
				local at = loader.at(i * 0.1).place
				local y = floor(at.X, at.Z)
				t.ok(y and math.abs(y) < 0.1, `{at} stands on {y}`)
			end
		end,
		["turrets, suits and rooms are where the plan says"] = function(t)
			for kind, pad in bay.pads do
				t.eq(bay.room(pad), "workshop", kind)
				t.near(O:PointToObjectSpace((workspace:Raycast(O * (pad + V(2.6, 3, 2.6)), V(0, -6, 0), solid) :: any).Position).Y, 0.6, 0.1, kind)
			end
			for _, gun in bay.guns do
				t.eq(bay.room(gun.bay.Position), "armory", gun.id)
			end
			for _, k in { hall.YOU, table.unpack(hall.SUITS) } do
				t.eq(bay.room(hall.stand(k).Position), "hall", tostring(k))
			end
		end,
	}
end
