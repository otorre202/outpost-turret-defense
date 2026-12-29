--!strict
-- Puts on what a level opened (UnlockRules): the color of the suit and its lamps, and of the gun's light. nil: the look everybody has.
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

-- The body others see, or the arms you see yourself.
function Looks.suit(model: Instance, look: UnlockRules.Look?)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local name = p.Name:gsub("^Suit_", "")
			local skin = p:FindFirstChildOfClass("SurfaceAppearance")
			if name:find("^Glow_") then
				tint(p, look and look.light)
			elseif skin and (name ~= p.Name or name:find("^Hand_") or name:find("^LowerArm_") or name:find("^UpperArm_")) then
				tint(skin, look and look.color)
			end
		end
	end
end

function Looks.gun(container: Instance, look: UnlockRules.Look?)
	for _, p in container:GetDescendants() do
		if p:IsA("BasePart") and p.Material == Enum.Material.Neon and (p.Name:find("^Kit.*Glow$") or p.Name:find("_TidelineGlow$") or p.Name == "CoverButton") then
			tint(p, look and look.color)
		end
	end
end

return Looks
