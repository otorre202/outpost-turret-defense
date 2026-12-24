--!strict
-- Edit tool: walks the beachhead's waterline and prints the entries for Config/Shoreline. Run after MapBuild:
--   print(require(ServerStorage.Tests.Tools.ShoreTrace:Clone()).trace(require(ServerStorage.Tests.Tools.MapLayout:Clone())))
-- Leave out the entries at both ends where the sand is a cliff.
local Workspace = game:GetService("Workspace")

local ShoreTrace = {}
local STEP = 8 -- studs from one entry to the next

function ShoreTrace.trace(layout: any): string
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances, params.IgnoreWater = Enum.RaycastFilterType.Include, { Workspace.Terrain }, true
	local function ground(x: number, z: number): number
		local hit = Workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -120, 0), params)
		return if hit then hit.Position.Y else layout.SEA_BED
	end
	local function inland(x: number, z: number): (number, number)
		local gx, gz = layout.inland(x + 3, z) - layout.inland(x - 3, z), layout.inland(x, z + 3) - layout.inland(x, z - 3)
		local n = math.sqrt(gx * gx + gz * gz)
		return gx / n, gz / n
	end
	local function settle(x: number, z: number): (number, number) -- on to where the sand meets the sea
		for _ = 1, 8 do
			local nx, nz = inland(x, z)
			local step = math.clamp((ground(x, z) - 0.05) / 0.2, -3, 3) * 0.6
			x, z = x - nx * step, z - nz * step
		end
		return x, z
	end
	local x, z = settle(layout.COAST.west, -300)
	local line: { { number } } = {}
	while #line < 140 and x < 204 do
		local nx, nz = inland(x, z)
		local tx, tz = -nz, nx
		local last = line[#line]
		if (if last then tx * (x - last[1]) + tz * (z - last[2]) else tz) < 0 then
			tx, tz = -tx, -tz
		end
		table.insert(line, { x, z, nx, nz })
		x, z = settle(x + tx * STEP, z + tz * STEP)
	end
	for _ = 1, 3 do -- so the rows out at sea don't cross in a bay
		local soft = {}
		for i, v in line do
			local a, b = line[math.max(1, i - 1)], line[math.min(#line, i + 1)]
			local nx, nz = a[3] + v[3] * 2 + b[3], a[4] + v[4] * 2 + b[4]
			local n = math.sqrt(nx * nx + nz * nz)
			soft[i] = { v[1], v[2], nx / n, nz / n }
		end
		line = soft
	end
	local out = {}
	for _, v in line do
		local entry = string.format("\t{ %.1f, %.1f, %.2f, %.2f", v[1], v[2], v[3], v[4])
		for d = -4, 14, 2 do
			entry ..= string.format(", %.2f", ground(v[1] + v[3] * d, v[2] + v[4] * d))
		end
		table.insert(out, entry .. " },")
	end
	return table.concat(out, "\n")
end

return ShoreTrace
