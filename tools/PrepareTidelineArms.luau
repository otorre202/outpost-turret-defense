--!strict
-- Run in Studio Edit after PrepareTidelineSoldier (first done 2026-12-22). Builds
-- ReplicatedStorage.GunneryAssets.TidelineArms, the first-person arms GunView poses, from the soldier's own arm pieces:
-- same size, same look (owner: "keep them thick like the actual avatar").
local SEAT = { -- where the standing soldier goes in the hand's frame so his hand block ends under the gun
	Left = CFrame.new(1.1794, -1.1999, -2.1864, 0.1363, -0.4494, -0.8829, -0.9666, -0.2557, -0.0190, -0.2172, 0.8559, -0.4693),
	Right = CFrame.new(-1.4682, -1.5453, -1.7978, 0.0752, 0.6355, 0.7684, 0.9898, -0.1412, 0.0199, 0.1211, 0.7591, -0.6396),
}
local soldier = game:GetService("StarterPlayer"):FindFirstChild("StarterCharacter") :: Model
local assets = game:GetService("ReplicatedStorage"):FindFirstChild("GunneryAssets") :: Instance
local arms = Instance.new("Model")
arms.Name = "TidelineArms"
for side, seat in SEAT do
	for _, limb in { "Hand", "LowerArm", "UpperArm" } do
		for _, glow in { "", "Glow_" } do
			local source = soldier:FindFirstChild("Suit_" .. glow .. side .. limb) :: MeshPart?
			if source then
				local p = source:Clone()
				p:ClearAllChildren()
				local look = source:FindFirstChildOfClass("SurfaceAppearance")
				if look then
					look:Clone().Parent = p
				end
				p.Name = glow .. limb .. "_" .. side
				p.CFrame = seat * source.CFrame
				p.Anchored, p.CastShadow = true, false
				p.Parent = arms
			end
		end
	end
end
local old = assets:FindFirstChild("TidelineArms")
if old then
	old:Destroy()
end
arms.Parent = assets
return #arms:GetChildren()
