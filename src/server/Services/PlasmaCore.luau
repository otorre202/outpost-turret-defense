--!strict
-- The stolen plasma core (one of the timed events, RunRules.EVENTS): it comes down on one of the map's open spots, and somebody has to
-- walk there and hold E. PhaseService says when, and pays. Clients draw it (Outpost/PlasmaCore.client) from the tagged part: Born is the
-- server time it was dropped, Taken whether we got it (nil while it stands there).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("RunRules"))

local PlasmaCore = {}
PlasmaCore.onHeld = nil :: ((player: Player, core: BasePart) -> ())?

local now: BasePart? = nil

function PlasmaCore.drop(spot: Vector3): BasePart
	PlasmaCore.clear()
	local core = Instance.new("Part")
	core.Name, core.Size, core.Transparency, core.Anchored, core.CanCollide, core.CanQuery, core.CanTouch, core.CastShadow = "PlasmaCore", Vector3.new(3, 4, 3), 1, true, false, false, false, false
	core.CFrame = CFrame.new(spot + Vector3.new(0, 3, 0))
	core:SetAttribute("Born", Workspace:GetServerTimeNow())
	core:AddTag("PlasmaCore")
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText, prompt.HoldDuration, prompt.MaxActivationDistance = "Take the core", "Hold", RunRules.CORE_HOLD, 10
	prompt.RequiresLineOfSight, prompt.Enabled, prompt.Parent = false, false, core
	prompt.Triggered:Connect(function(player)
		if PlasmaCore.onHeld then
			PlasmaCore.onHeld(player, core)
		end
	end)
	task.delay(RunRules.CORE_FALL, function()
		prompt.Enabled = core:GetAttribute("Taken") == nil
	end)
	core.Parent, now = Workspace, core
	return core
end

-- It is ours, or out of time.
function PlasmaCore.close(core: BasePart, taken: boolean)
	local prompt = core:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Enabled = false
	end
	core:SetAttribute("Taken", taken)
	task.delay(3, core.Destroy, core)
end

function PlasmaCore.clear()
	if now then
		now:Destroy()
		now = nil
	end
end

return PlasmaCore
