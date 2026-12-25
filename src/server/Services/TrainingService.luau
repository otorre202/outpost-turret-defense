--!strict
-- Who is in training and how far they are (TrainingRules). A new save is offered it on the ship; skipping gives the reward up for good.
-- Player attributes: Training (the step's name, "offer" first, nil when there is none) and TrainingLeft.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Progression = require(Shared:WaitForChild("Config"):WaitForChild("Progression"))
local Arsenal = require(Shared.Config:WaitForChild("Arsenal"))
local GunRules = require(Shared:WaitForChild("Rules"):WaitForChild("GunRules"))
local TrainingRules = require(Shared:WaitForChild("Rules"):WaitForChild("TrainingRules"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local TrainingService = { Priority = 45 }

local states: { [Player]: TrainingRules.State } = setmetatable({}, { __mode = "k" }) :: any

local function show(player: Player)
	local s = states[player]
	player:SetAttribute("Training", if s then TrainingRules.name(s) else nil)
	player:SetAttribute("TrainingLeft", if s then s.left else nil)
end

function TrainingService.event(player: Player, what: string)
	local s = states[player]
	if not s or not TrainingRules.event(s, what) then
		return
	end
	if TrainingRules.done(s) then
		states[player] = nil
		DataService.update(player, function(d)
			d.TutorialDone = true
			d.Level, d.XP = Progression.addXP(d.Level, d.XP, TrainingRules.XP)
		end)
		Net.fireClient(player, "UINotice", `Training complete. {TrainingRules.XP} XP earned.`)
	end
	show(player)
end

-- The states of these players, if every one of them is in training and has started; nil otherwise. Then the mission goes easy.
function TrainingService.drill(players: { Player }): { TrainingRules.State }?
	local list = {}
	for _, player in players do
		local s = states[player]
		if not s or s.step == 0 then
			return nil
		end
		table.insert(list, s)
	end
	return if #list > 0 then list else nil
end

local function choose(player: Player, yes: boolean)
	local s, d = states[player], DataService.get(player)
	if not s or s.step ~= 0 or not d then
		return
	end
	if not yes then
		states[player] = nil
		DataService.update(player, function(data)
			data.TutorialDone = true
		end)
		show(player)
		return
	end
	if not d.TrainingPaid then -- once, however often they start it
		DataService.update(player, function(data)
			data.TrainingPaid = true
			data.Points += TrainingRules.POINTS
		end)
		Net.fireClient(player, "PointsGained", TrainingRules.POINTS, "Training")
	end
	TrainingService.event(player, "start")
end

local function loaded(player: Player)
	local d = DataService.get(player)
	if d and not d.TutorialDone then
		states[player] = TrainingRules.new()
		show(player)
	end
	player:GetAttributeChangedSignal("CareerPower"):Connect(function()
		TrainingService.event(player, "upgraded")
	end)
end

function TrainingService:Start()
	Net.on("TrainingChoice", { "boolean" }, choose, 2)
	DataService.onLoaded:Connect(loaded)
	for _, player in Players:GetPlayers() do
		if DataService.isLoaded(player) then
			loaded(player)
		end
	end
	for _, station in CollectionService:GetTagged("ShipStation") do
		local prompt = station:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.Triggered:Connect(function(player)
				if station.Name == "TurretWorkshop" then
					TrainingService.event(player, "workshop")
				elseif station.Name == "Gunsmith" then -- nothing left to spend: looking is enough
					local cheapest = math.huge
					for id, gun in Arsenal.GUNS do
						for _, stat in if player:GetAttribute("Owns" .. id) then gun.lines else {} do
							local level = GunRules.level(player, id, stat)
							cheapest = math.min(cheapest, if level < GunRules.MAX then GunRules.cost(level) else math.huge)
						end
					end
					if ((player:GetAttribute("Points") :: number?) or 0) < cheapest then
						TrainingService.event(player, "upgraded")
					end
				end
			end)
		end
	end
end

return TrainingService
