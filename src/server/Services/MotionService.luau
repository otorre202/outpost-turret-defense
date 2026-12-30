--!strict
-- High-Fidelity Motion (Avatar Settings > Movement) gives every soldier Roblox's own abilities, on keys this game already
-- uses: Shift, Ctrl, E, Q, F, G and the trigger. MoveRules runs and crouches here and nobody picks things up, so those come
-- off. The server takes them off; the clients follow. Does nothing while the motion system is Legacy Humanoid.
local Players = game:GetService("Players")

local UNUSED = { "Sprinting", "Crouching", "Grab", "Hold", "PlanGrab", "TriggerHeld", "Throw", "OrientHeld", "PositionHeld", "Manipulate" }

local MotionService = {}

function MotionService:Start()
	local found, AvatarAbilities = pcall(function()
		return (require :: any)("@rbx/AvatarAbilities") -- a Studio beta: missing where it isn't out yet
	end)
	if not found or not AvatarAbilities.waitForAbilityManager then -- newer ones don't have it, nor any of these abilities (seen 2026-12-29)
		return
	end
	local function onCharacter(character: Model)
		local manager = AvatarAbilities.waitForAbilityManager(character, 10)
		if not manager then
			return
		end
		for _, name in UNUSED do
			local ability = AvatarAbilities.Identifiers.Ability[name]
			if manager:HasAbility(ability) then
				manager:RemoveAbility(ability)
			end
		end
	end
	local function added(player: Player)
		player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			task.spawn(onCharacter, player.Character)
		end
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		added(player)
	end
end

return MotionService
