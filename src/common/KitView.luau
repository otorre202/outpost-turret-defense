--!strict
-- Your own view of a gun from the arsenal: copies of the soldier's arms and of the gun's pieces, placed from the camera every frame by
-- GunMotion. The TC-16 has its own (GunView, motion from Blender); both answer to the same View. All of it is anchored and only yours.
local Shared = script.Parent
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local GunMotion = require(Shared:WaitForChild("Rules"):WaitForChild("GunMotion"))
local GunView = require(Shared:WaitForChild("GunView"))

local KitView = {}

type Piece = { part: BasePart, seat: CFrame, group: string, glow: boolean, color: Color3 }
local HOT = Color3.fromRGB(235, 252, 255)

-- The pieces of a kit, standing where the gun's grip is the origin. Every piece is drawn in the gun's own space.
function KitView.pieces(kit: Instance): { Piece }
	local pieces = {}
	for _, src in kit:GetChildren() do
		if src:IsA("BasePart") then
			local p = src:Clone()
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
			p.Name = "Kit" .. src.Name -- the flash's attachment is found by the name Muzzle
			table.insert(pieces, { part = p, seat = src.PivotOffset:Inverse(), group = (src.Name:gsub("Glow$", "")), glow = src.Name:find("Glow$") ~= nil, color = p.Color })
		end
	end
	return pieces
end

-- flash: the TC-16's muzzle attachment, whose light and sparks every gun uses. light: the color its lamps have instead of their own.
function KitView.build(arms: Model, kit: Instance, gun: Arsenal.Gun, flash: Attachment, light: Color3?): GunView.View
	local hold = gun.hold :: Arsenal.Hold
	local model = arms:Clone()
	local hands: { { part: BasePart, seat: CFrame, left: boolean } } = {}
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then -- stored at its place from the wrist
			table.insert(hands, { part = p, seat = p.CFrame, left = p.Name:find("_Left$") ~= nil })
		end
	end
	local pieces = KitView.pieces(kit)
	for i = 1, #pieces do -- a second magazine, for the reloads that show two (ReloadTakes)
		local piece = pieces[i]
		if piece.group == (gun.motion :: any).load then
			table.insert(pieces, { part = piece.part:Clone(), seat = piece.seat, group = "Spare", glow = piece.glow, color = piece.color })
		end
	end
	local muzzle = flash:Clone()
	for _, piece in pieces do
		piece.part.Parent = model
		if piece.glow and light then
			piece.color = light
		end
		if piece.part.Name == "KitMuzzle" then
			muzzle.CFrame = piece.seat:Inverse() * CFrame.new(gun.muzzle :: Vector3)
			muzzle.Parent = piece.part
		end
	end
	local rest = GunView.rest()
	local hip = CFrame.new(hold.hip) * rest.gun
	local aimed = CFrame.new(-hold.sight.X, -hold.sight.Y, -hold.eye - hold.sight.Z) -- the sight in the middle of the view, dead level
	return {
		model = model,
		muzzle = muzzle,
		pose = function(view, m)
			local p = GunMotion.pose(gun, m.since, m.shots, m.reload, m.take)
			local from = view * hip:Lerp(aimed, m.aim)
			local at = from * p.gun
			for _, piece in pieces do
				local second = piece.group == "Spare"
				local own = if second then p.spare else p.parts[piece.group]
				piece.part.CFrame = (if own then at * own else at) * piece.seat
				piece.part.LocalTransparencyModifier = if p.hidden == piece.group or second and not own then 1 else 0
				if piece.glow then
					local lit = if second and not p.spent then piece.color elseif p.glow >= 0 then piece.color:Lerp(HOT, 0.75 * p.glow) else piece.color:Lerp(Color3.new(0.03, 0.06, 0.08), -0.9 * p.glow)
					piece.part.Color = lit:Lerp(Color3.new(), m.dim or 0)
				end
			end
			local right, left = at * CFrame.new(hold.grip) * rest.right, at * CFrame.new(p.left) * rest.left * p.lean
			if p.level then
				left = from.Rotation * rest.left.Rotation * p.lean + left.Position
			end
			for _, h in hands do
				h.part.CFrame = (if h.left then left else right) * h.seat
			end
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

return KitView
