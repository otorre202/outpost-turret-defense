--!strict
-- One session-locked profile per player (ProfileStore). Every change goes
-- through this service, which mirrors the fields to player attributes so the
-- client UI and other server scripts can read them.
-- Studio has saves of its own (BUG-053): a save can only be open in one place, so a playtest would throw its player out of the live
-- game. The first time, a Studio save starts as a copy of the live one.
-- In Studio with API access off, ProfileStore uses a mock store: play works,
-- nothing is saved, and the console says "data will not be saved".
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ProfileStore = require(script.Parent.Parent:WaitForChild("Packages"):WaitForChild("ProfileStore")) :: any
local ProfileTemplate = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Data"):WaitForChild("ProfileTemplate"))
local Arsenal = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local ArmorRules = require(ReplicatedStorage.Shared:WaitForChild("Rules"):WaitForChild("ArmorRules"))
local ClassRules = require(ReplicatedStorage.Shared:WaitForChild("Rules"):WaitForChild("ClassRules"))
local GunRules = require(ReplicatedStorage.Shared:WaitForChild("Rules"):WaitForChild("GunRules"))
local TouchRules = require(ReplicatedStorage.Shared:WaitForChild("Rules"):WaitForChild("TouchRules"))
local TurretRules = require(ReplicatedStorage.Shared.Rules:WaitForChild("TurretRules"))
local UnlockRules = require(ReplicatedStorage.Shared.Rules:WaitForChild("UnlockRules"))
local StrikeRules = require(ReplicatedStorage.Shared.Rules:WaitForChild("StrikeRules"))

local STORE_NAME = "OutpostProfile_v1"
local LEGACY_STORE = "OutpostPlayerState_v1"
local KICK_MESSAGE = "Could not load your save. Please rejoin."

local DataService = { Priority = 100 }

local store: any
local live: any = nil -- in Studio: the real saves, only ever read
local profiles: { [Player]: any } = {}
local loadedEvent = Instance.new("BindableEvent")
DataService.onLoaded = loadedEvent.Event -- fires (player) once the profile is ready
-- Set by PhaseService: the last chance to change a save, just before it is written for good. The player may already be gone.
-- reason: "Manual" (left), "External" (another server took the save) or "Shutdown".
DataService.onClosing = nil :: ((player: Player, data: ProfileTemplate.Data, reason: string) -> ())?

local function mirror(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local d = profile.Data
	for _, key in { "Points", "Score", "Level", "XP", "Xenite", "Streak", "BestTime", "TutorialDone", "CareerPower" } do
		player:SetAttribute(key, d[key])
	end
	for id, gun in Arsenal.GUNS do
		player:SetAttribute("Owns" .. id, GunRules.owns(d.Purchases, id))
		local levels = d.Weapons[id] or {}
		for _, stat in gun.lines do
			player:SetAttribute(id .. stat, levels[stat] or 0)
		end
	end
	for kind, shop in TurretRules.SHOP do
		for stat in shop.stats do
			player:SetAttribute(shop.word .. stat, d.Turrets[kind][stat])
		end
	end
	for name in StrikeRules.KINDS do
		player:SetAttribute(name .. "Run", d.Purchases[name .. "Run"] == true)
	end
	for name in TurretRules.KINDS do
		player:SetAttribute("Owns" .. name, d.Purchases[name] == true)
	end
	player:SetAttribute("Class", if ClassRules.CLASSES[d.Class] then d.Class else ClassRules.START)
	player:SetAttribute("SuitTier", ArmorRules.tier(d.Suit.Tier))
	player:SetAttribute("SuitShown", d.Suit.Shown)
	for name, on in d.Look do
		player:SetAttribute("Look" .. name, on)
	end
	for _, kind in UnlockRules.KINDS do
		local id = d.Worn[kind]
		player:SetAttribute("Worn" .. kind, if UnlockRules.may(kind, id, d.Level) then id else "")
	end
	for _, name in TouchRules.NAMES do
		local at = d.Touch[name]
		player:SetAttribute("Touch" .. name, if at then Vector3.new(at[1], at[2], at[3] or 1) else nil)
	end
	player:SetAttribute("TouchFade", if d.Touch.Fade then d.Touch.Fade[1] else 0)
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
	if live and profile.SessionLoadCount == 1 then
		local real = live:GetAsync("Player_" .. player.UserId)
		for key, value in if real then real.Data else {} do
			profile.Data[key] = value
		end
	end
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	importLegacy(player, profile.Data)
	ProfileTemplate.refund(profile.Data)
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
	local studio = RunService:IsStudio()
	store = ProfileStore.New(if studio then STORE_NAME .. "_Studio" else STORE_NAME, ProfileTemplate.TEMPLATE)
	live = if studio then ProfileStore.New(STORE_NAME, ProfileTemplate.TEMPLATE) else nil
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
