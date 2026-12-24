--!strict
-- One session-locked profile per player (ProfileStore). Every change goes
-- through this service, which mirrors the fields to player attributes so the
-- client UI and other server scripts can read them.
-- In Studio with API access off, ProfileStore uses a mock store: play works,
-- nothing is saved, and the console says "data will not be saved".
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileStore = require(script.Parent.Parent:WaitForChild("Packages"):WaitForChild("ProfileStore")) :: any
local ProfileTemplate = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Data"):WaitForChild("ProfileTemplate"))
local TouchRules = require(ReplicatedStorage.Shared:WaitForChild("Rules"):WaitForChild("TouchRules"))
local TurretRules = require(ReplicatedStorage.Shared.Rules:WaitForChild("TurretRules"))

local STORE_NAME = "OutpostProfile_v1"
local LEGACY_STORE = "OutpostPlayerState_v1"
local KICK_MESSAGE = "Could not load your save. Please rejoin."

local DataService = { Priority = 100 }

local store: any
local profiles: { [Player]: any } = {}
local loadedEvent = Instance.new("BindableEvent")
DataService.onLoaded = loadedEvent.Event -- fires (player) once the profile is ready
-- Set by PhaseService: the last chance to change a save, just before it is written for good. The player may already be gone.
-- reason: "Manual" (left), "External" (another server took the save) or "Shutdown".
DataService.onClosing = nil :: ((player: Player, data: ProfileTemplate.Data, reason: string) -> ())?

local UPGRADE_ATTRS = { Damage = "DamageLevel", FireRate = "FireRateLevel", Ammo = "AmmoLevel", Reload = "ReloadLevel" }

local function mirror(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local d = profile.Data
	for _, key in { "Points", "Score", "Level", "XP", "Xenite", "Streak", "BestTime", "TutorialDone", "CareerPower" } do
		player:SetAttribute(key, d[key])
	end
	for stat, attr in UPGRADE_ATTRS do
		player:SetAttribute(attr, d.Weapons.PlasmaMG[stat])
	end
	for kind, shop in TurretRules.SHOP do
		for stat in shop.stats do
			player:SetAttribute(shop.word .. stat, d.Turrets[kind][stat])
		end
	end
	player:SetAttribute("LookBlur", d.Look.Blur)
	player:SetAttribute("LookMarks", d.Look.Marks)
	player:SetAttribute("LookMusic", d.Look.Music)
	for _, name in TouchRules.NAMES do
		local at = d.Touch[name]
		player:SetAttribute("Touch" .. name, if at then Vector2.new(at[1], at[2]) else nil)
	end
end

local function importLegacy(player: Player, data: any)
	if data.LegacyImported then
		return
	end
	local ok, old = pcall(function()
		return DataStoreService:GetDataStore(LEGACY_STORE):GetAsync("player_" .. player.UserId)
	end)
	-- Only mark the import done after a successful read, so an outage is retried next join.
	if ok then
		ProfileTemplate.importLegacy(data, if type(old) == "table" then old else nil)
	end
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync("Player_" .. player.UserId, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		if player.Parent == Players then
			player:Kick(KICK_MESSAGE)
		end
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.OnLastSave:Connect(function(reason: string)
		if DataService.onClosing then
			local ok, err = pcall(DataService.onClosing, player, profile.Data, reason)
			if not ok then
				warn("[DataService] closing: " .. tostring(err)) -- never lose the save over it
			end
		end
	end)
	profile.OnSessionEnd:Connect(function()
		-- Ended from outside (another server stole the lock): stop this session.
		-- Our own EndSession on leave clears profiles[player] first, so no kick then.
		if profiles[player] ~= profile then
			return
		end
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick(KICK_MESSAGE)
		end
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	importLegacy(player, profile.Data)
	mirror(player)
	player:SetAttribute("DataLoaded", true)
	loadedEvent:Fire(player)
end

-- API -------------------------------------------------------------------
function DataService.get(player: Player): ProfileTemplate.Data?
	local profile = profiles[player]
	return profile and profile.Data or nil
end

function DataService.isLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

-- Mutate a player's data and mirror it. Returns false if not loaded.
function DataService.update(player: Player, fn: (ProfileTemplate.Data) -> ()): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	fn(profile.Data)
	mirror(player)
	return true
end

function DataService.spend(player: Player, n: number): boolean
	local d = DataService.get(player)
	if not d or n < 0 or d.Points < n then
		return false
	end
	return DataService.update(player, function(data)
		data.Points -= n
	end)
end

-- Lifecycle ---------------------------------------------------------------
function DataService:Init()
	store = ProfileStore.New(STORE_NAME, ProfileTemplate.TEMPLATE)
end

function DataService:Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		profiles[player] = nil
		if profile then
			profile:EndSession()
		end
	end)
end

return DataService
