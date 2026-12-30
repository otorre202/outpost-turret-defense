--!strict
-- Turns a rifle trooper into a jet trooper (JetRules): no rifle, a pack with two engines on its back and a red sword in its hand. Parts only.
-- The server dresses it; Outpost/Jet draws the flames at the attachments Nozzle.
local SwordKit = require(script.Parent:WaitForChild("SwordKit"))
local JetKit = {}
local V, M = Vector3.new, Enum.Material
local DARK, PLATE, HOT = Color3.fromRGB(34, 35, 40), Color3.fromRGB(116, 44, 38), Color3.fromRGB(255, 110, 30)

-- on: "each" is made twice, mirrored
local PACK: { { any } } = {
	{ "Part", V(1.1, 1.3, 0.5), V(0, 0.15, 1.0), V(), DARK, M.Metal }, { "Part", V(0.7, 0.8, 0.2), V(0, 0.3, 1.3), V(8, 0, 0), PLATE, M.SmoothPlastic }, { "Part", V(0.4, 0.08, 0.06), V(0, 0.5, 1.42), V(), HOT, M.Neon },
	{ "Tube", V(1.9, 0.66, 0.66), V(0.82, 0.2, 1.1), V(), PLATE, M.SmoothPlastic, "each" }, { "Ball", V(0.66, 0.66, 0.66), V(0.82, 1.15, 1.1), V(), DARK, M.Metal, "each" },
	{ "Tube", V(0.2, 0.74, 0.74), V(0.82, 0.55, 1.1), V(), DARK, M.Metal, "each" }, { "Tube", V(0.36, 0.78, 0.78), V(0.82, -0.85, 1.1), V(), DARK, M.Metal, "each" }, { "Tube", V(0.1, 0.52, 0.52), V(0.82, -1.04, 1.1), V(), HOT, M.Neon, "each" },
	{ "WedgePart", V(0.1, 0.9, 0.95), V(1.3, 0.35, 1.35), V(0, 0, -62), PLATE, M.SmoothPlastic, "each" }, { "Part", V(0.14, 0.06, 0.7), V(1.62, 0.52, 1.45), V(0, 0, -62), HOT, M.Neon, "each" },
}

function JetKit.dress(robot: Model)
	local size = robot:GetScale()
	local torso, hand, rifle = robot:FindFirstChild("UpperTorso"), robot:FindFirstChild("RightHand"), robot:FindFirstChild("Rifle")
	if rifle then
		rifle:Destroy()
	end
	if not (torso and torso:IsA("BasePart") and hand and hand:IsA("BasePart")) then
		return
	end
	for _, it in PACK do
		for _, side in if it[7] then { 1, -1 } else { 1 } do
			local tube = it[1] == "Tube"
			local p = Instance.new(if tube or it[1] == "Ball" then "Part" else it[1]) :: any
			if tube then
				p.Shape = Enum.PartType.Cylinder
			elseif it[1] == "Ball" then
				p.Shape = Enum.PartType.Ball
			end
			local at, turn = it[3] :: Vector3, it[4] :: Vector3
			p.Name, p.Size, p.Color, p.Material = if it[6] == M.Neon then "Armor_Glow_Jet" else "Armor_Jet", it[2] * size, it[5], it[6]
			p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.CastShadow = false, false, false, true, false
			p.CFrame = torso.CFrame * CFrame.new(V(at.X * side, at.Y, at.Z) * size) * CFrame.Angles(math.rad(turn.X), 0, math.rad(turn.Z * side)) * (if tube then CFrame.Angles(0, 0, math.pi / 2) else CFrame.identity)
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent, p.Parent = torso, p, p, robot
		end
	end
	for _, side in { 1, -1 } do
		local nozzle = Instance.new("Attachment")
		nozzle.Name, nozzle.CFrame, nozzle.Parent = "Nozzle", CFrame.new(V(0.82 * side, -1.1, 1.1) * size) * CFrame.Angles(math.pi, 0, 0), torso
	end
	SwordKit.hold(SwordKit.build(SwordKit.RED, size * 0.95), hand)
end

return JetKit
