-- OutpostSound — ambience/music, and the plasma bolt visual for every shot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local GunneryConfig = require(ReplicatedStorage:WaitForChild("GunneryConfig"))
local MusicRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("MusicRules"))
local Arsenal = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local GameAudio = require(ReplicatedStorage:WaitForChild("GameAudio"))
local Domes = require(ReplicatedStorage.Shared:WaitForChild("Domes"))
local Shots = require(ReplicatedStorage.Shared:WaitForChild("Shots"))
local impact = require(script.Parent:WaitForChild("Outpost"):WaitForChild("Impact"))
local SoundRecipes = require(script.Parent.Outpost:WaitForChild("SoundRecipes"))
local jolt = require(script.Parent.Outpost:WaitForChild("Jolt"))
local GunSound = require(script.Parent.Outpost:WaitForChild("GunSound"))
local Shield = require(script.Parent:WaitForChild("Outpost"):WaitForChild("Shield"))
local clips = ReplicatedStorage:WaitForChild("AgentAudio")
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local tracer = remotes:WaitForChild("TracerShot")
local ambience = clips:FindFirstChild("OutpostAmbience")
if ambience then
    ambience.Looped = true
    local beach = GameAudio.play(ambience, {bus = "Environmental", volume = 0})
    if beach then
        local function mix()
            local outside = player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping") and not player:GetAttribute("Riding")
            game:GetService("TweenService"):Create(beach, TweenInfo.new(0.85), {Volume = if outside then ambience.Volume * 0.72 else 0}):Play()
        end
        for _, key in {"Aboard", "Dropping", "Riding"} do player:GetAttributeChangedSignal(key):Connect(mix) end
        mix()
    end
end

-- The score: a piece for the ship, and four that build on the planet with the threat (MusicRules). GameAudio crossfades them.
local state = ReplicatedStorage:WaitForChild("GameState")
local tracks = {}
for mood, track in MusicRules.TRACKS do
    local s = Instance.new("Sound")
    s.Name, s.SoundId, s.Volume = "Music_" .. mood, "rbxassetid://" .. track.id, track.volume
    s:SetAttribute("StartMs", track.from * 1000)
    s:SetAttribute("Kind", "music")
    tracks[mood] = s
end
local playing
local function score()
    local mood = MusicRules.mood(player:GetAttribute("Aboard") == true, player:GetAttribute("Dropping") == true, state:GetAttribute("Phase") or "Ship", state:GetAttribute("Threat") or 1, player:GetAttribute("Riding") == true, player:GetAttribute("InHall") == true)
    if mood ~= playing then
        playing = mood
        GameAudio.music(mood and tracks[mood], {fade = MusicRules.FADE})
    end
end
for _, key in {"Aboard", "Dropping", "Riding", "InHall"} do player:GetAttributeChangedSignal(key):Connect(score) end
for _, key in {"Phase", "Threat"} do state:GetAttributeChangedSignal(key):Connect(score) end
score()
local function musicOn() GameAudio.setEnabled("music", player:GetAttribute("LookMusic") ~= false) end
player:GetAttributeChangedSignal("LookMusic"):Connect(musicOn)
musicOn()

-- Plasma bolt: the server sends the shot's true ballistic data (origin =
-- shooter's head, initial velocity, gravity) and runs the authoritative hit
-- check itself; each client flies its own glowing bolt along the same arc and
-- stops it with a local raycast. Visually the bolt leaves the shooter's own gun
-- muzzle and is re-aimed at a point BOLT_CONVERGE_DISTANCE down the true
-- trajectory, so it converges onto the crosshair line instead of flying
-- parallel to it.
local LASER_COLOR = GunneryConfig.PlasmaColor
local LASER_CORE_COLOR = GunneryConfig.PlasmaCoreColor
local ENEMY_COLOR, ENEMY_CORE_COLOR = Color3.fromRGB(255, 40, 24), Color3.fromRGB(255, 84, 56)
local BOLT_CONVERGE_DISTANCE = 220
local TOOL_NAME = "PlasmaMG"
local CLOSE = 11 -- studs: an enemy bolt that passes this near your head is heard

local function gunMuzzle(shooter: Player?, character: Model?): Attachment?
    -- your own gun is drawn on the camera (GunView), not on your body, unless you look over your shoulder
    local tool = if shooter == Players.LocalPlayer and not player:GetAttribute("Shoulder") then workspace.CurrentCamera else character and character:FindFirstChild(TOOL_NAME)
    local muzzle = tool and tool:FindFirstChild("Muzzle", true)
    if muzzle and muzzle:IsA("Attachment") then return muzzle end
    return nil
end


