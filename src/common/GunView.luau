--!strict
-- Your own first-person arms: copies of the soldier's own, posed from the approved Blender motion
-- (Config/TidelineMotion). GunClient puts the real gun on the same motion, so arms, gun and drum always agree.
-- The model is ReplicatedStorage.GunneryAssets.TidelineArms, built by tools/PrepareTidelineArms.luau.
local motion = require(script.Parent:WaitForChild("Config"):WaitForChild("TidelineMotion"))
local Encoding = game:GetService("EncodingService")

local GunView = {}

local FPS = 50
local LAST = 174
local SHOTS = { 10, 27, 44 } -- three takes of the recoil, used in turn
local SHOT_FRAMES = 16
local RELOAD_FROM, RELOAD_TO = 65, 155
local SWAP_FROM, SWAP_TO = 99, 102 -- the drum changes below the view

type Track = { CFrame }
local tracks: { [string]: Track } = {}
for name, data in motion :: { [string]: string } do
	local b = Encoding:Base64Decode(buffer.fromstring(data))
	local track = table.create(LAST + 1)
	for f = 0, LAST do
		local function n(i: number): number
			return buffer.readi16(b, f * 14 + i * 2)
		end
		track[f + 1] = CFrame.new(n(0) / 8000, n(1) / 8000, n(2) / 8000, n(3) / 32767, n(4) / 32767, n(5) / 32767, n(6) / 32767)
	end
	tracks[name] = track
end

function GunView.sample(name: string, frame: number): CFrame
	local track = tracks[name]
	local i = math.clamp(math.floor(frame), 0, LAST - 1)
	return track[i + 1]:Lerp(track[i + 2], math.clamp(frame - i, 0, 1))
end

-- Which frame of the motion to show. reload: 0 to 1 while reloading, else nil.
function GunView.frame(sinceShot: number, shot: number, reload: number?): number
	if reload then
		return RELOAD_FROM + (RELOAD_TO - RELOAD_FROM) * math.clamp(reload, 0, 1)
	end
	local f = sinceShot * FPS
	return if f >= 0 and f < SHOT_FRAMES then SHOTS[shot % #SHOTS + 1] + f else 0
end

-- The old drum leaves and the new one arrives at the same spot, off screen: hidden in between.
function GunView.drumHidden(frame: number): boolean
	return frame > SWAP_FROM and frame < SWAP_TO
end

export type View = { model: Model, pose: (view: CFrame, frame: number) -> (), destroy: () -> () }
type Piece = { part: BasePart, seat: CFrame, hand: string, fore: string }

-- `view` is the camera, with any sway already applied.
function GunView.build(source: Model): View
	local model = source:Clone()
	local pieces: { Piece } = {}
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then -- stored at its place from the wrist
			local side = p.Name:match("_(%a+)$") :: string
			table.insert(pieces, { part = p, seat = p.CFrame, hand = side .. "Hand", fore = side .. "Fore" })
		end
	end
	return {
		model = model,
		pose = function(view, frame)
			for _, p in pieces do
				p.part.CFrame = view * GunView.sample(p.hand, frame) * GunView.sample(p.fore, frame) * p.seat
			end
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

return GunView
