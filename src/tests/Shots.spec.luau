--!strict
-- Runs on the real map: a rebuilt one that forgot MapBuild.hittable fails here.
return function(Shared: any)
	local Shots = require(Shared.Shots) :: any
	local cover = workspace:FindFirstChild("OutpostArena") and (workspace :: any).OutpostArena.Cover
	return {
		["a shot meets the wrecks and crates you see, never the invisible box round them"] = function(t)
			local met, past = 0, 0
			for _, model in cover:GetChildren() do
				local box = model:FindFirstChild("Body")
				if box and box.CanCollide then
					for x = -0.49, 0.49, 0.14 do
						for y = -0.3, 0.49, 0.1 do
							local at, way = box.CFrame * Vector3.new(x * box.Size.X, y * box.Size.Y, 0), box.CFrame.LookVector * 14
							local hit = workspace:Raycast(at - way, way * 2, Shots.params())
							if hit then
								met += 1
								t.ok(hit.Instance:IsA("Terrain") or hit.Instance.Transparency < 1, `{model.Name}: an invisible {hit.Instance.Name}`)
							else
								past += 1
							end
						end
					end
				end
			end
			t.ok(met > 200 and past > 200, `{met} met something, {past} went past`)
		end,
		["feet still meet the boxes"] = function(t)
			local walk = RaycastParams.new()
			walk.RespectCanCollide, walk.FilterType, walk.FilterDescendantsInstances = true, Enum.RaycastFilterType.Include, { cover }
			for _, model in cover:GetChildren() do
				local box = model:FindFirstChild("Body")
				if box and box.CanCollide then
					local hit = workspace:Raycast(box.Position + Vector3.new(0, 20, 0), Vector3.new(0, -20, 0), walk)
					t.ok(hit ~= nil, model.Name)
				end
			end
		end,
	}
end
