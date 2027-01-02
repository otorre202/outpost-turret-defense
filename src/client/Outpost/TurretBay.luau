--!strict
-- The turret workshop: each turret on its pad, alive, with its price on the screen beside it, and the crane going about its work.
-- Everything is a function of the clock, so nothing has to be cleaned up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Plan = require(Shared:WaitForChild("Rules"):WaitForChild("BayPlan"))
local SamRules = require(Shared.Rules:WaitForChild("SamRules"))
local ShopRules = require(Shared.Rules:WaitForChild("ShopRules"))
local TurretLook = require(Shared:WaitForChild("TurretLook"))
local Shield = require(script.Parent:WaitForChild("Shield"))
local ShowRoom = require(script.Parent:WaitForChild("ShowRoom"))

local TurretBay = {}
local player = Players.LocalPlayer
local V = Vector3.new
local SIZE = 0.65

type Step = (t: number, dt: number) -> ()

function TurretBay.build(room: Model, ship: Model, steps: { Step })
	local O = ship:GetPivot()
	local kit = ShowRoom.new(room, O)
	local looks: { (t: number) -> () } = {}
	for kind, pad in Plan.pads do
		local full = TurretLook.build(kind, SIZE)
		full.model.Parent = room
		local stand = O * CFrame.lookAt(pad, V(44, pad.Y, 8))
		local arcs = if kind == "Shield" then Shield.arcs(full) else nil
		table.insert(looks, function(t: number) -- they look about, each in its own time
			if kind == "MG" then
				TurretLook.pose(full, stand, 1, 30 * math.sin(t * 0.45), -3, { 0, 0 })
			elseif kind == "Mortar" then
				TurretLook.pose(full, stand, 1, 24 * math.sin(t * 0.3 + 1), 55 + 4 * math.sin(t * 0.37), { 0 })
			elseif kind == "Sam" then
				TurretLook.pose(full, stand, 1, 32 * math.sin(t * 0.26 + 2), SamRules.IDLE + 14 + 12 * math.sin(t * 0.33), { 0, 0, 0, 0 })
			elseif arcs then
				TurretLook.pose(full, stand, 1, 0, 0, { 0, 0 })
				arcs(true)
			end
		end)

		local item, screen = ShopRules.item(kind), Plan.prices[kind]
		local attribute, cost = ShopRules.attribute(item.id) :: string, ShopRules.price(item.id)
		local back = kit.glass(screen[1], screen[2], 1.36, 0.84, 150)
		kit.text(back, item.title, ShowRoom.DISPLAY, if #item.title > 11 then 22 else 27, ShowRoom.PALE, UDim2.fromOffset(10, 8), UDim2.new(1, -16, 0, 50))
		local words = kit.text(back, "", ShowRoom.DISPLAY, 34, ShowRoom.GOLD, UDim2.fromOffset(10, 66), UDim2.new(1, -16, 0, 38))
		local unit = kit.text(back, "POINTS", ShowRoom.BODY, 15, ShowRoom.PALE, UDim2.fromOffset(10, 102), UDim2.new(1, -16, 0, 18))
		local function tell()
			local yours = player:GetAttribute(attribute) == true or not cost
			words.Text, words.TextColor3 = if yours then "YOURS" else ShopRules.number((cost :: any).points), if yours then ShowRoom.GREEN else ShowRoom.GOLD
			unit.Visible = not yours
		end
		player:GetAttributeChangedSignal(attribute):Connect(tell)
		tell()
	end
	local moving = ship:WaitForChild("Moving")
	local bridge, claw = moving:WaitForChild("Crane_Bridge") :: Model, moving:WaitForChild("Crane_Claw") :: Model
	local first = true
	table.insert(steps, function(t)
		local camera = Workspace.CurrentCamera
		if not first and not (camera and O:PointToObjectSpace(camera.CFrame.Position).X > 6) then
			return -- you can't see in from there
		end
		first = false
		for _, look in looks do
			look(t)
		end
		local z, x = 6 + 5 * math.sin(t * 0.09), 44.5 + 5.6 * math.sin(t * 0.14) -- along its rails, and the claw along the beam
		bridge:PivotTo(O * CFrame.new(44.5, 0, z))
		claw:PivotTo(O * CFrame.new(x, 0, z))
	end)
end

return TurretBay
