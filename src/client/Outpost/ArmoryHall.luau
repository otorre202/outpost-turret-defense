--!strict
-- The Armory behind the loader's door (owner, 2026-12-24): a weapons room like the turret room, with crates of guns, ammunition and a
-- soldier at work. Each gun stands on a pedestal under its own lamp, with its wall screen above and an open crate of the same gun in
-- front. At the end the armorer cleans a rifle at his counter, between racks and tools; the loader (ShipLife) keeps bringing boxes.
-- Laid out like the turret bay, X 29 at the door; BayPlan.turned puts it on the other side of the ship. Props: Assets.ArmoryKit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local Plan = require(Shared:WaitForChild("Rules"):WaitForChild("BayPlan"))
local ShopRules = require(Shared.Rules:WaitForChild("ShopRules"))
local GunProp = require(script.Parent:WaitForChild("GunProp"))
local ShowRoom = require(script.Parent:WaitForChild("ShowRoom"))

local ArmoryHall = {}
local player = Players.LocalPlayer
local V, turn = Vector3.new, CFrame.Angles
local QUARTER = math.pi / 2
local STEP = 0.75 -- the armorer stands on it, or his counter hides him
local FLAT = turn(0, 0, -QUARTER) -- a gun lying on its side

-- Where they lie in the crate, and where the gun rests on its stand: along and up, measured so that both forks carry its body and its
-- magazine and grips hang free.
local CRATE: { [string]: { spots: { Vector3 }, along: number, lift: number, big: number } } = {
	TC16 = { spots = { V(0.35, 1.22, -0.4), V(0.35, 1.22, 0.4) }, along = -0.1, lift = 0.94, big = 1.15 },
	AR01 = { spots = { V(0.4, 1.2, -0.4), V(0.4, 1.2, 0), V(0.4, 1.2, 0.4) }, along = 0.76, lift = 1.13, big = 1.2 },
	LMG03 = { spots = { V(0.3, 1.24, -0.38), V(0.3, 1.24, 0.38) }, along = 0.79, lift = 1.17, big = 1.15 },
	P02 = { spots = { V(-0.85, 1.12, -0.25), V(0.95, 1.12, -0.25), V(-0.85, 1.12, 0.6), V(0.95, 1.12, 0.6) }, along = 0.83, lift = 1.4, big = 1.7 },
	RL04 = { spots = { V(0.2, 1.15, 0) }, along = 0.82, lift = 1.08, big = 1.15 },
}

type Step = (t: number, dt: number) -> ()

