--!strict
-- The film's operator. While it holds the camera, player input cannot reach it: Scriptable, written after Roblox's own
-- camera step. Shots say where, which lens and what feel. It adds the hand: a drift that is strongest just after a cut
-- and settles, rumble only where the shot asks for it, and knocks that add up and die away.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local CineCamera = {}
export type Frame = {
	id: string, -- a new id is a cut
	pos: Vector3,
	look: Vector3,
	basis: CFrame?, -- the shot's own axes, instead of look
	mm: number, -- full-frame lens
	hand: number, -- drift, degrees
	rough: boolean?, -- shaking hardware, not a hand: it stays while the shot lasts
	lag: number?, -- above 0: the aim trails a moving subject
	focus: Vector3, -- where the engine lights and streams
}
export type Rig = { apply: (frame: Frame, now: number, dt: number) -> CFrame, kick: (amp: number, seconds: number, now: number) -> (), release: (facing: Vector3) -> () }

local SETTLE = 0.7 -- seconds for the drift after a cut to fall to a third
local REST = 0.18 -- what is left of it: a held camera, not a tripod

function CineCamera.take(): Rig
	local camera = Workspace.CurrentCamera :: Camera
	local fov = camera.FieldOfView
	local calm = GuiService.ReducedMotionEnabled
	local shot, since, aim = "", 0, Vector3.zero
	local kicks: { { number } } = {}
	camera.CameraType = Enum.CameraType.Scriptable
	local rig = {} :: Rig
	-- amp: studs of travel at its worst
	function rig.kick(amp, seconds, now)
		table.insert(kicks, { now, if calm then amp * 0.35 else amp, seconds })
	end
	function rig.apply(f, now, dt)
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable -- a respawn mid-film hands it back to the character
		end
		if f.id ~= shot then
			shot, since, aim = f.id, now, f.look
		elseif f.lag and f.lag > 0 then
			aim = aim:Lerp(f.look, 1 - math.exp(-f.lag * dt))
		else
			aim = f.look
		end
		local cf = if f.basis then CFrame.new(f.pos) * f.basis else CFrame.lookAt(f.pos, aim)
		local hz = if f.rough then 9 else 1.2
		local k = math.rad(f.hand) * (if calm then 0.2 else 1) * (if f.rough then 1 else REST + (1 - REST) * math.exp(-(now - since) / SETTLE * 1.1))
		cf *= CFrame.Angles(math.noise(now * hz, 1.7) * k, math.noise(now * hz, 5.3) * k, math.noise(now * hz * 0.7, 9.1) * k * 0.4)
		local push = 0
		for i = #kicks, 1, -1 do
			local u = (now - kicks[i][1]) / kicks[i][3]
			if u >= 1 then
				table.remove(kicks, i)
			else
				push += kicks[i][2] * (1 - math.max(u, 0)) ^ 2
			end
		end
		if push > 0 then
			cf *= CFrame.new(math.noise(now * 25, 1) * push, math.noise(now * 25, 2) * push, 0) * CFrame.Angles(0, 0, math.noise(now * 18, 3) * push * 0.03)
		end
		camera.CFrame = cf
		camera.Focus = CFrame.new(f.focus)
		camera.FieldOfView = 2 * math.deg(math.atan(12 / f.mm)) -- lens to vertical field of view
		return cf
	end
	-- Back to the player's own eyes, looking the way the soldier was facing.
	function rig.release(facing)
		local char = (Players.LocalPlayer :: Player).Character
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		local head = char and char:FindFirstChild("Head")
		camera.FieldOfView = fov
		camera.CameraType = Enum.CameraType.Custom
		if humanoid then
			camera.CameraSubject = humanoid
		end
		if head and head:IsA("BasePart") then
			camera.CFrame = CFrame.lookAt(head.Position, head.Position + facing)
		end
	end
	return rig
end

return CineCamera
