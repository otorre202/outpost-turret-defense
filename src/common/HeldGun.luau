--!strict
-- The gun others see on a soldier's body: the PlasmaMG tool carries the rig, and this dresses it as any gun from the arsenal.
-- Local only, on every client: the look, where the hands go and where its shots leave from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Arsenal = require(script.Parent:WaitForChild("Config"):WaitForChild("Arsenal"))
local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))

local HeldGun = {}
local BACK = Vector3.new(-1, 1, -1) -- the rig's receiver looks along +Z, a gun along -Z

-- container: the tool, or a copy of it. Returns false until all of it is there.
function HeldGun.dress(container: Instance, id: string): boolean
	local gun = Arsenal.GUNS[id]
	local root = container:FindFirstChild(GunRig.ROOT)
	local right, left = root and root:FindFirstChild("RightGripAtt"), root and root:FindFirstChild("LeftGripAtt")
	local old = container:FindFirstChild("Kit")
	local muzzle: Attachment? = nil
	for _, d in container:GetDescendants() do
		if d:IsA("Attachment") and d.Name == "Muzzle" then
			muzzle = d
		end
	end
	local kit = if gun.melee then Instance.new("Folder") -- nothing: Outpost/Blade puts the sword in the hand
		elseif gun.kit then (ReplicatedStorage :: any).Assets:FindFirstChild(gun.kit) else nil
	if not (root and root:IsA("BasePart") and right and right:IsA("Attachment") and left and left:IsA("Attachment") and muzzle) or (gun.kit and not kit) then
		return false
	end
	if old then
		old:Destroy()
	end
	for _, p in container:GetChildren() do
		if p:IsA("BasePart") and p.Name:find("_Tideline") then
			p.LocalTransparencyModifier = if kit then 1 else 0
		end
	end
	local hold = gun.hold
	right.CFrame = GunRig.GRIPS.Right + (if hold then hold.grip * BACK else Vector3.zero)
	left.CFrame = GunRig.GRIPS.Left + (if hold then hold.fore * BACK else Vector3.zero)
	local home = (muzzle:GetAttribute("Home") :: CFrame?) or muzzle.CFrame
	muzzle:SetAttribute("Home", home)
	muzzle.CFrame = if gun.muzzle then (muzzle.Parent :: BasePart).CFrame:ToObjectSpace(root:GetPivot() * CFrame.new(gun.muzzle)) else home
	if kit then
		local model = Instance.new("Model")
		model.Name = "Kit"
		for _, src in kit:GetChildren() do
			if src:IsA("BasePart") then
				local p = src:Clone()
				p.Name = "Kit" .. src.Name
				p.Anchored, p.Massless, p.CastShadow = false, true, false
				local weld = Instance.new("Weld")
				weld.Part0, weld.Part1, weld.C0, weld.C1, weld.Parent = root, p, root.PivotOffset, src.PivotOffset, p
				p.Parent = model
			end
		end
		model.Parent = container
	end
	return true
end

return HeldGun
