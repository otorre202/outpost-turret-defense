--!strict
-- Puts on what a level opened (UnlockRules): the color of the gun's light. nil: the look everybody has.
local UnlockRules = require(script.Parent:WaitForChild("Rules"):WaitForChild("UnlockRules"))

local Looks = {}

local function tint(thing: Instance, color: Color3?)
	local plain = thing:GetAttribute("Plain")
	if not color and not plain then
		return -- never changed
	end
	if not plain then
		plain = (thing :: any).Color
		thing:SetAttribute("Plain", plain);
	end
	(thing :: any).Color = color or plain
end

function Looks.gun(container: Instance, look: UnlockRules.Look?)
	for _, p in container:GetDescendants() do
		if p:IsA("BasePart") and p.Material == Enum.Material.Neon and (p.Name:find("^Kit.*Glow$") or p.Name:find("_TidelineGlow$") or p.Name == "CoverButton") then
			tint(p, look and look.color)
		end
	end
end

return Looks
