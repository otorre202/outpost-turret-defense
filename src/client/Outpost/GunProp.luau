--!strict
-- A gun as an object, with its real pieces and materials: on a stand, in a crate, in the shop's picture. Its grip is the origin, its
-- muzzle points along -Z, and -X is the side you see while you hold it (Arsenal).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local KitView = require(Shared:WaitForChild("KitView"))
local SwordKit = require(Shared:WaitForChild("SwordKit"))

export type Piece = { part: BasePart, seat: CFrame, group: string }
export type Prop = { pieces: { Piece }, place: (at: CFrame) -> () }

-- only: just this piece of it, a magazine for the shelf. Its middle is the origin then.
return function(id: string, parent: Instance, scale: number?, only: string?): Prop
	local size, gun = scale or 1, Arsenal.GUNS[id]
	local pieces: { Piece } = {}
	if gun.kit then
		for _, p in KitView.pieces((ReplicatedStorage :: any).Assets:WaitForChild(gun.kit)) do
			if only == nil or p.group == only then
				table.insert(pieces, { part = p.part, seat = p.seat, group = p.group })
			end
		end
	elseif gun.melee then
		for _, p in SwordKit.build(SwordKit.CYAN):GetChildren() :: { any } do
			local weld = p:FindFirstChildOfClass("Weld")
			if weld then
				table.insert(pieces, { part = p, seat = weld.C0, group = "Body" })
				weld:Destroy()
				p.Anchored = true
			end
		end
	else -- the TC-16 is a tool, and its rig looks along +Z
		local tool = ReplicatedStorage:WaitForChild("GunneryAssets"):WaitForChild("PlasmaMG") :: Tool
		local grip = tool:GetPivot() * CFrame.Angles(0, math.pi, 0)
		for _, d in tool:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local p = d:Clone()
				for _, c in p:GetDescendants() do
					if not c:IsA("SurfaceAppearance") then
						c:Destroy()
					end
				end
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				table.insert(pieces, { part = p, seat = grip:ToObjectSpace(d.CFrame), group = if d.Name:find("^AmmoBox") then "Drum" else "Body" })
			end
		end
	end
	if only and pieces[1] then
		local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
		for _, piece in pieces do -- every piece sits square to the gun
			local half = piece.seat:VectorToWorldSpace(piece.part.Size / 2):Abs()
			low, high = low:Min(piece.seat.Position - half), high:Max(piece.seat.Position + half)
		end
		for _, piece in pieces do
			piece.seat -= (low + high) / 2
		end
	end
	for _, piece in pieces do
		piece.part.Size *= size
		piece.part.Parent = parent
	end
	return {
		pieces = pieces,
		place = function(at)
			for _, piece in pieces do
				piece.part.CFrame = at * (piece.seat.Rotation + piece.seat.Position * size)
			end
		end,
	}
end
