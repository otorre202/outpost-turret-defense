--!strict
-- A copy of one of your own arms, drawn on the camera: for the sword, the wrist menu and a grenade. It wears your suit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArmorRules = require(Shared:WaitForChild("Rules"):WaitForChild("ArmorRules"))
local SuitKit = require(Shared:WaitForChild("SuitKit"))

local ViewArm = {}
local player = Players.LocalPlayer
local STRETCH = 2.8 -- a whole arm's upper half is this much longer: it starts behind your eyes, so you never see where it ends
local arms = ReplicatedStorage:WaitForChild("GunneryAssets"):WaitForChild("TidelineArms")

-- place(nil) takes it away. The hand's y points back along the arm; the outside of the wrist is at -x (these arms are turned that way).
-- whole: the upper arm too, straight on. side: Right if you don't say.
function ViewArm.new(name: string, whole: boolean?, side: string?): (place: CFrame?) -> ()
	local hand = (arms:WaitForChild("Hand_" .. (side or "Right")) :: BasePart).CFrame:Inverse()
	local model = Instance.new("Model")
	model.Name = name
	local parts: { { part: BasePart, seat: CFrame } } = {}
	local function dress()
		model:ClearAllChildren()
		table.clear(parts)
		for _, p in SuitKit.arms(ArmorRules.shown(player)):GetChildren() :: { any } do
			if p.Name:find(`_{side or "Right"}$`) and (whole or not p.Name:find("UpperArm")) then
				local copy = p:Clone()
				copy.Parent = model
				local seat = hand * p.CFrame
				if whole and p.Name:find("UpperArm") then
					local along = seat:VectorToObjectSpace(Vector3.yAxis):Abs()
					local axis = if along.X > 0.7 then Vector3.xAxis elseif along.Y > 0.7 then Vector3.yAxis else Vector3.zAxis
					local long = p.Size:Dot(axis)
					copy.Size += axis * long * (STRETCH - 1)
					seat += Vector3.yAxis * long * (STRETCH - 1) / 2
				end
				table.insert(parts, { part = copy, seat = seat })
			end
		end
	end
	for _, attribute in { "SuitTier", "SuitShown" } do
		player:GetAttributeChangedSignal(attribute):Connect(dress)
	end
	dress()
	return function(place)
		if place then
			for _, a in parts do
				a.part.CFrame = place * a.seat
			end
		end
		model.Parent = if place then workspace.CurrentCamera else nil
	end
end

return ViewArm
