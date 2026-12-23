--!strict
-- The shield domes standing now (TurretService sets a generator's Dome attribute). The server stops the troopers' bolts with this,
-- and every client the bolts it draws, so both end at the same place.
local Workspace = game:GetService("Workspace")
local ShieldRules = require(script.Parent:WaitForChild("Rules"):WaitForChild("ShieldRules"))

local Domes = {}

-- The foot of a turret, which is a dome's middle.
function Domes.middle(model: Model): Vector3
	local body = model.PrimaryPart :: BasePart
	return body.Position - Vector3.new(0, body.Size.Y / 2, 0)
end

-- The first dome a bolt from a to b runs into, and where.
function Domes.stop(a: Vector3, b: Vector3): (Vector3?, Model?)
	local best, whose
	local folder = Workspace:FindFirstChild("Turrets")
	for _, model in if folder then folder:GetChildren() else {} do
		if model:IsA("Model") and model.PrimaryPart and model:GetAttribute("Dome") then
			local at = ShieldRules.enters(a, b, Domes.middle(model))
			if at and (not best or (at - a).Magnitude < (best - a).Magnitude) then
				best, whose = at, model
			end
		end
	end
	return best, whose
end

return Domes
