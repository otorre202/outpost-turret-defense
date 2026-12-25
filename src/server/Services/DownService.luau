--!strict
-- Down but not out (co-op only; ship loop spec "Going down", spec v1 section 4). A soldier who would have died drops to their
-- knees instead: they can crawl, not shoot, and robots leave them alone. A partner holds the prompt on them to get them up.
-- PhaseService decides who goes down and drives the clock (tick), so a pause stops it.
-- Player attributes: Downed, DownLeft (whole seconds), Helped (a partner is on it), Reviving (you are the one holding).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rules = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules")
local RunRules = require(Rules:WaitForChild("RunRules"))
local ClassRules = require(Rules:WaitForChild("ClassRules"))
local MoveRules = require(Rules:WaitForChild("MoveRules"))

local DownService = {}

local LAG = 0.4 -- the client finishes its 3 seconds a little before the server has counted them

type Down = { clock: RunRules.Down, humanoid: Humanoid, walk: number, jump: number, prompt: ProximityPrompt, helper: Player? }
local downs: { [Player]: Down } = {}
local able: (Player) -> Model? = function()
	return nil
end

-- fighting(player): their character, when they are up and on the planet.
function DownService.setup(fighting: (Player) -> Model?)
	able = fighting
end

function DownService.isDown(player: Player): boolean
	return downs[player] ~= nil
end

local function setHelper(player: Player, d: Down, helper: Player?)
	if d.helper then
		d.helper:SetAttribute("Reviving", nil)
	end
	d.helper = helper
	player:SetAttribute("Helped", if helper then true else nil)
	if helper then
		helper:SetAttribute("Reviving", true)
	end
end

-- No longer down, whatever the reason. Doesn't touch their health.
function DownService.clear(player: Player)
	local d = downs[player]
	if not d then
		return
	end
	setHelper(player, d, nil)
	downs[player] = nil
	(d.prompt.Parent or d.prompt):Destroy()
	d.humanoid.WalkSpeed, d.humanoid.JumpPower = d.walk, d.jump
	player:SetAttribute("Downed", nil)
	player:SetAttribute("DownLeft", nil)
	local gun = player:FindFirstChild("Backpack") and (player :: any).Backpack:FindFirstChildOfClass("Tool")
	if gun and d.humanoid.Health > 0 then
		d.humanoid:EquipTool(gun)
	end
end

local function getUp(player: Player, d: Down)
	local helper = d.helper
	d.humanoid.Health = d.humanoid.MaxHealth * (helper and ClassRules.of(helper).wakes or RunRules.REVIVE_HEALTH)
	DownService.clear(player)
	return helper
end

function DownService.knock(player: Player, humanoid: Humanoid, root: BasePart)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText, prompt.ObjectText = "RevivePrompt", "Get them up", player.DisplayName
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = RunRules.REVIVE_HOLD, RunRules.REVIVE_RANGE, false
	local d: Down = { clock = RunRules.newDown(), humanoid = humanoid, walk = humanoid.WalkSpeed, jump = humanoid.JumpPower, prompt = prompt, helper = nil }
	downs[player] = d
	humanoid.Health = 1
	humanoid.WalkSpeed, humanoid.JumpPower = MoveRules.CRAWL, 0
	player:SetAttribute("DownLeft", RunRules.REVIVE_WINDOW)
	player:SetAttribute("Downed", true)
	humanoid:UnequipTools()
	prompt.PromptButtonHoldBegan:Connect(function(by)
		if by ~= player and not d.helper and downs[player] == d and able(by) then
			setHelper(player, d, by)
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(by)
		if by == d.helper and downs[player] == d then
			if d.clock.held >= RunRules.REVIVE_HOLD - LAG then
				getUp(player, d)
			else
				setHelper(player, d, nil)
			end
		end
	end)
	local at = Instance.new("Attachment") -- at eye level: a prompt at the hips is off the screen when you stand over them
	at.Name, at.Position, at.Parent = "ReviveAt", Vector3.new(0, 1.3, 0), root
	prompt.Parent = at
end

-- dt: unpaused seconds. canHelp(player): somebody is still able to come for them.
function DownService.tick(dt: number, canHelp: (Player) -> boolean)
	for player, d in table.clone(downs) do
		if d.humanoid.Health <= 0 then
			continue -- reset or fell: Died is on its way
		end
		local helper = d.helper
		local body = helper and able(helper)
		local root = d.humanoid.RootPart
		if helper and not (body and root and (body:GetPivot().Position - root.Position).Magnitude <= RunRules.REVIVE_RANGE + 3) then
			setHelper(player, d, nil) -- hit, walked off or left
		end
		local now = RunRules.tickDown(d.clock, dt * (d.helper and ClassRules.of(d.helper).lifts or 1), d.helper ~= nil)
		if now == "up" then
			getUp(player, d)
		elseif now == "out" or not canHelp(player) then
			d.humanoid.Health = 0 -- Died does the rest
		else
			player:SetAttribute("DownLeft", math.ceil(d.clock.left))
			d.humanoid.Health = 1
		end
	end
end

Players.PlayerRemoving:Connect(function(player)
	DownService.clear(player)
	for other, d in downs do
		if d.helper == player then
			setHelper(other, d, nil)
		end
	end
end)

return DownService
