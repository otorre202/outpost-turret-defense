--!strict
-- The showroom round the turrets (owner, 2026-12-24: the room could look a lot better; pictures go a long way). Every turret on its lit stage
-- under its own lamp, with a wall screen that shows its picture, its name and its price. Light strips in the deck lead in from the door, and at
-- the far end your Guardian hangs in the air. TurretBay puts the turrets and their little beaches in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Plan = require(Shared:WaitForChild("Rules"):WaitForChild("BayPlan"))
local ShopRules = require(Shared.Rules:WaitForChild("ShopRules"))
local GuardianLook = require(script.Parent:WaitForChild("GuardianLook"))
local ShowRoom = require(script.Parent:WaitForChild("ShowRoom"))

local TurretHall = {}
local player = Players.LocalPlayer
local V, RGB = Vector3.new, Color3.fromRGB
local CYAN, DARK = ShowRoom.CYAN, ShowRoom.DARK
TurretHall.LIFT = 0.62 -- a stage's top, over the deck

-- The walls, measured from the ship's middle: where each stand's screen hangs, and the way it looks.
local SCREENS = {
	{ at = V(39.4, 8, -4.1), to = V(0, -0.12, 1) },
	{ at = V(57, 8, 2), to = V(-1, -0.12, 0) },
	{ at = V(57, 8, 14), to = V(-1, -0.12, 0) },
	{ at = V(39.4, 8, 20.1), to = V(0, -0.12, -1) },
}

type Step = (t: number, dt: number) -> ()

function TurretHall.build(room: Model, origin: CFrame, steps: { Step }, kinds: { string })
	local kit = ShowRoom.new(room, origin)
	local part, disc = kit.part, kit.disc
	for i, station in Plan.stations do
		local at, wide = station.stand.Position, 7
		disc("Stage", at + V(0, TurretHall.LIFT / 2, 0), wide, TurretHall.LIFT, DARK)
		disc("Stage light", at + V(0, TurretHall.LIFT - 0.16, 0), wide + 0.12, 0.09, CYAN, true)
		disc("Stage top", at + V(0, TurretHall.LIFT, 0), wide - 0.7, 0.05, ShowRoom.STEEL)
		kit.lamp(at, wide)
		local item = ShopRules.item(kinds[i])
		local attribute, cost = ShopRules.attribute(item.id) :: string, ShopRules.price(item.id)
		kit.screen({
			at = SCREENS[i].at, to = SCREENS[i].to, wide = 8.4, picture = item.id, title = item.title, line = item.line, watch = { attribute },
			tell = function(coin, words)
				local yours = player:GetAttribute(attribute) == true
				coin.Visible, words.Position = not yours, UDim2.fromOffset(if yours then 180 else 224, 52)
				words.Text, words.TextColor3 = if yours or not cost then "YOURS" else ShopRules.number(cost.points), if yours then ShowRoom.GREEN else ShowRoom.GOLD
			end,
		})
	end
	kit.strips(48.9)
	kit.fill()
	local arrows = {} :: { { BasePart } } -- they run toward the end
	for i = 1, 6 do
		local pair = {}
		for _, s in { -1, 1 } do
			pair[#pair + 1] = part("Arrow", V(1.1, 0.04, 0.16), CFrame.new(30 + i * 2.7, 0.03, 8 + s * 0.36) * CFrame.Angles(0, s * math.rad(42), 0), CYAN, true)
		end
		arrows[i] = pair
	end

	-- the end of the room: the Guardian, small, over a stage of its own
	local home = V(52.6, 0, 8)
	disc("Guardian stage", home + V(0, 1.1, 0), 4.4, 2.2, DARK)
	disc("Guardian ring", home + V(0, 2.1, 0), 4.52, 0.1, CYAN, true)
	disc("Guardian glass", home + V(0, 2.22, 0), 3.9, 0.06, RGB(120, 220, 245), true).Transparency = 0.55
	local plate = part("Guardian plate", V(3, 0.85, 0.1), CFrame.lookAlong(home + V(-2.35, 1.12, 0), V(-1, 0.25, 0)), ShowRoom.GLASS)
	local word = kit.text(kit.face(plate, 1.4), "GUARDIAN", ShowRoom.DISPLAY, 27, CYAN, UDim2.new(), UDim2.fromScale(1, 1))
	word.TextXAlignment, word.TextYAlignment = Enum.TextXAlignment.Center, Enum.TextYAlignment.Center
	local ship = GuardianLook("Missile")
	ship.place(CFrame.identity, 0.15, 0, 0, 1)
	for _, d in ship.model:GetDescendants() do -- a model on show: no engines, no lights
		if d:IsA("ParticleEmitter") or d:IsA("Light") then
			d:Destroy()
		end
	end
	ship.model.WorldPivot = CFrame.new(0, 4, 0)
	ship.model:ScaleTo(0.205)
	ship.model.Parent = room
	kit.light("SpotLight", CFrame.lookAt(home + V(-3, 9.5, 0), home + V(0, 4, 0)), RGB(222, 238, 255), 13, 6, 70)

	table.insert(steps, function(t)
		ship.model:PivotTo(origin * CFrame.new(home + V(0, 5 + 0.14 * math.sin(t * 1.1), 0)) * CFrame.Angles(0, math.pi / 2 + 0.5 * math.sin(t * 0.3), 0) * CFrame.Angles(0, 0, 0.07 * math.sin(t * 0.8)))
		for i, pair in arrows do
			local u = (t * 0.9 - i / #arrows) % 1
			for _, p in pair do
				p.Transparency = 0.25 + 0.65 * math.min(1, u * 1.6)
			end
		end
	end)
end

return TurretHall
