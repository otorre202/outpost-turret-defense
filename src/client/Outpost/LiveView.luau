--!strict
-- The fight on the planet, live on a screen somewhere else. Roblox can't point a second camera at the world, only at copies inside a
-- ViewportFrame, so this keeps one: the ground (the field kit's relief of the beachhead), what stands near whoever you watch, and
-- everything that moves there, put where the real thing is before every picture: soldiers, enemies, turrets, tanks, ships, bolts, blasts.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LiveView = {}
export type LiveView = { step: (camera: CFrame, middle: Vector3, dt: number) -> (), clear: () -> () }

local KEEP = { SurfaceAppearance = true, Decal = true, Texture = true, SpecialMesh = true, BlockMesh = true, CylinderMesh = true }
local NOT = { Camera = true, Terrain = true, LongWatch = true, OutpostArena = true, Surf = true, Gadgets = true } -- of Workspace's children

local function copy(src: BasePart, world: Instance): BasePart
	local p = src:Clone()
	for _, d in p:GetChildren() do
		if not KEEP[d.ClassName] then
			d:Destroy()
		end
	end
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.LocalTransparencyModifier = true, false, false, false, false, 0
	p.Parent = world
	return p
end

-- low: a phone, or low graphics: less far, and the small things left out.
function LiveView.new(frame: ViewportFrame, low: boolean): LiveView
	local world, camera = Instance.new("WorldModel"), Instance.new("Camera")
	camera.FieldOfView, camera.Parent, frame.CurrentCamera, world.Parent = 70, frame, camera, frame
	local FAR, SMALL, NEAR = if low then 75 else 130, if low then 1.6 else 0.9, if low then 90 else 170 -- studs: what stands, how big it has to be, and what moves

	local relief = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("FieldKit"):WaitForChild("Relief_Land") :: BasePart
	local land = copy(relief, world)
	local seat = relief.PivotOffset:Inverse()
	land.PivotOffset, land.Size = CFrame.identity, relief.Size * 100
	land.CFrame = CFrame.new(0, 0, -100) * (seat.Rotation + seat.Position * 100) -- drawn at a hundredth, round that point of the map
	land.Material, land.Color = Enum.Material.Ground, Color3.fromRGB(126, 104, 84)
	local plain = Instance.new("Part")
	plain.Anchored, plain.Size, plain.CFrame, plain.Color, plain.Material, plain.Parent = true, Vector3.new(2000, 1, 2000), CFrame.new(0, -4.5, 0), Color3.fromRGB(58, 62, 70), Enum.Material.SmoothPlastic, world

	local stands: { [BasePart]: BasePart }, moves: { [BasePart]: BasePart } = {}, {}
	local arena: { BasePart } = {}
	local scan, find, index = 0, 0, 1

	-- Everything that moves, near enough. A soldier aboard is not down there.
	local function movers(middle: Vector3): { [BasePart]: true }
		local list: { [BasePart]: true } = {}
		local function add(root: Instance)
			local near = if root:IsA("Model") then (root:GetPivot().Position - middle).Magnitude < NEAR elseif root:IsA("BasePart") then (root.Position - middle).Magnitude < NEAR else true
			if not near then
				return
			end
			if root:IsA("BasePart") then
				list[root] = true
			end
			for _, d in root:GetDescendants() do
				if d:IsA("BasePart") then
					list[d] = true
				end
			end
		end
		for _, child in Workspace:GetChildren() do
			local who = if child:IsA("Model") then Players:GetPlayerFromCharacter(child) else nil
			if NOT[child.Name] or who and who:GetAttribute("Aboard") ~= false then
				continue
			elseif child:IsA("Folder") then
				for _, inside in child:GetChildren() do
					add(inside)
				end
			else
				add(child)
			end
		end
		return list
	end

	return {
		step = function(at, middle, dt)
			scan -= dt
			if scan <= 0 then
				scan = 0.2
				local now = movers(middle)
				for src in now do
					local seen = src.Transparency < 0.98 and src.LocalTransparencyModifier < 0.98
					if seen and not moves[src] and src.Size.Magnitude > (if low then 0.5 else 0.25) then
						moves[src] = copy(src, world)
					end
				end
				for src, p in moves do
					if not now[src] then
						p:Destroy()
						moves[src] = nil
					end
				end
			end
			-- what stands: a slice of the map each time, so nothing hitches
			find -= dt
			if find <= 0 then
				find = 20
				table.clear(arena)
				for _, d in (Workspace:FindFirstChild("OutpostArena") :: Instance):GetDescendants() do
					if d:IsA("BasePart") and d.Transparency < 0.9 and d.Size.Magnitude > SMALL then
						table.insert(arena, d)
					end
				end
			end
			for _ = 1, math.min(60, #arena) do
				index = index % #arena + 1
				local src = arena[index]
				local close = src.Parent ~= nil and (src.Position - middle).Magnitude - src.Size.Magnitude / 2 < FAR * (if src.Size.Magnitude > 24 then 6 else 1) -- the wreck on the horizon too
				if close and not stands[src] then
					stands[src] = copy(src, world)
				elseif not close and stands[src] then
					stands[src]:Destroy()
					stands[src] = nil
				end
			end
			for src, p in moves do
				p.CFrame = src.CFrame
				p.Transparency = 1 - (1 - src.Transparency) * (1 - src.LocalTransparencyModifier)
				if p.Size ~= src.Size then
					p.Size = src.Size
				end
			end
			local sun = Lighting:GetSunDirection()
			frame.LightDirection = -sun
			frame.LightColor, frame.Ambient = Color3.fromRGB(255, 196, 150), Color3.fromRGB(122, 116, 132)
			camera.CFrame = at
		end,
		clear = function()
			for _, list in { stands, moves } do
				for _, p in list do
					p:Destroy()
				end
				table.clear(list)
			end
			scan, find, index = 0, 0, 1
		end,
	}
end

return LiveView
