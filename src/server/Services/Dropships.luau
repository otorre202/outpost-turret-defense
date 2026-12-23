--!strict
-- The enemy's dropships. One at a time comes to a landing field (parts tagged LandingField) and drops its squad.
-- Clients draw it (Outpost/Dropship.client) from a folder in Workspace.EnemyAir: Field (where), Clock (seconds since it was called).
-- Here it is only a floor and two ramps the troopers walk off. It can't be hurt yet: that comes with the SAM site.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("DropshipRules"))

local Dropships = {}

type Ship = { model: Folder, at: CFrame, t: number, told: number, squad: number, off: number, floor: { BasePart } }
export type Step = (from: Vector3, to: Vector3) -> () -- a trooper leaves: from the bay, down the ramp to here

local ship: Ship? = nil
local lastField: BasePart? = nil
local air: Folder

local function floor(at: CFrame, size: Vector3, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency = "Floor", size, at, 1
	p.Anchored, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false
	p.Parent = parent
	return p
end

-- Sends one with this many aboard. Returns the lane it is bound for, or nil if one is still here.
function Dropships.call(squad: number): string?
	local fields = CollectionService:GetTagged("LandingField")
	if ship or #fields == 0 then
		return nil
	end
	local again = if #fields > 1 and lastField then table.find(fields, lastField) else nil -- never the same lane twice running
	if again then
		table.remove(fields, again)
	end
	local field = fields[math.random(#fields)] :: BasePart
	lastField = field
	if not air then
		air = Instance.new("Folder")
		air.Name, air.Parent = "EnemyAir", Workspace
	end
	local model = Instance.new("Folder")
	model.Name = "Dropship"
	model:SetAttribute("Field", field.Position)
	model:SetAttribute("Clock", 0)
	model.Parent = air
	ship = { model = model, at = CFrame.new(field.Position), t = 0, told = 0, squad = squad, off = 0, floor = {} }
	return field:GetAttribute("Lane")
end

-- dt: unpaused seconds.
function Dropships.tick(dt: number, step: Step)
	local s = ship
	if not s then
		return
	end
	s.t += dt
	if s.t - s.told >= 0.5 then
		s.told = s.t
		s.model:SetAttribute("Clock", s.t)
	end
	local keel = s.at * Rules.at(Rules.LANDED)
	if #s.floor == 0 and s.t >= Rules.LANDED and s.t < Rules.LEAVES then
		table.insert(s.floor, floor(keel * CFrame.new(0, Rules.FLOOR - 0.5, 0), Vector3.new(18, 1, 9), s.model))
		for _, side in { 1, -1 } do
			local hinge = keel * CFrame.Angles(0, if side == 1 then 0 else math.pi, 0) * CFrame.new(Rules.HINGE) * CFrame.Angles(0, 0, -math.rad(Rules.OPEN))
			table.insert(s.floor, floor(hinge * CFrame.new(3, -0.5, 0), Vector3.new(7, 1, 9), s.model))
		end
	end
	while s.off < s.squad do
		local at, side = Rules.leaves(s.off + 1)
		if s.t < at then
			break
		end
		s.off += 1
		local aside = (math.random() - 0.5) * 5
		step(keel * Vector3.new(side * 4, Rules.FLOOR, aside), keel * Vector3.new(side * 19, -Rules.HOVER, aside * 1.6))
	end
	if s.t >= Rules.LEAVES and #s.floor > 0 then
		for _, p in s.floor do
			p:Destroy()
		end
		table.clear(s.floor)
	end
	if s.t >= Rules.TOTAL then
		s.model:Destroy()
		ship = nil
	end
end

function Dropships.clear()
	if ship then
		ship.model:Destroy()
		ship = nil
	end
end

return Dropships
