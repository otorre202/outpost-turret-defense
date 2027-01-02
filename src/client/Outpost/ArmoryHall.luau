--!strict
-- The armory (owner, 2026-12-24: a weapon room just like the turret room): every gun on its board under its own lamps, with what it costs on
-- the glass below it. At the end bench the armorer cleans a rifle; the loader (ShipLife) keeps bringing boxes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
local FLAT = turn(0, 0, -QUARTER) -- a gun lying on its side

function ArmoryHall.build(room: Model, O: CFrame)
	local kit = ShowRoom.new(room, O)
	for _, gun in Plan.guns do
		GunProp(gun.id, room, gun.size).place(O * gun.bay * CFrame.new(gun.off * gun.size * 0.9, 6, 2.6) * turn(0, QUARTER, 0))
		local item, slot, cost = ShopRules.item(gun.id), Arsenal.GUNS[gun.id].slot, ShopRules.price(gun.id)
		local plate = gun.bay * CFrame.new(0, 3.72, 3.5)
		local back = kit.glass(plate.Position, (plate.Rotation * CFrame.new(0, 0.6, 1)).Position, 2.5, 0.86, 90)
		kit.text(back, item.title, ShowRoom.DISPLAY, if #item.title > 11 then 22 else 28, ShowRoom.PALE, UDim2.fromOffset(10, 7), UDim2.new(1, -14, 0, 32))
		local words = kit.text(back, "", ShowRoom.DISPLAY, 26, ShowRoom.GOLD, UDim2.fromOffset(10, 41), UDim2.new(1, -14, 0, 30))
		local function tell()
			local held, yours = player:GetAttribute(slot) == gun.id, player:GetAttribute("Owns" .. gun.id) == true or not cost
			words.Text = if held then "WITH YOU" elseif yours then "YOURS" else ShopRules.number((cost :: any).points) .. " POINTS"
			words.TextColor3 = if held then ShowRoom.GREEN elseif yours then ShowRoom.PALE else ShowRoom.GOLD
		end
		for _, name in { slot, "Owns" .. gun.id } do
			player:GetAttributeChangedSignal(name):Connect(tell)
		end
		tell()
	end
	GunProp("AR01", room).place(O * CFrame.new(-56.9, 3.38, 4.7) * turn(0, 0.1, 0) * FLAT) -- on the bench, in pieces
	GunProp("AR01", room, 1, "Mag").place(O * CFrame.new(-56.5, 3.28, 6.4) * turn(0, 1.1, 0) * FLAT)
	GunProp("P02", room).place(O * CFrame.new(-56.6, 3.34, 11.4) * turn(0, 2.2, 0) * FLAT)
	kit.part("Step", V(1.9, 0.75, 3.4), CFrame.new(-54.95, 0.375, 5), Color3.fromRGB(86, 95, 104)) -- the armorer stands on it: his hands reach over the bench
end
ArmoryHall.POST = CFrame.new(-55.3, 0.75, 5) * turn(0, QUARTER, 0)

return ArmoryHall
