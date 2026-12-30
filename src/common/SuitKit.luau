--!strict
-- Puts one of the six suits (ArmorRules) on a body instead of the plain one it came with, and on the arms you see yourself. The meshes are
-- in GunneryAssets.Suits, put there by blender/suits/install.py: one per limb, standing as worn round a HumanoidRootPart at the origin.
-- The server dresses the bodies, a menu its own copies.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local ArmorRules = require(script.Parent:WaitForChild("Rules"):WaitForChild("ArmorRules"))
local SuitKit = {}
local assets = ReplicatedStorage:WaitForChild("GunneryAssets")

local function pieces(tier: number): { BasePart }
	return assets:WaitForChild("Suits"):WaitForChild(ArmorRules.LIST[tier].id):GetChildren() :: any
end

-- The suit of this tier on this body, instead of the one that was there.
function SuitKit.wear(body: Model, tier: number)
	if body:GetAttribute("SuitKit") == tier then
		return
	end
	body:SetAttribute("SuitKit", tier)
	for _, p in body:GetChildren() do
		if p.Name:find("^Suit_") then
			p:Destroy()
		end
	end
	for _, piece in pieces(tier) do
		local limb = body:FindFirstChild((piece.Name:gsub("^%a+_", "")))
		if limb and limb:IsA("BasePart") then
			local p = piece:Clone()
			p.Name, p.CFrame, p.Anchored = "Suit_" .. piece.Name, limb.CFrame * (piece:GetAttribute("Seat") :: CFrame), limb.Anchored
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent, p.Parent = limb, p, p, body
		end
	end
end

-- TidelineArms in the suit of this tier: the same places, so whatever holds or swings those arms does it with these. Not to be changed: clone it.
local made: { [number]: Model } = {}
function SuitKit.arms(tier: number): Model
	if made[tier] then
		return made[tier]
	end
	local model = Instance.new("Model")
	model.Name = "Arms"
	local body = StarterPlayer:WaitForChild("StarterCharacter")
	local root = body:WaitForChild("HumanoidRootPart") :: BasePart
	local plain = assets:WaitForChild("TidelineArms")
	for _, piece in pieces(tier) do
		local lamp, side, kind = piece.Name:match("^(%a-_?)(%u%l+)(%u%a+)$")
		local old = kind and plain:FindFirstChild(`{kind}_{side}`)
		if old and old:IsA("BasePart") then
			local worn = body:WaitForChild(`Suit_{side}{kind}`) :: BasePart -- the same mesh on the body: where the body is, seen from this arm
			local p = piece:Clone()
			p.Name, p.CFrame, p.Anchored = `{lamp}{kind}_{side}`, old.CFrame * worn.CFrame:ToObjectSpace(root.CFrame) * piece.CFrame, true
			p.CastShadow, p.Parent = false, model
		end
	end
	made[tier] = model
	return model
end

return SuitKit
