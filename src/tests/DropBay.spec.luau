--!strict
-- The drop bay's layout data and the script that assembles it (tests/Tools).
return function(_Shared: any)
	local Tools = game:GetService("ServerStorage").Tests.Tools
	local L = require(Tools.DropBayLayout:Clone()) :: any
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
			local a, b = L.slide.left, L.slide.right
			t.eq(#a, #b)
			for i, row in a do
				t.near(row[2], -b[i][2], 0.01, "mirrored")
				t.ok(b[i][2] > 7, "clear of the centre line")
			end
			t.ok(a[#a][3] < -45, "out of the belly")
		end,
		["the shaft is a straight shot down once the lean is out of it"] = function(t)
			for _, side in { "left", "right" } do
				for _, row in L.slide[side] do
					if row[1] >= 24 then
						t.near(row[9], 1, 1e-3, `{side} {row[1]}: straight down`)
					end
				end
			end
		end,
		["a turned and shrunken import still assembles true to size"] = function(t)
			local kit = fakeKit(0.5, math.pi)
			local Build = require(Tools.DropBayBuild:Clone()) :: any
			local ship, msg = Build.build(kit)
			local ok, err = pcall(function()
				t.ok(msg:find(`placed {#L.place} of {#L.place}`), msg)
				local spots = 0
				for _, d in ship:GetChildren() do
					if d:HasTag("ShipSpot") then
						spots += 1
						t.ok(d.CFrame.LookVector.Z < -0.99, "arrivals face the pods")
					end
				end
				t.eq(spots, 2)
				local solid = RaycastParams.new()
				solid.FilterType, solid.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { ship }
				solid.RespectCanCollide = true
				ship.Parent = workspace
				for x = -26, 26, 2 do
					for z = -28, 28, 2 do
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
