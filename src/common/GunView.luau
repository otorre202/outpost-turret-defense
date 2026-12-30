--!strict
-- Everything in your own first-person view: copies of the soldier's arms and of the gun, posed from the approved
-- Blender motion (Config/TidelineMotion). All of it is anchored and placed from the camera, in one step. The gun you
-- really hold hangs on your walking body, a physics step behind, and shakes against the arms if it is drawn instead.
-- The arms are ReplicatedStorage.GunneryAssets.TidelineArms, built by tools/PrepareTidelineArms.luau.
local motion = require(script.Parent:WaitForChild("Config"):WaitForChild("TidelineMotion"))
local Encoding = game:GetService("EncodingService")
local Rules = script.Parent:WaitForChild("Rules")
local along = require(Rules:WaitForChild("GunMotion")).along
local ReloadTakes = require(Rules:WaitForChild("ReloadTakes"))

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

-- Another way to reload it (ReloadTakes.BAKED): how far into the motion it is, and how the gun is held on top of it.
function GunView.take(take: string?, reload: number): (number, CFrame)
	local other = if take then (ReloadTakes.BAKED :: any)[take] else nil
	if not other then
		return reload, CFrame.identity
	end
	local turns = {}
	for i, key in other.gun do
		turns[i] = { key[1], key[3] }
	end
	local r = along(reload, turns)
	return along(reload, other.pace), CFrame.new(along(reload, other.gun)) * CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
end

-- The old drum leaves and the new one arrives at the same spot, off screen: hidden in between.
function GunView.drumHidden(frame: number): boolean
	return frame > SWAP_FROM and frame < SWAP_TO
end

-- What a view needs to know each frame. since: seconds after the last shot. reload: 0 to 1, or nil. aim: 0 from the hip, 1 on the sights.
-- dim: how much darker its lights are.
export type Moment = { since: number, shots: number, reload: number?, take: string?, aim: number, dim: number? }
export type View = { model: Model, muzzle: Attachment, pose: (view: CFrame, m: Moment) -> (), destroy: () -> () }

local PLACE = CFrame.new(0.26, -0.325, -0.23) -- the gun and arms from the camera: low and to the side, enemies on the right stay in view
local SIGHT, EYE = Vector3.new(0, 0.41, -0.2), 0.95 -- where you look along the TC-16 when you aim, just over its handle, and how far off
local KICK = 0.22 -- how much of the authored recoil is left: plasma hardly kicks (owner, 2026-12-23)

-- Where the gun and both wrists are at rest: the gun from the camera, the wrists from the gun.
function GunView.rest(): { gun: CFrame, right: CFrame, left: CFrame }
	local gun = GunView.sample("Gun", 0)
	return { gun = PLACE * gun, right = gun:Inverse() * GunView.sample("RightHand", 0), left = gun:Inverse() * GunView.sample("LeftHand", 0) }
end
type Piece = { part: BasePart, seat: CFrame, track: string, own: string? } -- own: a second motion on top, in track's frame

-- arms: TidelineArms. gun: the PlasmaMG template. pose's `view` is the camera, with any sway already applied.
function GunView.build(arms: Model, gun: Instance): View
	local model = arms:Clone()
	local pieces: { Piece } = {}
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then -- stored at its place from the wrist
			local side = p.Name:match("_(%a+)$") :: string
			table.insert(pieces, { part = p, seat = p.CFrame, track = side .. "Hand", own = side .. "Fore" })
		end
	end
	local receiver = gun:FindFirstChild("MainReceiver") :: BasePart
	local home = receiver:GetPivot():Inverse()
	local muzzle = (gun:FindFirstChild("Muzzle", true) :: Attachment):Clone()
	local drum: BasePart? = nil
	for _, source in gun:GetChildren() do
		if source:IsA("BasePart") and source.Name:find("_Tideline") then
			local p = source:Clone()
			for _, d in p:GetChildren() do
				if not d:IsA("SurfaceAppearance") then
					d:Destroy()
				end
			end
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
			p.Parent = model
			local isDrum = source.Name:find("^AmmoBox_") ~= nil
			table.insert(pieces, { part = p, seat = home * source.CFrame, track = "Gun", own = if isDrum then "Drum" else nil })
			if isDrum then
				drum = p
			elseif source.Name == "MainReceiver_TidelineBody" then
				muzzle.CFrame = source.CFrame:ToObjectSpace((gun:FindFirstChild("Muzzle", true) :: Attachment).WorldCFrame)
				muzzle.Parent = p
			end
		end
	end
	local grip = GunView.sample("RightHand", 0).Position -- it turns in your right hand
	local aimed = CFrame.new(-SIGHT.X, -SIGHT.Y, -EYE - SIGHT.Z) * GunView.sample("Gun", 0):Inverse()
	return {
		model = model,
		muzzle = muzzle,
		pose = function(view, m)
			local reload, held = m.reload, CFrame.identity
			if reload then
				reload, held = GunView.take(m.take, reload)
			end
			local frame = GunView.frame(m.since, m.shots, reload)
			local kick = if m.reload then 1 else KICK
			view *= PLACE:Lerp(aimed, m.aim) * CFrame.new(grip) * held * CFrame.new(-grip)
			for _, p in pieces do
				local at = view * GunView.sample(p.track, 0):Lerp(GunView.sample(p.track, frame), kick)
				p.part.CFrame = (if p.own then at * GunView.sample(p.own, 0):Lerp(GunView.sample(p.own, frame), kick) else at) * p.seat
			end
			if drum then
				drum.LocalTransparencyModifier = if GunView.drumHidden(frame) then 1 else 0
			end
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

return GunView