-- heavy: a launcher's round, a slow ball of plasma. enemy: 1 a trooper's, 2 a gunship's
local function fireBolt(origin: Vector3, velocity: Vector3, gravity: number, ignore: Instance?, enemy: number?, heavy: boolean?)
    local color, core = if enemy then ENEMY_COLOR else LASER_COLOR, if enemy then ENEMY_CORE_COLOR else LASER_CORE_COLOR
    local bolt = Instance.new("Part")
    bolt.Name = "LaserBolt"
    bolt.Anchored = true
    bolt.CanCollide = false
    bolt.CanQuery = false
    bolt.CastShadow = false
    bolt.Material = Enum.Material.Neon
    bolt.Color = core
    bolt.Size = if heavy then Vector3.new(0.95, 0.95, 1.3) elseif enemy == 2 then Vector3.new(0.75, 0.75, 7) elseif enemy then Vector3.new(0.36, 0.36, 3.2) else Vector3.new(0.26, 0.26, 1.6)
    bolt.CFrame = CFrame.new(origin, origin + velocity)
    bolt:SetAttribute("NoMotionBlur", true) -- it has a trail
    if enemy then -- pointed at both ends: close to your eye a box shows its corners
        local shape = Instance.new("SpecialMesh")
        shape.MeshType, shape.Parent = Enum.MeshType.Sphere, bolt
    end
    bolt.Parent = workspace

    local light = Instance.new("PointLight")
    light.Color = color
    light.Range = if heavy then 22 elseif enemy == 2 then 20 elseif enemy then 14 else 10
    light.Brightness = if enemy == 2 then 2.4 elseif enemy then 1.6 else 3 -- theirs end in your face
    light.Parent = bolt

    local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, 0, 0.7); a0.Parent = bolt
    local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, 0, -0.7); a1.Parent = bolt
    local trail = Instance.new("Trail")
    trail.Attachment0 = a0
    trail.Attachment1 = a1
    trail.Color = ColorSequence.new(core, color)
    trail.LightEmission = 1
    trail.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1)})
    trail.Lifetime = if heavy then 0.5 elseif enemy == 2 then 0.3 elseif enemy then 0.2 else 0.18
    if enemy then -- a burning streak behind it, from every side
        local wide = if enemy == 2 then 0.6 else 0.24
        trail.FaceCamera, trail.WidthScale = true, NumberSequence.new(1, 0)
        a0.Position, a1.Position = Vector3.new(0, wide, 0), Vector3.new(0, -wide, 0)
    end
    if heavy then trail.FaceCamera, trail.WidthScale = true, NumberSequence.new(1, 0) a0.Position, a1.Position = Vector3.new(0, 0.42, 0.4), Vector3.new(0, -0.42, 0.4) end
    trail.Parent = bolt

    local params = Shots.params(if ignore then {ignore, bolt} else {bolt})
    local pos = origin
    local vel = velocity
    local elapsed = 0
    local heard = not enemy
    local conn
    conn = RunService.Heartbeat:Connect(function(dt)
        elapsed += dt
        local nextVel = vel - Vector3.new(0, gravity * dt, 0)
        local nextPos = pos + vel * dt
        local result = workspace:Raycast(pos, nextPos - pos, params)
        local stopPos = result and result.Position or nextPos
        local shieldAt, generator
        if enemy then shieldAt, generator = Domes.stop(pos, stopPos) end -- as on the server (EnemyFire)
        if shieldAt and generator then
            stopPos = shieldAt
            Shield.flash(shieldAt, Domes.middle(generator))
        end
        if not heard then
            local eye = workspace.CurrentCamera.CFrame.Position
            local way = stopPos - pos
            local along = (eye - pos):Dot(way) / math.max(way:Dot(way), 1e-6)
            if along >= 0 and along < 1 and (pos + way * along - eye).Magnitude < CLOSE then -- along 1: it stopped in you, that has its own
                heard = true
                SoundRecipes.play("NearMiss", pos + way * along, if enemy == 2 then 1.5 else 1)
                jolt(if enemy == 2 then 0.4 else 0.2, eye) -- you feel it go by
            end
        end
        if (stopPos - pos).Magnitude > 0.05 then
            bolt.CFrame = CFrame.new(pos, stopPos)
        end
        bolt.Position = stopPos
        pos, vel = stopPos, nextVel
        if result or shieldAt or elapsed > 3 or pos.Y < -200 then
            conn:Disconnect()
            if result and not heavy then -- the server says where a heavy one bursts (Blast)
                bolt.Transparency, light.Enabled = 1, false
                impact(result, color, enemy)
            end
            task.delay(0.1, function()
                if bolt.Parent then bolt:Destroy() end
            end)
        end
    end)
end

tracer.OnClientEvent:Connect(function(shooter, origin, velocity, gravity, id)
    if typeof(origin) ~= "Vector3" or typeof(velocity) ~= "Vector3" then return end
    local isPlayer = typeof(shooter) == "Instance" and shooter:IsA("Player")
    local body = if isPlayer then shooter.Character else shooter -- a turret's shot comes from the turret's Model, and starts at its muzzle already
    local from = if not isPlayer and body ~= nil and body.Parent ~= nil then body.Parent.Name else nil
    local enemy = if from == "EnemyAir" then 2 elseif from == "ActiveRobots" then 1 else nil
    local ours = not isPlayer and body ~= nil and body.Parent ~= nil and body.Parent.Name == "FriendlyAir" -- a Guardian
    local muzzle = if isPlayer then gunMuzzle(shooter, body) elseif enemy or ours then body:FindFirstChild("Muzzle", true) else nil
    local gun = if type(id) == "string" then Arsenal.GUNS[id] else nil
    if shooter ~= player then GunSound.theirs(gun, enemy ~= nil, (muzzle and muzzle.Parent) or (body and body.PrimaryPart) or nil, enemy == 2) end -- your own: GunClient
    if enemy == 2 and muzzle then SoundRecipes.play("ShipGun", muzzle.WorldPosition) end
    if muzzle and velocity.Magnitude > 0 then
        local from = muzzle.WorldPosition
        local target = origin + velocity.Unit * BOLT_CONVERGE_DISTANCE
        velocity = (target - from).Unit * velocity.Magnitude
        origin = from
    end
    fireBolt(origin, velocity, typeof(gravity) == "number" and gravity or 36, if enemy then body.Parent else body, enemy, gun ~= nil and gun.blast ~= nil)
end)
