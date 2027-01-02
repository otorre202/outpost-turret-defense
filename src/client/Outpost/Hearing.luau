--!strict
-- What the place you are in does to every sound, on top of GameAudio's mixer: the hangar rings, the passage is close, the hall of honor
-- carries for seconds, and down on the planet a shot comes back off the cliffs. And what you go through does it to your ears: a blast
-- close by takes the highs away for a moment, and lying there knocked out you hear it all from far off.
-- Sends off the sounds' faders; the dry sound, music and the interface stay as they are.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

require(ReplicatedStorage:WaitForChild("GameAudio")) -- it builds the mixer
local BayPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("BayPlan"))

local Hearing = {}
local player = Players.LocalPlayer
-- wet, echo: dB. decay: seconds. high: Hz, what the walls don't swallow
type Room = { wet: number, decay: number, early: number, late: number, high: number, echo: number }
local ROOMS: { [string]: Room } = {
	Ship = { wet = -15, decay = 1.2, early = 0.012, late = 0.022, high = 6000, echo = -80 },
	Passage = { wet = -12, decay = 0.8, early = 0.006, late = 0.012, high = 5000, echo = -80 },
	Armory = { wet = -18, decay = 0.6, early = 0.005, late = 0.01, high = 3800, echo = -80 }, -- boards and crates swallow it
	Workshop = { wet = -13, decay = 1.5, early = 0.012, late = 0.025, high = 7000, echo = -80 }, -- bare metal
	Hall = { wet = -8, decay = 4.2, early = 0.03, late = 0.06, high = 6500, echo = -80 },
	Planet = { wet = -23, decay = 2, early = 0.08, late = 0.1, high = 3200, echo = -20 },
	Film = { wet = -80, decay = 1.2, early = 0.012, late = 0.022, high = 6000, echo = -80 }, -- the cutscenes are mixed as they are
}
local PLACE = { deck = "Ship", armory = "Armory", workshop = "Workshop", passage = "Passage", hall = "Hall" } -- BayPlan.room
local CLIFFS, BACK = 0.36, 0.3 -- seconds until the shot comes back, and how much of it does once more
local CLEAR, FAR = 20000, 850 -- Hz: ears as they should be, and knocked down

local mixer = SoundService:WaitForChild("GameAudioMixer", 20) :: Folder?
local muffled = 0 -- 0 to 1
if mixer then
	local master, limiter = mixer:WaitForChild("Master") :: AudioFader, mixer:WaitForChild("MasterLimiter") :: AudioLimiter
	local function node(kind: string, name: string): any
		local n = Instance.new(kind)
		n.Name, n.Archivable, n.Parent = name, false, mixer
		return n
	end
	local function wire(from: Instance, to: Instance)
		local w = Instance.new("Wire")
		w.Name, w.Archivable, w.SourceInstance, w.TargetInstance, w.Parent = "Room", false, from, to, to
	end
	local room, echo, dull = node("AudioReverb", "Room"), node("AudioEcho", "Cliffs"), node("AudioFilter", "CliffsDull")
	room.DryLevel, room.WetLevel, echo.DryLevel, echo.WetLevel, echo.DelayTime, echo.Feedback = -80, -80, -80, -80, CLIFFS, BACK
	dull.FilterType, dull.Frequency = Enum.AudioFilterType.Lowpass12dB, 2400
	for _, bus in { "SFX", "Character" } do
		local fader = mixer:WaitForChild(bus)
		wire(fader, room)
		wire(fader, echo)
	end
	wire(room, master)
	wire(echo, dull)
	wire(dull, master)

	-- everything goes through your ears last
	local ears = node("AudioFilter", "Ears")
	ears.FilterType, ears.Frequency, ears.Bypass = Enum.AudioFilterType.Lowpass12dB, CLEAR, true
	local out = master:FindFirstChild("ToMasterLimiter")
	if out and out:IsA("Wire") then
		wire(ears, limiter)
		out.TargetInstance = ears
	end

	local ship: Model? = nil
	local function where(): string
		if player:GetAttribute("Dropping") or player:GetAttribute("Riding") then
			return "Film"
		elseif player:GetAttribute("Aboard") == false then
			return "Planet"
		end
		ship = ship or Workspace:FindFirstChild("LongWatch") :: Model?
		local camera = Workspace.CurrentCamera
		if ship and camera then
			return PLACE[BayPlan.room(ship:GetPivot():PointToObjectSpace(camera.CFrame.Position))]
		end
		return "Ship"
	end
	local now, look = "", 0
	RunService.Heartbeat:Connect(function(dt)
		look -= dt
		if look <= 0 then
			look = 0.2
			local place = where()
			if place ~= now then
				local slow = if now == "" then 0 else 0.7
				now = place
				player:SetAttribute("InHall", place == "Hall" or place == "Passage") -- the score knows it too (MusicRules)
				local r = ROOMS[place]
				TweenService:Create(room, TweenInfo.new(slow), { WetLevel = r.wet, DecayTime = r.decay, EarlyDelayTime = r.early, LateDelayTime = r.late, HighCutFrequency = r.high }):Play()
				TweenService:Create(echo, TweenInfo.new(slow), { WetLevel = r.echo }):Play()
			end
		end
		muffled = math.max(0, muffled - dt * 1.1)
		local shut = math.max(muffled, if player:GetAttribute("Downed") then 1 else 0)
		local want = CLEAR * (FAR / CLEAR) ^ shut
		ears.Frequency += (want - ears.Frequency) * math.min(1, dt * (if want < ears.Frequency then 30 else 5))
		ears.Bypass = shut == 0 and ears.Frequency > CLEAR * 0.95
	end)
end

-- Something went off close to you. hard: 1 is as near as it gets.
function Hearing.stun(hard: number)
	muffled = math.max(muffled, math.clamp(hard, 0, 0.85))
end

return Hearing
