--!strict
-- The drop bay's layout data and the script that assembles it (tests/Tools).
return function(_Shared: any)
	-- Keep the builder and fixture on the same revision after a Rojo refresh.
	local Tools = game:GetService("ServerStorage").Tests.Tools:Clone()
	local L = require(Tools.DropBayLayout) :: any
	local slide = require(_Shared.Config.ChutePath)
	-- stand-in kit, shrunk and turned round the way an importer might
	local function fakeKit(scale: number, yaw: number): Folder
		local kit, groups = Instance.new("Folder"), {} :: { [string]: Model }
		local turn = CFrame.Angles(0, yaw, 0)
		for name, m in L.meshes do
			local g = groups[m[1]]
			if not g then
				g = Instance.new("Model")
				g.Parent, groups[m[1]] = kit, g
			end
			local p = Instance.new("Part")
			p.Name, p.Size = name .. ".001", Vector3.new(m[6], m[7], m[8]) * scale -- named the way the real import came in
			p.CFrame = CFrame.new(300, 5, 40) * CFrame.new(turn:VectorToWorldSpace(Vector3.new(m[3], m[4], m[5])) * scale)
			p.Parent = g
		end
		return kit
	end
	return {
		["every placed piece exists in the kit"] = function(t)
			for _, row in L.place do
				t.ok(L.meshes[row[1]], row[1])
			end
		end,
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
		["a turned and shrunken import still assembles true to size"] = function(t)
			local kit = fakeKit(0.5, math.pi)
			local Build = require(Tools.DropBayBuild) :: any
			local ship, msg = Build.build(kit)
			local ok, err = pcall(function()
				t.ok(msg:find(`placed {#L.place} of {#L.place}`), msg)
				local spots = 0
				local plan = _Shared.Rules:FindFirstChild("BayPlan")
				t.ok(plan ~= nil, "Missing workshop layout")
				local bay = require(plan)
				bay.apply(ship)
				bay.apply(ship)
				local stands = 0
				for _, p in ship.Collision:GetChildren() do
					if p.Name == "Stand" then
						stands += 1
						local at = ship:GetPivot():PointToObjectSpace(p.Position)
						local aligned = false
						for _, station in bay.stations do
							if (at - station.stand.Position - Vector3.new(0,4,0)).Magnitude < 0.01 then aligned = true end
						end
						t.ok(aligned, "Stand off display")
					elseif p.Name == "BayDeck" then
						t.near(p.Size.X, 30, 0.01)
					elseif p.Name == "PlatformRail" then
						local at = ship:GetPivot():PointToObjectSpace(p.Position)
						if at.Z > 16 then
							at = bay.aft:PointToObjectSpace(at) -- the after end is the forward one turned round
						end
						if math.abs(at.X) < 0.1 then
							t.ok(at.Z < -15.5, "Rear guard blocks bridge entrances")
						elseif p.Size.X < 1 then
							t.ok(at.Z - p.Size.Z/2 > -11.5, "Side guard crosses bridge")
						end
					elseif p.Name == "BridgeRail" then
						local axis = ship:GetPivot():VectorToObjectSpace(p.CFrame.LookVector)
						t.near(math.abs(axis.Z), 0.659, 0.01)
					elseif p.Name == "Stairs" then
						t.near(p.Size.X, 8, 0.01)
					end
				end
				t.eq(stands, 4)
				local shows, ways = 0, { [-1] = true, [1] = true }
				for _, p in ship.Collision:GetChildren() do
					local at = ship:GetPivot():PointToObjectSpace(p.Position)
					if p.Name == "GunShow" then
						shows += 1
						t.ok(at.X < -32 and at.X > -55, "in the armory")
						t.ok(math.abs(at.Z - 8) - p.Size.Z / 2 > 5, "it leaves room to walk past the loader's crate")
					end
					for side in ways do -- both doors: nothing in them at chest height
						local half = p.Size / 2
						if math.abs(at.X - side * 29.4) < half.X and math.abs(at.Z - 8) < half.Z + 1.5 and math.abs(at.Y - 4) < half.Y then
							ways[side] = false
						end
					end
				end
				t.eq(shows, #bay.guns)
				t.ok(ways[1] and ways[-1], `a door is blocked: right {ways[1]}, left {ways[-1]}`)
				for _, station in bay.stations do
					t.ok(math.abs(station.demo.Z-8) >= 5.5, "Demo blocks aisle")
					t.ok(math.abs(station.stand.Z-8) >= 5.5, "Display blocks aisle")
					t.ok((station.stand.Position-station.demo).Magnitude > 6, "Demo overlaps display")
				end
				for _, d in ship:GetChildren() do
					if d:HasTag("ShipSpot") then
						spots += 1
						t.ok(d.CFrame.LookVector.Z < -0.99, "arrivals face the pods")
					end
				end
				t.eq(spots, 4)
				for index = 1, 4 do
					local pod = ship:FindFirstChild("Pod" .. index, true)
					t.ok(pod, `pod {index} hangs in the bay`)
					local turn, side = bay.pod(index)
					local at = (ship:GetPivot() * turn):PointToObjectSpace(pod:GetPivot().Position)
					t.ok(at.X * side > 8 and at.Z < -14, `pod {index} on its own side of its own end`)
				end
				local solid = RaycastParams.new()
				solid.FilterType, solid.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { ship }
				solid.RespectCanCollide = true
				ship.Parent = workspace
				for x = -26, 26, 2 do
					for z = -28, 46, 2 do
						t.ok(workspace:Raycast(ship:GetPivot() * Vector3.new(x, 16, z), Vector3.new(0, -19, 0), solid), `a hole at {x}, {z}`)
					end
				end
				ship.Parent = nil
				local deck = ship:FindFirstChild("Deck_Plate_Deck", true) :: BasePart
				t.near(deck.Size.X, L.meshes.Deck_Plate_Deck[6], 0.01, "size restored")
			end)
			ship:Destroy()
			kit:Destroy()
			if not ok then
				error(err, 0)
			end
		end,
	}
end