-- steps: run while somebody is near. man: puts the armorer in the ship's own space, floor level, for this moment.
function ArmoryHall.build(room: Model, ship: CFrame, steps: { Step }, man: (at: CFrame, t: number, dt: number) -> ())
	local props = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("ArmoryKit", 20)
	if not props then
		return
	end
	local origin = ship * Plan.turned
	local kit = ShowRoom.new(room, origin)
	local function prop(name: string, at: CFrame)
		for _, src in props:GetChildren() do
			if src:IsA("BasePart") and src.Name:match("^(.+)_%a+$") == name then
				local p = src:Clone()
				p.CFrame, p.Parent = origin * at * src.PivotOffset:Inverse(), room
			end
		end
	end
	local function gun(id: string, at: CFrame, scale: number?, only: string?): GunProp.Prop
		local g = GunProp(id, room, scale, only)
		g.place(origin * at)
		return g
	end

	-- ===== the guns =====
	for i, spot in Plan.guns do
		local at, box, item = Plan.show(spot), CRATE[spot.id], ShopRules.item(spot.id)
		prop("Arms_Plinth", at)
		prop("Arms_Stand", at * CFrame.new(0, 2.92, 0))
		gun(spot.id, at * CFrame.new(box.along, 2.92 + box.lift, 0) * turn(0, QUARTER, 0), box.big)
		kit.lamp((at * CFrame.new(0, 0, 0.9)).Position, 4.6)
		for _, s in { -1, 1 } do -- light under the pedestal's edge
			kit.part("Plinth light", V(0.06, 2.1, 0.06), at * CFrame.new(s * 2.33, 1.4, 0.62), ShowRoom.CYAN, true)
		end
		-- the crate, not quite square to it: somebody pushed it there
		local crate = at * CFrame.new(0, 0, 2.75) * turn(0, math.rad(({ 3, -2, 2, -3, 1.5 })[i]), 0)
		prop("Arms_Crate", crate)
		prop("Arms_Lid", crate * CFrame.new(0, 1.25, -1.1) * turn(math.rad(-101), 0, 0))
		for k, p in box.spots do
			if k == 1 or not kit.low then
				gun(spot.id, crate * CFrame.new(p) * turn(0, QUARTER, 0) * (if spot.id == "P02" then FLAT else CFrame.identity))
			end
		end
		local wall = at * CFrame.new(0, 8, -0.82)
		kit.screen({
			at = wall.Position, to = (wall.Rotation * CFrame.new(0, -0.12, 1)).Position, wide = 6.9, picture = spot.id, title = item.title, line = item.line, watch = { Arsenal.GUNS[spot.id].slot, "Owns" .. spot.id },
			tell = function(coin, words)
				local held = player:GetAttribute(Arsenal.GUNS[spot.id].slot) == spot.id
				local cost, yours = ShopRules.price(spot.id), player:GetAttribute("Owns" .. spot.id) == true
				coin.Visible, words.TextColor3 = false, if held then ShowRoom.GREEN elseif yours then ShowRoom.PALE else ShowRoom.GOLD
				words.Text = if held then "WITH YOU" elseif yours or not cost then "YOURS" else ShopRules.number(cost.points)
			end,
		})
	end

	-- ===== ammunition =====
	local function cans(at: CFrame, list: { { number } }) -- x, y, z, degrees
		for _, c in list do
			prop("Ammo_Can", at * CFrame.new(c[1], c[2], c[3]) * turn(0, math.rad(c[4]), 0))
		end
	end
	cans(Plan.show(Plan.guns[1]), { { -2.75, 0, 2.6, 80 }, { -2.72, 0.71, 2.55, 92 }, { 2.95, 0, 3, 70 } })
	cans(Plan.show(Plan.guns[2]), { { 2.8, 0, 1.8, 95 }, { -2.95, 0, 1.9, 84 }, { -2.9, 0.71, 1.95, 97 } })
	cans(Plan.show(Plan.guns[3]), { { 2.85, 0, 2.9, 78 }, { 2.8, 0, 2.2, 95 }, { 2.82, 0.71, 2.55, 88 } })
	cans(Plan.show(Plan.guns[5]), { { 2.9, 0, 2.4, 82 }, { -2.95, 0, 2.7, 101 } })
	cans(CFrame.new(Plan.island), { { -0.9, 0, 2.7, 15 }, { 0.4, 0, 2.75, -8 }, { 0.2, 0, -2.75, 171 } })

	local shelf = CFrame.new(Plan.shelf) * turn(0, math.pi, 0)
	prop("Ammo_Shelf", shelf)
	cans(shelf, { { -2.2, 0.47, 0, 0 }, { -1.15, 0.47, 0.05, 4 }, { -0.1, 0.47, 0, -3 }, { 0.95, 0.47, 0, 0 }, { 2.1, 0.47, 0.1, 9 }, { -2.2, 1.18, 0, 2 }, { -1.1, 1.18, 0, -5 }, { 1.6, 2.42, 0, 0 }, { 2.35, 2.42, 0.1, 90 } })
	prop("Round_Tray", shelf * CFrame.new(-1.8, 2.42, 0.1))
	prop("Round_Tray", shelf * CFrame.new(0.2, 2.42, 0.1))
	for i = 1, 9 do -- magazines on end, drums, cells
		gun("AR01", shelf * CFrame.new(-2.65 + i * 0.3, 4.74, 0.25) * turn(0, 0.05 * (i % 3), 0), 1.25, "Mag")
	end
	for i = 1, 5 do
		gun("LMG03", shelf * CFrame.new(0.35 + i * 0.44, 4.67, 0.2) * turn(0, 0.1 * (i % 2), 0), 1.05, "Drum")
	end
	for i = 1, 6 do
		gun("RL04", shelf * CFrame.new(-2.75 + i * 0.46, 6.21, 0.1) * turn(0, 0.06 * (i % 3), 0), 2.4, "Cell")
	end
	cans(shelf, { { 1.2, 6.02, 0, 3 }, { 2.25, 6.02, 0.05, -6 } })

	local cradle = CFrame.new(Plan.missiles) * turn(0, math.pi, 0)
	prop("Missile_Cradle", cradle)
	local missile = (ReplicatedStorage :: any).Assets:FindFirstChild("Guardian")
	missile = missile and missile:FindFirstChild("Missile")
	for i = -1.5, 1.5 do
		if missile then
			local p = missile:Clone() :: BasePart
			p.Size *= 0.82
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.CFrame = origin * cradle * CFrame.new(i * 0.86, 1.14, 0.1 * (i % 1)) * turn(0, math.pi, i * 0.7) * missile.PivotOffset:Inverse().Rotation
			p.Parent = room
		end
	end

	-- ===== the armorer's end =====
	local counter = CFrame.new(Plan.counter) * turn(0, -QUARTER, 0)
	prop("Arms_Counter", counter)
	gun("AR01", counter * CFrame.new(-0.35, 3.36, -0.42) * turn(0, QUARTER + 0.1, 0) * FLAT)
	gun("AR01", counter * CFrame.new(0.7, 3.26, 0.45) * turn(0, 0.5, 0) * FLAT, 1, "Mag")
	gun("P02", counter * CFrame.new(-2.35, 3.32, 0.35) * turn(0, 2.2, 0) * FLAT)
	prop("Round_Tray", counter * CFrame.new(1.9, 3.18, 0.55) * turn(0, -0.2, 0))
	cans(counter, { { -3.35, 3.18, 0.55, 12 }, { 3.2, 0, 2.05, 4 } })
	kit.light("SpotLight", counter * CFrame.new(-2.45, 5, 0.15) * turn(-QUARTER, 0, 0), Color3.fromRGB(255, 214, 160), 9, 5, 95)
	kit.lamp(Plan.counter + V(1, 0, 0), 6)

	local back = CFrame.new(57.15, 0, 8) * turn(0, -QUARTER, 0)
	prop("Tool_Board", back * CFrame.new(0, 5.3, 0))
	prop("Tool_Pegs", back * CFrame.new(0, 5.3, 0))
	for s, ids in { [-1] = { "AR01", "AR01", "LMG03" }, [1] = { "TC16", "LMG03", "RL04" } } :: { [number]: { string } } do
		local rack = back * CFrame.new(s * 7.1, 5.4, 0)
		prop("Arms_Rack", rack)
		for k, id in ids do
			gun(id, rack * CFrame.new(0.35, -1.72 + 1.5 * (k - 1) + 0.42, 0.62) * turn(0, QUARTER, 0))
		end
		kit.light("PointLight", rack * CFrame.new(0, 0.5, 3), Color3.fromRGB(232, 240, 255), 9, 1.5)
	end
	local sign = back * CFrame.new(0, 8.75, 0.35)
	local glass = kit.panel(sign.Position, (sign.Rotation * CFrame.new(0, -0.08, 1)).Position, 7.2, 1.9)
	local title = kit.text(glass, "WEAPON UPGRADES", ShowRoom.DISPLAY, 34, ShowRoom.PALE, UDim2.fromOffset(0, 10), UDim2.new(1, 0, 0, 40))
	local under = kit.text(glass, "Pick a gun and make it better", ShowRoom.BODY, 20, ShowRoom.CYAN, UDim2.fromOffset(0, 54), UDim2.new(1, 0, 0, 30))
	title.TextXAlignment, under.TextXAlignment = Enum.TextXAlignment.Center, Enum.TextXAlignment.Center

	-- over the door, in the hall: the gun locker's sign again, with its own word
	for _, name in { "Sign_Locker_Hull", "Sign_Locker_Dark" } do
		local src = (Workspace :: any).LongWatch:FindFirstChild(name, true) :: BasePart?
		if src then
			local p = src:Clone()
			p.CFrame, p.Parent = src.CFrame + V(0, 0, 16), room
		end
	end
	local face = kit.part("Door sign", V(6, 1.2, 0.02), CFrame.new(25.72, 12.33, 8) * turn(0, QUARTER, 0), ShowRoom.DARK)
	face.Transparency = 1
	local word = kit.text(kit.face(face, 1.2), "ARMORY", Font.new("rbxasset://fonts/families/Arial.json", Enum.FontWeight.Bold), 44, Color3.new(1, 1, 1), UDim2.new(), UDim2.fromScale(1, 1))
	word.TextXAlignment, word.TextYAlignment = Enum.TextXAlignment.Center, Enum.TextYAlignment.Center

	kit.strips(47)
	kit.fill()

	kit.part("Step", V(1.9, STEP, 5), CFrame.new(Plan.counter + V(2.3, STEP / 2, 0)), ShowRoom.STEEL)
	local post, door = Plan.turned * CFrame.new(Plan.counter + V(1.95, STEP, 0.1)) * turn(0, QUARTER, 0), origin * V(28, 5, 8)
	local near = true -- so they stand where they belong before the first look
	table.insert(steps, function(t, dt)
		local camera = Workspace.CurrentCamera
		if near or camera and (camera.CFrame.Position - door).Magnitude < 36 then
			near = false
			man(post, t, dt)
		end
	end)
end

return ArmoryHall
