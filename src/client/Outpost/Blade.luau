--!strict
-- The sword in a soldier's hand while it is the weapon they hold (Arsenal.SWORD, SwordRules; the server decides what it hits: server/Sword).
-- Yours in first person is drawn here with your own arm; every soldier you see gets it in GunHold. Blade.slash() is what the trigger does
-- (GunClient). Held the samurai way (owner, 2026-12-28): both hands on the hilt, upright beside the right shoulder (hasso), and every cut
-- with both. Local attribute Slashing: a cut is going on.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("SwordRules"))
local Posing = require(Shared:WaitForChild("Posing"))
local SwordKit = require(Shared:WaitForChild("SwordKit"))
local ArmorRules = require(Shared.Rules:WaitForChild("ArmorRules"))
local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))
local GunView = require(Shared:WaitForChild("GunView"))
local Arc = require(script.Parent:WaitForChild("Arc"))
local Blink = require(script.Parent:WaitForChild("Blink"))
local Slicer = require(script.Parent:WaitForChild("Slicer"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local ViewArm = require(script.Parent:WaitForChild("ViewArm"))

local Blade = {}
local player = Players.LocalPlayer
local V, FLAT = Vector3.new, Vector3.new(1, 0, 1)
local BLEND, BACK = 0.045, 0.34 -- seconds into a cut from wherever the blade was, and back to rest after it
local CHEST = CFrame.new(0, 0.75, 0) -- from the root
local EYES = CFrame.new(0.4, -0.9, -2.9) -- what your own cuts turn round, from your eyes
local OVER = CFrame.new(0, -0.8, 0) -- lower for the one from above, or your fists fill the picture
local GLOW = CFrame.new(0, -1.45, -1) * CFrame.Angles(math.rad(15), 0, 0) -- and its light: nearer and tilted, or you see it edge-on
local REST = CFrame.new(0.75, -0.05, -1.2) * CFrame.Angles(math.rad(98), 0, math.rad(-6)) -- the blade at rest, from the chest: upright, a little back
local VIEW = CFrame.new(2.55, -1.65, -3.8) * CFrame.Angles(0, 0, math.rad(-11)) * CFrame.Angles(math.rad(91), 0, math.rad(-28)) -- and from your eyes: low on the right, leaning right (owner's example: Kubold's two-handed set)
local RUN = 0.8 -- on the run: the same hold, tucked in at the right side: the hilt this far from the middle of the picture to its edge
local LOWER = CFrame.new(0, 0, 0.9) -- the left hand, below the right one on the hilt
local LEFT = V(-1, 0, 0) -- and where its arm comes from, from the chest
local ELBOWS = { Right = V(5, -6, -2.2), Left = V(0, -6, -3) } -- where yours come from, from your eyes
local BUFFER = 0.3 -- seconds a press waits for its turn

type Swing = { cut: number, at: number, look: Vector3, arc: Arc.Arc, from: CFrame?, char: Instance, bite: boolean? } -- bite: there is something in its way
type Held = { model: Model, light: Color3, drawn: number, last: CFrame?, turn: number, lean: number, foot: number, step: number, moved: number } -- turn to moved: what the body does for it. drawn: when. last: where, from the chest or the eyes
local swings: { [Player]: Swing } = {}
local swords: { [Player]: Held } = {}

local function armed(who: Player): boolean
	return who:GetAttribute("Gun") == "SWORD"
end

local function lightOf(who: Player): Color3
	return ArmorRules.LIST[ArmorRules.shown(who)].light
end

local function heldBy(who: Player): Held
	local had, light = swords[who], lightOf(who)
	if had then
		if had.light == light and had.model.PrimaryPart then
			return had
		end
		had.model:Destroy() -- another suit; or it went with the body it was in
	end
	local h: Held = { model = SwordKit.build(light), light = light, drawn = 0, last = nil, turn = 0, lean = 0, foot = 0, step = 0, moved = 0 };
	(h.model.PrimaryPart :: BasePart).Anchored = true
	swords[who] = h
	return h
end

local function since(s: Swing): number
	local t = os.clock() - s.at
	return if s.bite then Rules.bitten(t) else t
end

-- What the body does for the cut (SwordRules.body), once a frame.
local function follow(who: Player): Held
	local h, s, now = heldBy(who), swings[who], os.clock()
	local dt = math.min(now - h.moved, 0.1)
	h.moved = now
	local t = if s then since(s) else math.huge
	local turn, lean, foot, step = 0, 0, h.foot, 0
	if s and t < Rules.LONG then
		turn, lean, foot = Rules.body(s.cut, t)
		step = 1
	end
	local quick = 1 - math.exp(-(if step > 0 then 34 else 8) * dt) -- into it at once, out of it slowly
	h.turn += (turn - h.turn) * quick
	h.lean += (lean - h.lean) * quick
	h.step += (step - h.step) * (1 - math.exp(-(if step > 0 then 26 else 7) * dt))
	h.foot += (foot - h.foot) * (1 - math.exp(-22 * dt))
	return h
end

-- Puts it where it is now. base: the chest or the eyes. off: from there to the frame the cuts are made in. rest: where it waits, from base.
-- glow: your own, from your eyes: where its light turns round.
local function draw(who: Player, base: CFrame, off: CFrame, rest: CFrame, parent: Instance, glow: CFrame?): CFrame
	local s, h, at = swings[who], heldBy(who), rest
	if s then
		local t = since(s)
		at = off * Rules.hand(s.cut, t, glow ~= nil)
		if t < BLEND and s.from then
			at = s.from:Lerp(at, t / BLEND * (2 - t / BLEND))
		elseif t > Rules.LONG then
			local u = math.clamp((t - Rules.LONG) / BACK, 0, 1)
			at = at:Lerp(rest, u * u * (3 - 2 * u))
		end
		Arc.set(s.arc, base * (glow or off), s.cut, t, 1)
	end
	h.last, h.drawn = at, os.clock();
	(h.model.PrimaryPart :: BasePart).CFrame = base * at
	h.model.Parent = parent
	return base * at
end

local function away(who: Player)
	local s = swings[who]
	if s then
		swings[who] = nil
		Arc.destroy(s.arc)
		if who == player then
			player:SetAttribute("Slashing", nil)
		end
	end
end

local function start(who: Player, cut: number, look: Vector3, bite: boolean?)
	local char = who.Character
	if not char then
		return
	end
	local h = heldBy(who)
	local s: Swing = swings[who] or { cut = cut, at = 0, look = look, arc = Arc.new(h.light), from = nil, char = char }
	swings[who] = s
	s.cut, s.at, s.look, s.bite, s.from = cut, os.clock(), look, bite, if os.clock() - h.drawn < 0.2 then h.last else nil
	local root = char:FindFirstChild("HumanoidRootPart")
	SoundRecipes.play("Slash", if who == player then nil else root, if who == player then 1 else 1.5)
	task.delay(Rules.HIT, function() -- what lies there is each client's own, so each cuts it: the server has only the enemy
		if root and root:IsA("BasePart") and root.Parent then
			Slicer.slash(root.Position, look, cut)
		end
	end)
end

-- The hand that holds it. from: where its arm comes from. bend: how far the knuckles go ahead of the blade instead of the arm.
local function fist(from: Vector3, blade: CFrame, bend: number): CFrame
	local up = -((blade.Position - from).Unit - blade.UpVector * bend).Unit
	return CFrame.fromMatrix(blade.Position - up * 0.2, blade.LookVector:Cross(up).Unit, up) -- a little further, so it closes round the hilt
end

-- Before GunHold poses a soldier: how far the chest turns (radians, plus to the right) and leans for a cut, and how much of the stance is the cut's.
function Blade.body(who: Player): (number, number, number)
	if not armed(who) then
		return 0, 0, 0
	end
	local h = follow(who)
	return h.turn, h.lean, h.step
end

-- After Stride: the step into the cut. Standing it is a lunge; on the run most of the run stays.
function Blade.legs(who: Player, joints: { [string]: any }, speed: number)
	local h = swords[who]
	if not h or not armed(who) or h.step < 0.01 then
		return
	end
	local much = h.step * (if speed > 6 then 0.3 else 0.85)
	for side, sign in { Right = 1, Left = -1 } do
		local f = h.foot * sign -- 1 in front, -1 behind
		local hip, knee = if f > 0 then 42 * f else 26 * f, if f > 0 then -46 * f else 16 * f
		for name, turn in { Hip = hip, Knee = knee, Ankle = -(hip + knee) * (if f > 0 then 1 else 0.7) } do
			local j = joints[side .. name]
			Posing.set(j, j.Transform:Lerp(CFrame.Angles(math.rad(turn), 0, 0), much))
		end
	end
	Posing.set(joints.Root, CFrame.new(0, -0.3 * math.abs(h.foot) * much, 0) * joints.Root.Transform)
end

-- For every soldier with a body you see, each frame, after GunHold has posed it. Returns where the left hand goes: GunHold moves that one, it
-- may have a grenade.
function Blade.pose(who: Player, character: Model): CFrame?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not armed(who) or not (root and root:IsA("BasePart")) then
		return nil
	end
	local s, arm = swings[who], GunRig.getArm(character, "Right")
	local frame = (if s then CFrame.lookAlong(root.Position, s.look) else root.CFrame) * CHEST
	local blade = draw(who, frame, CFrame.new(0, 0, -1.2 * math.max(0, heldBy(who).lean)), REST, character) -- the hands go forward with the chest, or they end up in it
	if arm then
		GunRig.solveArm(arm, fist(frame.Position, blade, 1), frame:VectorToWorldSpace(V(0.6, -1, 0.15)))
	end
	return fist(frame * LEFT, blade * LOWER, 1)
end

-- ===== your own, from your eyes
local place, placeLeft = ViewArm.new("SwordArm", true), ViewArm.new("SwordArmLeft", true, "Left")
local mine: Model? = nil -- in the world while GunClient shows what you hold
local sway = CFrame.identity -- its sway, from the camera
local carried = 0 -- how far into RUN

-- What GunClient shows like any gun. It only says when, and how it sways: the sword is drawn below.
function Blade.view(): GunView.View
	local model = Instance.new("Model")
	mine = model
	return {
		model = model,
		muzzle = Instance.new("Attachment"),
		pose = function(view)
			sway = (Workspace.CurrentCamera :: Camera).CFrame:ToObjectSpace(view)
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

RunService:BindToRenderStep("SwordView", Enum.RenderPriority.Camera.Value + 4, function(dt)
	local now, camera = os.clock(), Workspace.CurrentCamera
	for who, s in swings do
		if since(s) > Rules.LONG + BACK or not s.char.Parent or who.Character ~= s.char or not armed(who) then
			away(who)
		end
	end
	if camera and mine and mine.Parent and armed(player) and not player:GetAttribute("Shoulder") then
		local s, h = swings[player], follow(player)
		if not GuiService.ReducedMotionEnabled then -- your head goes with it: tilted and moved, never turned, so your aim stays (Jolt)
			camera.CFrame *= CFrame.new(-0.35 * h.turn, -0.5 * math.max(0, h.lean), 0) * CFrame.Angles(0, 0, 0.07 * h.turn)
		end
		local running = player:GetAttribute("Pace") == "run"
		carried += ((if running then 1 else 0) - carried) * (1 - math.exp(-(if running then 9 else 15) * dt)) -- like a gun (GunClient)
		local half = math.tan(math.rad(camera.FieldOfView / 2)) * camera.ViewportSize.X / camera.ViewportSize.Y * -VIEW.Z -- studs to the side of the picture, where the hilt is
		local tuck = V(math.max(0, half * RUN - VIEW.X), -0.15, 0) * carried
		local shoulders = camera.CFrame * CFrame.Angles(0, -0.5 * h.turn, 0)
		local blade = draw(player, camera.CFrame, if s and s.cut == 3 then EYES * OVER else EYES, sway * (VIEW + tuck), camera, if s and s.cut == 3 then GLOW * CFrame.new(0, -0.5, -1.6) else GLOW)
		place(fist(shoulders * ELBOWS.Right, blade, 0))
		placeLeft(if player:GetAttribute("Throwing") then nil else fist(shoulders * ELBOWS.Left, blade * LOWER, 0))
	else
		place(nil)
		placeLeft(nil)
	end
	for _, h in swords do -- in a menu, with the knife, in the pod: nobody draws it
		if now - h.drawn > 0.1 then
			h.model.Parent = nil
		end
	end
end)
Players.PlayerRemoving:Connect(function(who)
	away(who)
	if swords[who] then
		swords[who].model:Destroy()
		swords[who] = nil
	end
end)

Net.listen("Cut", function(who: any, cut: any, look: any)
	if typeof(who) == "Instance" and who:IsA("Player") and who ~= player and Rules.CUTS[cut] and typeof(look) == "Vector3" and armed(who) then
		start(who, cut, look)
	end
end)

-- ===== the trigger
local last, lastAt = 0, -math.huge
local queued = false
local state = ReplicatedStorage:WaitForChild("GameState")
function Blade.can(): boolean
	if player:GetAttribute("Aboard") ~= false or state:GetAttribute("Paused") then
		return false
	end
	for _, name in { "Dropping", "Menu", "Mortar", "Placing", "Downed", "Reviving", "Knifing", "Riding", "Throwing" } do
		if player:GetAttribute(name) then
			return false
		end
	end
	return true
end

-- The nearest enemy you could step up to.
function Blade.near(root: BasePart, look: Vector3, far: number): BasePart?
	local best: BasePart?, least = nil, far
	local robots = Workspace:FindFirstChild("ActiveRobots")
	for _, robot in if robots then robots:GetChildren() else {} do
		local body, humanoid = robot:FindFirstChild("HumanoidRootPart"), robot:FindFirstChildOfClass("Humanoid")
		if body and body:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			local to = body.Position - root.Position
			local flat = to * FLAT
			if flat.Magnitude < least and math.abs(to.Y) < Rules.TALL and (flat.Magnitude < 3 or math.deg(look:Angle(flat)) < Rules.WIDE * 0.8) then
				best, least = body, flat.Magnitude
			end
		end
	end
	return best
end

-- held: the trigger is still down from before. Then the next cut comes when it can; a fresh press waits its turn, so a tap is one cut.
function Blade.slash(held: boolean?)
	local char, camera = player.Character, Workspace.CurrentCamera
	local humanoid, root = char and char:FindFirstChildOfClass("Humanoid"), char and char:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root and root:IsA("BasePart") and camera) or not Blade.can() or not armed(player) then
		return
	end
	local now = os.clock()
	local left = if last > 0 then lastAt + Rules.rest(last) - now else 0
	if left > 0 then
		if not held and left < BUFFER and not queued then
			queued = true
			task.delay(left, function()
				queued = false
				Blade.slash()
			end)
		end
		return
	end
	local flat = camera.CFrame.LookVector * FLAT
	local look = if flat.Magnitude > 0.05 then flat.Unit else root.CFrame.LookVector
	local prey = Blade.near(root, look, Rules.LUNGE)
	if prey then
		local to = (prey.Position - root.Position) * FLAT
		if to.Magnitude > 0.5 then
			look = to.Unit
		end
		if to.Magnitude > Rules.CLOSE + 0.5 then
			Blink.go(root, Blink.path(humanoid, root, look, to.Magnitude - Rules.CLOSE), Rules.HIT, look * 12)
		end
	end
	last = Rules.next(last, now - lastAt)
	lastAt = now
	start(player, last, look, prey ~= nil or Slicer.near(root.Position, look))
	player:SetAttribute("Slashing", true)
	Net.fire("Slash", look)
end

return Blade
