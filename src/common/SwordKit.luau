--!strict
-- The sword, after the owner's drawing (2026-12-28): a long black blade that tapers to a cut-off point, a line of light along its edge and
-- lit slots on the back, the guard and the grip. Its two meshes are in GunneryAssets.Suits.Sword, put there by blender/suits/install.py.
-- The blade goes along -Z, its edge down (-Y). Returns the model; Grip is the part to weld to a hand, with the attachments Base and Tip on
-- it for the trail.
local SwordKit = {}
local V = Vector3.new
SwordKit.CYAN, SwordKit.AMBER, SwordKit.RED = Color3.fromRGB(40, 190, 255), Color3.fromRGB(255, 200, 40), Color3.fromRGB(255, 52, 36)
local meshes = game:GetService("ReplicatedStorage"):WaitForChild("GunneryAssets"):WaitForChild("Suits"):WaitForChild("Sword")

function SwordKit.build(glow: Color3, size: number?): Model
	local k = size or 1
	local model = Instance.new("Model")
	model.Name = "Sword"
	local grip = Instance.new("Part")
	grip.Name, grip.Size, grip.Transparency = "Grip", V(0.2, 0.2, 0.2), 1
	local function set(p: BasePart)
		p.Massless, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	end
	set(grip)
	grip.Parent, model.PrimaryPart = model, grip
	for _, name in { "Sword", "Glow_Sword" } do
		local p = (meshes:WaitForChild(name) :: BasePart):Clone()
		local seat = p:GetAttribute("Seat") :: CFrame
		set(p)
		p.Size *= k
		p.Name = if name == "Sword" then "Blade" else "Glow"
		if p.Name == "Glow" then
			p.Color = glow
		end
		local weld = Instance.new("Weld") -- not a WeldConstraint: that takes the places the two have when they enter the world, and the grip has moved by then
		weld.Part0, weld.Part1, weld.C0, weld.Parent, p.Parent = grip, p, seat.Rotation + seat.Position * k, p, model
	end
	for name, far in { Base = -1.1, Tip = -5 } :: { [string]: number } do
		local a = Instance.new("Attachment")
		a.Name, a.Position, a.Parent = name, V(0, -0.12, far) * k, grip
	end
	return model
end

-- Into a hand: the fist closes round the grip.
function SwordKit.hold(sword: Model, hand: BasePart)
	local weld = Instance.new("Weld")
	weld.Name, weld.Part0, weld.Part1, weld.C0, weld.Parent = "Hold", hand, sword.PrimaryPart, CFrame.new(0, -0.12, 0), sword.PrimaryPart
	sword.Parent = hand.Parent
end

return SwordKit
