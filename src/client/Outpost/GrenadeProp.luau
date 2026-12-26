--!strict
-- A grenade from the field kit, any size: put(where its middle is). core: the glowing cell, for a light or a trail.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

export type Prop = { model: Model, put: (at: CFrame) -> (), core: BasePart }
-- kind: a name from GrenadeRules.KINDS.
return function(kind: string, scale: number): Prop
	local model, parts, seats = Instance.new("Model"), {}, {}
	local core: BasePart
	model.Name = "Grenade"
	for _, src in ReplicatedStorage:WaitForChild("Assets"):WaitForChild("FieldKit"):GetChildren() do
		if src:IsA("BasePart") and src.Name:find("^" .. kind .. "_") then
			local p, seat = src:Clone(), src.PivotOffset:Inverse()
			p.Size *= scale
			p.PivotOffset, p.Parent = CFrame.identity, model
			table.insert(parts, p)
			table.insert(seats, seat.Rotation + seat.Position * scale)
			core = if p.Material == Enum.Material.Neon or not core then p else core
		end
	end
	return {
		model = model,
		core = core,
		put = function(at)
			local cfs = table.create(#parts)
			for i, seat in seats do
				cfs[i] = at * seat
			end
			if model:IsDescendantOf(Workspace) then
				Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			else -- in a picture
				for i, p in parts do
					p.CFrame = cfs[i]
				end
			end
		end,
	}
end
