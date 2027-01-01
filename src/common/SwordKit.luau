--!strict
-- The sword (owner, 2026-12-30: the first one was awkwardly big): a slim katana, steel with a line of light along its edge, a gold guard
-- and a corded grip for two hands. Its meshes are in GunneryAssets.Suits.Katana, each with its place from the right hand as `Seat`
-- (vault Assets/Katana_v01). The blade goes along -Z, its edge down (-Y). Returns the model; Grip is the part to weld to a hand.
local SwordKit = {}
local V = Vector3.new
SwordKit.CYAN, SwordKit.AMBER, SwordKit.RED = Color3.fromRGB(40, 190, 255), Color3.fromRGB(255, 200, 40), Color3.fromRGB(255, 52, 36)
local meshes = game:GetService("ReplicatedStorage"):WaitForChild("GunneryAssets"):WaitForChild("Suits"):WaitForChild("Katana")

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
	for _, mesh in meshes:GetChildren() do
		local p = mesh:Clone() :: BasePart
		local seat = p:GetAttribute("Seat") :: CFrame
		set(p)
		p.Size *= k
		p.Anchored = false
		if p.Name == "Glow" then
			p.Color = glow
		end
		local weld = Instance.new("Weld") -- not a WeldConstraint: that takes the places the two have when they enter the world, and the grip has moved by then
		weld.Part0, weld.Part1, weld.C0, weld.Parent, p.Parent = grip, p, seat.Rotation + seat.Position * k, p, model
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
