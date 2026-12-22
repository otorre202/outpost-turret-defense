--!strict
-- Long Watch greybox (plan: "First playable extraction mission", step 2). Run in Studio Edit
-- through the MCP; it replaces Workspace.LongWatch. Blockout only: the art pass replaces the parts,
-- but keep the tagged ShipSpot parts (Index 1, 2) and the station names the scripts use.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ORIGIN = CFrame.new(0, 1000, 700) -- far above the map, out of every gameplay sightline
local W, L, H = 44, 72, 16 -- interior width (X), length (Z), height
local T = 2 -- wall thickness

local HULL = Color3.fromRGB(58, 62, 68) -- weathered gunmetal
local DECK = Color3.fromRGB(42, 45, 50)
local TRIM = Color3.fromRGB(28, 30, 34)
local CYAN = Color3.fromRGB(70, 220, 255) -- friendly tech

local old = workspace:FindFirstChild("LongWatch")
if old then
	old:Destroy()
end
local ship = Instance.new("Model")
ship.Name = "LongWatch"
ship.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- players teleport in; it must already be there

local function part(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?, parent: Instance?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = ORIGIN * at
	p.Color = color
	p.Material = material or Enum.Material.Metal
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent or ship
	return p
end

local function sign(name: string, text: string, at: CFrame, width: number)
	local s = part(name .. "Sign", Vector3.new(width, 2.4, 0.3), at, TRIM, Enum.Material.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = s
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = CYAN
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Parent = gui
	local strip = part(name .. "SignGlow", Vector3.new(width, 0.15, 0.35), at * CFrame.new(0, -1.3, 0), CYAN, Enum.Material.Neon)
	strip.CanCollide = false
end

-- Hull
part("Deck", Vector3.new(W + 2 * T, T, L + 2 * T), CFrame.new(0, -T / 2, 0), DECK, Enum.Material.DiamondPlate)
part("Ceiling", Vector3.new(W + 2 * T, T, L + 2 * T), CFrame.new(0, H + T / 2, 0), HULL)
part("WallLeft", Vector3.new(T, H, L), CFrame.new(-W / 2 - T / 2, H / 2, 0), HULL)
part("WallRight", Vector3.new(T, H, L), CFrame.new(W / 2 + T / 2, H / 2, 0), HULL)
part("WallAft", Vector3.new(W + 2 * T, H, T), CFrame.new(0, H / 2, L / 2 + T / 2), HULL)
part("WallBay", Vector3.new(W + 2 * T, H, T), CFrame.new(0, H / 2, -L / 2 - T / 2), HULL)

-- Lighting: ceiling panels with surface lights, so the room reads without the outdoor sun
for z = -27, 27, 18 do
	local panel = part("CeilingLight", Vector3.new(10, 0.3, 3), CFrame.new(0, H - 0.15, z), Color3.fromRGB(235, 245, 255), Enum.Material.Neon)
	panel.CanCollide = false
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Bottom
	light.Range = 55
	light.Brightness = 5
	light.Angle = 170
	light.Color = Color3.fromRGB(220, 235, 255)
	light.Parent = panel
end

-- Guide strip from the arrival area to the drop bay (cyan = player tech)
local guide = part("GuideStrip", Vector3.new(0.6, 0.05, L - 14), CFrame.new(0, 0.03, 2), CYAN, Enum.Material.Neon)
guide.CanCollide = false

-- Stations: a floor pad, a console block and a sign. Names match the training walkthrough (spec).
local stations = {
	{ "WeaponsLocker", "WEAPONS LOCKER", CFrame.new(-W / 2 + 4, 0, 14), -90 },
	{ "Gunsmith", "GUNSMITH", CFrame.new(-W / 2 + 4, 0, -6), -90 },
	{ "TurretWorkshop", "TURRET WORKSHOP", CFrame.new(W / 2 - 4, 0, 4), 90 },
}
for _, s in stations do
	local name, text, at, yaw = s[1] :: string, s[2] :: string, s[3] :: CFrame, s[4] :: number
	local face = at * CFrame.Angles(0, math.rad(yaw), 0) -- LookVector points into the room; +Z is toward the wall
	local station = Instance.new("Model")
	station.Name = name
	station.Parent = ship
	local pad = part("Pad", Vector3.new(7, 0.1, 7), face * CFrame.new(0, 0.05, -2), CYAN, Enum.Material.Neon, station)
	pad.CanCollide = false
	pad.Transparency = 0.6
	local padLight = Instance.new("PointLight")
	padLight.Color, padLight.Range, padLight.Brightness = CYAN, 14, 0.6
	padLight.Parent = pad
	part("Console", Vector3.new(8, 4, 2.5), face * CFrame.new(0, 2, 2.2), TRIM, Enum.Material.Metal, station)
	part("Screen", Vector3.new(6, 2.2, 0.2), face * CFrame.new(0, 5.2, 3.2) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(20, 60, 80), Enum.Material.Glass, station)
	sign(name, text, face * CFrame.new(0, 9.5, 3.4), 10)
end

-- Drop bay: the real capsule model in two launch cradles
local bay = Instance.new("Model")
bay.Name = "DropBay"
bay.Parent = ship
sign("DropBay", "DROP BAY", CFrame.new(0, 12, -L / 2 + 0.3) * CFrame.Angles(0, math.pi, 0), 14)
local capsule = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("DropCapsule")
for i, x in { -9, 9 } do
	local cradle = part("Cradle" .. i, Vector3.new(11, 0.6, 11), CFrame.new(x, 0.3, -L / 2 + 8), TRIM, Enum.Material.DiamondPlate, bay)
	local ring = part("CradleRing" .. i, Vector3.new(11.4, 0.1, 11.4), CFrame.new(x, 0.62, -L / 2 + 8), CYAN, Enum.Material.Neon, bay)
	ring.CanCollide, ring.Transparency = false, 0.5
	local bayLight = Instance.new("PointLight")
	bayLight.Color, bayLight.Range, bayLight.Brightness = CYAN, 16, 0.75
	bayLight.Parent = ring
	if capsule and capsule:IsA("Model") then
		local pod = capsule:Clone()
		pod.Name = "Pod" .. i
		for _, d in pod:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			elseif d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
				d.Enabled = false
			elseif d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			end
		end
		pod:PivotTo(cradle.CFrame * CFrame.Angles(0, math.pi, 0))
		local box, size = pod:GetBoundingBox() -- the model's pivot isn't its centre: seat it by its box
		local top = cradle.Position + Vector3.new(0, cradle.Size.Y / 2, 0)
		pod:PivotTo(pod:GetPivot() + (top - box.Position) + Vector3.new(0, size.Y / 2, 0))
		pod.Parent = bay
	end
end

-- Arrival spots (DropService): face the drop bay
for i, x in { -5, 5 } do
	local spot = part("ShipSpot" .. i, Vector3.new(4, 0.05, 4), CFrame.new(x, 0.03, L / 2 - 8), CYAN, Enum.Material.Neon)
	spot.CanCollide, spot.Transparency = false, 0.75
	spot:SetAttribute("Index", i)
	CollectionService:AddTag(spot, "ShipSpot")
end

ship.WorldPivot = ORIGIN
ship.Parent = workspace
return "LongWatch built"
