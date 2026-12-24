local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer
local H = require(ReplicatedStorage:WaitForChild("UIHelpers"))
local state = ReplicatedStorage:WaitForChild("GameState")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local damageRemote = remotes:WaitForChild("UpgradeDamage")
local fireRateRemote = remotes:WaitForChild("UpgradeFireRate")
local noticeRemote = remotes:WaitForChild("UINotice")
local pointsRemote = remotes:WaitForChild("PointsGained")
local deployRemote = remotes:WaitForChild("Deploy")
local portalRemote = remotes:WaitForChild("CallPortal")
local pauseRemote = remotes:WaitForChild("SetPaused")
local resultRemote = remotes:WaitForChild("RunResult")
local Progression = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Progression"))
local Marker = require(ReplicatedStorage.Shared:WaitForChild("Rules"):WaitForChild("Marker"))
local TurretRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("TurretRules"))
local RunRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("RunRules"))
local PORTAL_HOLD = RunRules.PORTAL_HOLD
local hitRemote = remotes:WaitForChild("HitConfirmed")
local enemyRemote = remotes:WaitForChild("EnemyDamaged")
local ammoRemote = remotes:WaitForChild("UpgradeAmmo")
local reloadRemote = remotes:WaitForChild("UpgradeReloadSpeed")
local function togglePause()
    pauseRemote:FireServer(state:GetAttribute("Paused") ~= true)
end
local function section(name, fn)
    local ok, err = xpcall(fn, debug.traceback)
    if not ok then warn("UI section " .. name .. ": " .. err) end
end

-- The Tideline look: plates of dark glass that fade away from the edge of the screen, one lit spine, bars cut in segments.
-- Cyan is ours, amber is something to press or watch out for, red is only damage and the enemy.
local C = {
    Surface = Color3.fromRGB(15, 27, 43), SurfaceRaised = Color3.fromRGB(27, 43, 61),
    SurfaceSunken = Color3.fromRGB(8, 17, 29), Text = Color3.fromRGB(239, 245, 249),
    TextMuted = Color3.fromRGB(172, 195, 210), Accent = Color3.fromRGB(255, 185, 72),
    AccentStrong = Color3.fromRGB(224, 144, 45), OnAccent = Color3.fromRGB(30, 21, 12),
    Secondary = Color3.fromRGB(43, 61, 80), Positive = Color3.fromRGB(154, 222, 191),
    Danger = Color3.fromRGB(255, 103, 91), Highlight = Color3.fromRGB(255, 211, 105),
    Friendly = Color3.fromRGB(70, 225, 255), Heat = Color3.fromRGB(255, 160, 60), Off = Color3.fromRGB(60, 78, 94),
    Edge = Color3.fromRGB(102, 146, 174), Shadow = Color3.fromRGB(4, 10, 18),
}
C.FontDisplay = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
C.FontBody = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Regular)
C.Radius = UDim.new(0, 3)
C.Pad = UDim.new(0, 12)
C.PadSm = UDim.new(0, 8)
local sheet = H.sheet("OutpostStyle", C)
local function round(rule)
    H.rule(rule, "::UICorner", {CornerRadius = "$Radius"})
end
local function edge(rule, color, thickness)
    H.rule(rule, "::UIStroke", {Color = color, Thickness = thickness or 1, Transparency = 0.2, BorderStrokePosition = Enum.BorderStrokePosition.Inner})
end
local function glow(rule, color)
    H.rule(rule, "::UIShadow", {Color = color, Transparency = 0.55, BlurRadius = UDim.new(0, 12), Offset = UDim2.new(), Spread = UDim2.fromOffset(1, 1)})
end
local function surface(selector)
    local r = H.rule(sheet, selector, {BackgroundColor3 = "$Surface", BackgroundTransparency = 0.08, BorderSizePixel = 0})
    round(r)
    edge(r, "$Edge", 1)
    H.pad(r, "$PadSm")
    return r
end
-- the HUD's own pieces
local plate = H.rule(sheet, ".Plate", {BackgroundColor3 = "$SurfaceSunken", BackgroundTransparency = 0.66, BorderSizePixel = 0}) -- light on the visor, not a panel
round(plate)
H.rule(plate, "::UIStroke", {Color = "$Edge", Thickness = 1, Transparency = 0.86, BorderStrokePosition = Enum.BorderStrokePosition.Inner})
local function fade(selector, rotation) -- solid at the spine, glass at the far side
    H.rule(sheet, selector .. "::UIGradient", {Rotation = rotation, Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.55, 0.1), NumberSequenceKeypoint.new(1, 0.6)})})
end
fade(".SpineLeft", 0)
fade(".SpineRight", 180)
H.rule(sheet, ".Lit", {BackgroundColor3 = "$Friendly", BackgroundTransparency = 0.2, BorderSizePixel = 0})
H.rule(sheet, ".Crystal", {BackgroundColor3 = "$Friendly", BackgroundTransparency = 0, BorderSizePixel = 0})
H.rule(sheet, ".Groove", {BackgroundColor3 = "$Off", BackgroundTransparency = 0.5, BorderSizePixel = 0})
local portrait = H.rule(sheet, ".Portrait", {BackgroundColor3 = "$SurfaceRaised", BackgroundTransparency = 0.2, BorderSizePixel = 0})
round(portrait)
H.rule(sheet, ".Strong", {BackgroundTransparency = 1, TextColor3 = "$Text", FontFace = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Bold), TextSize = 17})
H.rule(sheet, ".Caption", {BackgroundTransparency = 1, TextStrokeTransparency = 0.75, TextColor3 = "$TextMuted", FontFace = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.SemiBold), TextSize = 14})
H.rule(sheet, ".Number", {BackgroundTransparency = 1, TextStrokeTransparency = 0.7, TextColor3 = "$Text", FontFace = "$FontDisplay", TextSize = 18})
H.rule(sheet, ".Big", {BackgroundTransparency = 1, TextStrokeTransparency = 0.7, TextColor3 = "$Highlight", FontFace = "$FontDisplay", TextSize = 30})
H.rule(sheet, ".Layout", {BackgroundTransparency = 1, BorderSizePixel = 0})
local rootRule = H.rule(sheet, ".HudRoot", {BackgroundTransparency = 1, BorderSizePixel = 0})
H.pad(rootRule, "$Pad")
surface(".Panel")
surface(".Card")
H.rule(sheet, ".HealthFill", {BackgroundColor3 = "$Danger", BackgroundTransparency = 0, BorderSizePixel = 0})
local rword = H.rule(sheet, ".Word", {BackgroundTransparency = 1, TextColor3 = "$Text", FontFace = "$FontBody", TextSize = 16})
local rmuted = H.rule(sheet, ".Muted", {BackgroundTransparency = 1, TextColor3 = "$TextMuted", FontFace = "$FontBody", TextSize = 16})
local rtitle = H.rule(sheet, ".Title", {BackgroundTransparency = 1, TextColor3 = "$Text", FontFace = "$FontDisplay", TextSize = 22})
local rvalue = H.rule(sheet, ".Value", {BackgroundTransparency = 1, TextColor3 = "$Text", FontFace = "$FontDisplay", TextSize = 20})
H.rule(rvalue, "::UIShadow", {Mode = Enum.ApplyShadowMode.Text, Color = "$Edge", Transparency = 0.4, BlurRadius = UDim.new(0, 6), Offset = UDim2.new()})
H.rule(sheet, ".Gold", {BackgroundTransparency = 1, TextColor3 = "$Highlight", FontFace = "$FontDisplay", TextSize = 20})
H.rule(sheet, ".Icon", {BackgroundTransparency = 1, TextColor3 = "$Text", TextSize = 20})
local hint = H.rule(sheet, ".Hint", {BackgroundColor3 = "$SurfaceSunken", BackgroundTransparency = 0, TextColor3 = "$TextMuted", FontFace = "$FontBody", TextSize = 14, BorderSizePixel = 0})
round(hint)
H.pad(hint, UDim.new(0, 4))
local function buttonStyle(tag, background, text)
    local r = H.rule(sheet, tag, {BackgroundColor3 = background, BackgroundTransparency = 0, BorderSizePixel = 0, AutoButtonColor = false})
    round(r)
    edge(r, "$Edge", 1)
    glow(r, background)
    H.pad(r, "$Pad")
    H.rule(r, "::UIGradient", {Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 200, 215))})
    H.rule(r, "> .Word", {TextColor3 = text, FontFace = "$FontBody", TextSize = 16}, 2)
    H.rule(r, "> .Icon", {TextColor3 = text}, 2)
    H.rule(r, "> .Hint", {TextColor3 = text, BackgroundColor3 = "$SurfaceRaised", BackgroundTransparency = 0.2}, 2)
    H.rule(r, ":Hover", {BackgroundColor3 = "$Accent"}, 2)
    H.rule(r, ":Press", {BackgroundColor3 = "$AccentStrong"}, 2)
    return r
end
buttonStyle(".Button", "$Secondary", "$Text")
buttonStyle(".QuietButton", "$Secondary", "$Text")
-- buttons that share the view with the fight
local glass = buttonStyle(".GlassButton", "$SurfaceSunken", "$Text")
H.rule(glass, "::UIStroke", {Transparency = 0.6}, 3)
H.rule(glass, "::UIShadow", {Transparency = 1}, 3)
H.rule(sheet, ".GlassButton", {BackgroundTransparency = 0.3}, 3)
H.rule(sheet, ".GlassButton:Hover", {BackgroundColor3 = "$Secondary", BackgroundTransparency = 0.3}, 4)
local primary = buttonStyle(".PrimaryButton", "$Accent", "$OnAccent")
H.rule(primary, "> .Hint", {TextColor3 = "$OnAccent", BackgroundColor3 = "$AccentStrong", BackgroundTransparency = 0}, 3)
H.rule(sheet, ".Scrim", {BackgroundColor3 = "$Shadow", BackgroundTransparency = 0.25, BorderSizePixel = 0, TextTransparency = 1})
local scrollRule = H.rule(sheet, ".Scroll", {BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarImageColor3 = "$Edge", ScrollBarThickness = 4})
H.pad(scrollRule, "$PadSm")

local updateHud, showNotice, toggleUpgrades, actionButton
local hudRoot, salvageValue, threatValue, phaseLabel
local resultDialog
local function num(attribute, fallback)
    local value = state:GetAttribute(attribute)
    if type(value) ~= "number" then return fallback end
    return value
end
-- Per-player values (upgrade levels/costs) are attributes on the player.
local function pnum(attribute, fallback)
    local value = player:GetAttribute(attribute)
    if type(value) ~= "number" then return fallback end
    return value
end
local function phase()
    local value = state:GetAttribute("Phase")
    return type(value) == "string" and value or "Ship"
end
-- Drawn to suit the size of the screen (Marker.scale).
local function compact(plate)
    local scale = H.new("UIScale", "Compact", plate)
    local camera = workspace.CurrentCamera
    local function fit()
        local size = camera.ViewportSize
        local scaleFactor = Marker.scale(size)
        if plate.Name == "Mission" then
            scaleFactor = math.min(scaleFactor, math.max(0.58, (size.X-312)/384))
        end
        scale.Scale = scaleFactor
    end
    camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
    fit()
end
-- The lit edge of a plate, on the side nearest the edge of the screen.
local function spine(plate, right)
    plate:AddTag(if right then "SpineRight" else "SpineLeft")
    H.new("Frame", "Spine", plate, "Lit", {AnchorPoint = Vector2.new(if right then 1 else 0, 0), Position = UDim2.fromScale(if right then 1 else 0, 0), Size = UDim2.new(0, 3, 1, 0)})
end
-- A bar cut into n pieces. Returns set(0 to 1, color).
local function segments(parent, name, n, props)
    local bar = H.new("Frame", name, parent, "Layout", props)
    local pieces = {}
    for i = 1, n do
        pieces[i] = H.new("Frame", "Piece" .. i, bar, "Groove", {Position = UDim2.new((i - 1) / n, 0, 0, 0), Size = UDim2.new(1 / n, -2, 1, 0)})
    end
    return function(value, color)
        for i, piece in pieces do
            local lit = math.clamp(value * n - i + 1, 0, 1) -- the last lit piece is as bright as it is full
            piece.BackgroundColor3 = C.Off:Lerp(color, if lit > 0 then 0.35 + 0.65 * lit else 0)
            piece.BackgroundTransparency = if lit > 0 then 0.01 else 0.5 -- 0 is the default, which the style sheet would win over
        end
    end
end
local function aboard() return player:GetAttribute("Aboard") ~= false end
local function clock(seconds) return string.format("%d:%02d", seconds // 60, seconds % 60) end

section("Battle HUD", function()
    H.setCore(Enum.CoreGuiType.Backpack, false) -- one gun, always in hand: Roblox's slot only covered Deploy
    local gui = H.screen("OutpostHUD", 5, Enum.ScreenInsets.DeviceSafeInsets, sheet)
    hudRoot = H.new("Frame", "Root", gui, "Layout", {Size = UDim2.fromScale(1, 1)})
    H.consoleScale(hudRoot)

    -- What is drawn on the visor floats a little behind your head (Outpost/Visor moves it); the buttons don't.
    local float = H.new("Frame", "Float", hudRoot, "Layout", {Size = UDim2.fromScale(1, 1)})

    -- ===== the soldier, aboard only: who you are, health, and the way to the next level =====
    local me = H.new("Frame", "Soldier", float, "Plate", {Position = UDim2.fromOffset(16, 62), Size = UDim2.fromOffset(262, 70)})
    compact(me)
    spine(me)
    me.Rotation = 0
    local face = H.new("ImageLabel", "Face", me, "Portrait", {Size = UDim2.fromOffset(54, 54), Position = UDim2.fromOffset(10, 8), Image = "rbxthumb://type=AvatarHeadShot&id=" .. math.max(1, player.UserId) .. "&w=150&h=150"})
    face.ScaleType = Enum.ScaleType.Crop
    local name = H.label(me, "Name", player.DisplayName, {tag = "Strong"})
    name.AutomaticSize, name.Size, name.Position, name.TextTruncate = Enum.AutomaticSize.None, UDim2.fromOffset(126, 20), UDim2.fromOffset(74, 7), Enum.TextTruncate.AtEnd
    local level = H.label(me, "Level", "LV 1", {tag = "Caption"})
    level.AnchorPoint, level.Position = Vector2.new(1, 0), UDim2.new(1, -10, 0, 9)
    local xpTrack = H.new("Frame", "XP", me, "Groove", {Position = UDim2.fromOffset(74, 40), Size = UDim2.fromOffset(178, 4)})
    local xpFill = H.new("Frame", "Fill", xpTrack, "Lit", {Size = UDim2.fromScale(0, 1)})

    -- A dark brow keeps the two independent suit readings legible against sky and surf.
    local mission = H.new("Frame", "Mission", float, "Layout", {AnchorPoint = Vector2.new(0.5,0), Position = UDim2.new(0.5,0,0,10), Size = UDim2.fromOffset(384,84)})
    compact(mission)
    local function glass(parent, id, x, y, w, h, color, transparency)
        local f = Instance.new("Frame")
        f.Name, f.Position, f.Size = id, UDim2.fromOffset(x,y), UDim2.fromOffset(w,h)
        f.BorderSizePixel, f.BackgroundColor3, f.BackgroundTransparency = 0, color, transparency or 0
        f.Parent = parent
        return f
    end
    local ink, ice, mint = Color3.fromRGB(5,18,30), Color3.fromRGB(96,215,255), Color3.fromRGB(129,242,184)
    local vitals = glass(mission,"Vitals",0,0,384,54,ink,0.13)
    local radius = Instance.new("UICorner")
    radius.CornerRadius, radius.Parent = UDim.new(0,9), vitals
    glass(vitals,"Brow",19,0,346,1,ice,0.24)
    for _,side in {-1,1} do
        local wing = glass(vitals,"Wing",if side < 0 then -4 else 385,4,3,45,ice,0.16)
        wing.Rotation = side * 12
    end
    local function gauge(id, y, tint, divisions)
        local title = H.label(vitals,id.."Label",string.upper(id),{tag="Strong"})
        title.Position, title.TextColor3, title.TextSize = UDim2.fromOffset(12,y-6), tint, 15
        local number = H.label(vitals,id.."Value","–",{tag="Number"})
        number.TextSize = 20
        number.AnchorPoint, number.Position = Vector2.new(1,0.5), UDim2.fromOffset(372,y+5)
        local track = glass(vitals,id.."Track",79,y,240,11,Color3.fromRGB(41,63,78))
        local bar = glass(track,"Fill",0,0,240,11,tint)
        glass(bar,"Edge",0,0,0,2,Color3.new(1,1,1),0.47).Size = UDim2.new(1,0,0,2)
        for i=1,divisions-1 do
            glass(track,"Break",i*240/divisions-1,0,2,11,ink,0.12)
        end
        return function(value, maximum)
            local fraction = math.clamp(value/math.max(1, maximum),0,1)
            local color = if id=="Health" and fraction<=0.35 then C.Danger elseif id=="Armor" and value<=0 then C.Heat else tint
            bar.Size, bar.BackgroundColor3 = UDim2.fromScale(fraction,1), color
            number.Text, number.TextColor3, title.TextColor3 = tostring(math.ceil(value)), color, color
        end
    end
    local armor = gauge("Armor",10,ice,5)
    local health = gauge("Health",33,mint,10)
    local stripBack = glass(mission,"Readout",12,54,360,27,ink,0.23)
    radius:Clone().Parent = stripBack
    local line = H.new("Frame", "Line", mission, "Layout", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 55), AutomaticSize = Enum.AutomaticSize.XY})
    H.list(line, true, 14)
    threatValue = H.label(line, "Threat", "THREAT 1", {tag = "Caption", order = 1})
    local time = H.label(line, "Clock", "0:00", {tag = "Strong", order = 2})
    phaseLabel = H.label(line, "Portal", "", {tag = "Caption", order = 3})
    threatValue.TextSize, phaseLabel.TextSize = 15,15
    threatValue.TextColor3, phaseLabel.TextColor3 = C.Highlight, C.Text
    local threat = segments(mission, "ThreatBar", 10, {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 79), Size = UDim2.fromOffset(180, 3)})

    -- ===== what you stand to lose (down there) or own (aboard), top right =====
    local loot = H.new("Frame", "Haul", float, "Plate", {Rotation = 0, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 62), Size = UDim2.fromOffset(206, 70)})
    compact(loot)
    H.new("Frame", "Spine", loot, "Lit", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.new(0, 2, 0.8, 0)})
    local lootTitle = H.label(loot, "Title", "HAUL AT RISK", {tag = "Caption"})
    loot.BackgroundTransparency = 0.27
    lootTitle.Position = UDim2.fromOffset(12, 8)
    local streak = H.label(loot, "Streak", "x1.0", {tag = "Caption"})
    streak.AnchorPoint, streak.Position = Vector2.new(1, 0), UDim2.new(1, -14, 0, 8)
    salvageValue = H.label(loot, "Points", "0", {tag = "Big"})
    salvageValue.Position = UDim2.fromOffset(12, 27)
    local xenite = H.new("Frame", "Xenite", loot, "Layout", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 33), Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X})
    H.list(xenite, true, 6)
    local holder = H.new("Frame", "Holder", xenite, "Layout", {Size = UDim2.fromOffset(14, 14), LayoutOrder = 1})
    H.new("Frame", "Crystal", holder, "Crystal", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), Rotation = 45})
    local xeniteValue = H.label(xenite, "Value", "0", {tag = "Number", order = 2})

    -- ===== buttons =====
    local strip = H.topBar(sheet, nil, {displayOrder = 6})
    local pauseButton = H.button(strip.row, "Pause", {text = "Pause", icon = "pause-large", tag = "GlassButton", height = 44, key = Enum.KeyCode.P, gamepad = Enum.KeyCode.DPadDown, onPress = togglePause})
    pauseButton.LayoutOrder = 51
    local upgradeButton = H.button(hudRoot, "OpenUpgrades", {text = "Upgrades", icon = "gear", tag = "GlassButton", height = 44, key = Enum.KeyCode.M, gamepad = Enum.KeyCode.DPadUp, onPress = function() if toggleUpgrades then toggleUpgrades() end end})
    upgradeButton.AnchorPoint, upgradeButton.Position = Vector2.new(1, 0), UDim2.new(1, -16, 0, 142)
    compact(upgradeButton)
    -- Phones only: aboard, under Upgrades. In a mission it is in the pause menu.
    local moveButton = H.button(hudRoot, "MoveButtons", {text = "Move buttons", tag = "GlassButton", height = 44, onPress = function() player:SetAttribute("EditingTouch", true) end})
    moveButton.AnchorPoint, moveButton.Position = Vector2.new(1, 0), UDim2.new(1, -16, 0, 194)
    compact(moveButton)
    -- One big button: Deploy aboard the ship, Call portal on the planet.
    local button, _, actionWord = H.button(hudRoot, "Action", {text = "DEPLOY", icon = "play-large", tag = "PrimaryButton", height = 52, key = Enum.KeyCode.N, onPress = function() (if aboard() then deployRemote else portalRemote):FireServer() end})
    actionButton = button
    compact(button)

    H.setCore(Enum.CoreGuiType.Health, false)
    local function updateArmor()
        armor(pnum("SuitArmor",0), RunRules.SUIT_ARMOR)
    end
    player:GetAttributeChangedSignal("SuitArmor"):Connect(updateArmor)
    updateArmor()
    local liveConnections = {}
    local function character(char)
        local h = char:WaitForChild("Humanoid",10)
        if not h or player.Character ~= char then return end
        for _,link in liveConnections do link:Disconnect() end
        local function refresh()
            health(math.max(0,h.Health),h.MaxHealth)
        end
        liveConnections = {h.HealthChanged:Connect(refresh),h:GetPropertyChangedSignal("MaxHealth"):Connect(refresh)}
        refresh()
    end
    player.CharacterAdded:Connect(character)
    if player.Character then task.spawn(character,player.Character) end

    updateHud = function()
        local up, now = aboard(), phase()
        local dropping = player:GetAttribute("Dropping") == true
        local paused = state:GetAttribute("Paused") == true
        local wait = math.max(0, num("PortalWait", 0))
        local rank = pnum("Level", 1)
        level.Text = "LV " .. rank
        xpFill.Size = UDim2.fromScale(math.clamp(pnum("XP", 0) / Progression.xpToNext(rank), 0, 1), 1)

        local top = up or UserInputService.TouchEnabled
        loot.AnchorPoint = Vector2.new(1,if top then 0 else 1)
        loot.Position = if top then UDim2.new(1,-16,0,62) else UDim2.new(1,-26,1,-54*Marker.scale(workspace.CurrentCamera.ViewportSize))
        lootTitle.Text = if up then "BANKED" else "HAUL AT RISK"
        salvageValue.Text = tostring(math.floor(if up then pnum("Points", 0) else pnum("Haul", 0)))
        xeniteValue.Text = tostring(if up then pnum("Xenite", 0) else pnum("RunXenite", 0))
        streak.Visible = not up and pnum("Streak",1) > 1
        streak.Text = string.format("STREAK x%.1f", pnum("Streak", 1))

        mission.Visible = not dropping and (not up or now ~= "Ship")
        vitals.Visible, me.Visible = not up, up
        stripBack.Visible = not up
        local danger = num("Threat", 1)
        threatValue.Text = "THREAT " .. danger
        time.Text = clock(num("RunTime", 0))
        threat(danger / 10, C.Heat:Lerp(C.Danger, danger / 10))
        phaseLabel.Text = if up then "PARTNER DEPLOYED"
            elseif now == "Extracting" then string.format("HOLD THE PORTAL  %d / %d", num("PortalCharge", 0), PORTAL_HOLD)
            elseif wait > 0 and state:GetAttribute("Drill") then "TRAINING"
            elseif wait > 0 then "PORTAL IN " .. clock(wait)
            else "PORTAL READY"

        actionButton.Visible = not paused and not dropping and (up or (now == "OnPlanet" and wait == 0 and player:GetAttribute("Haul") ~= nil))
        if actionWord then actionWord.Text = if up then "DEPLOY" else "CALL PORTAL" end
        if up then
            actionButton.AnchorPoint, actionButton.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -20)
        else -- under the mission plate, out of the gun's way
            actionButton.AnchorPoint, actionButton.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 10 + mission.AbsoluteSize.Y + 8)
        end
        upgradeButton.Visible = up and not dropping -- bought aboard the ship
        moveButton.Visible = upgradeButton.Visible and UserInputService.TouchEnabled
        pauseButton.Visible = not up and not dropping
    end
    updateHud()
    for _, key in ipairs({"Phase", "Drill", "Threat", "RunTime", "PortalWait", "PortalCharge", "Paused"}) do
        state:GetAttributeChangedSignal(key):Connect(updateHud)
    end
    for _, key in ipairs({"Points", "Xenite", "Streak", "Level", "XP", "Aboard", "Dropping", "Haul", "RunXenite"}) do
        player:GetAttributeChangedSignal(key):Connect(updateHud)
    end
    mission:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateHud)
    loot:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        upgradeButton.Position = UDim2.new(1, -16, 0, 62 + loot.AbsoluteSize.Y + 10)
        moveButton.Position = upgradeButton.Position + UDim2.fromOffset(0, upgradeButton.AbsoluteSize.Y + 8)
    end)
end)

-- A station's shop on the ship: a row per upgrade, opened at its bench (a ShipStation prompt). Returns its open/close toggle.
-- Each row: { name, icon, text = () -> string, press = () -> () }. watch: the player attributes its words depend on.
local function stationMenu(name, order, heading, station, rows, balanceText, watch)
    local scrimGui = H.screen(name .. "Scrim", order - 1, Enum.ScreenInsets.None, sheet)
    local scrim = H.new("TextButton", "Scrim", scrimGui, "Scrim", {Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false})
    local gui = H.screen(name .. "Menu", order, Enum.ScreenInsets.CoreUISafeInsets, sheet)
    local root = H.new("Frame", "Root", gui, "Layout", {Size = UDim2.fromScale(1, 1)})
    H.consoleScale(root)
    local panel = H.new("Frame", "Panel", root, "Panel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(400, 220), Visible = false})
    H.list(panel, false, 12)
    local header = H.new("Frame", "Header", panel, "Layout", {Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 1})
    local title = H.label(header, "Title", heading, {tag = "Title"})
    title.Position = UDim2.new(0, 0, 0.5, 0)
    title.AnchorPoint = Vector2.new(0, 0.5)
    local dialog
    local close = H.button(header, "Close", {icon = "x", tag = "QuietButton", height = 44, key = Enum.KeyCode.M, gamepad = Enum.KeyCode.ButtonB, onPress = function() if dialog then dialog.close() end end})
    close.AnchorPoint = Vector2.new(1, 0.5)
    close.Position = UDim2.new(1, 0, 0.5, 0)
    local scroll = H.new("ScrollingFrame", "Content", panel, "Scroll", {Size = UDim2.new(1, 0, 0, 150), LayoutOrder = 2, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar})
    local list = H.list(scroll, false, 12)
    local balance = H.label(scroll, "Balance", "", {tag = "Gold", order = 0}) -- first, so a short phone screen shows it without scrolling
    local words, first = {}, nil
    for i, row in rows do
        local button, _, word = H.button(scroll, row.name, {text = row.text(), icon = row.icon, tag = "PrimaryButton", order = i, height = 44, onPress = row.press})
        button.AutomaticSize = Enum.AutomaticSize.None -- equal-width rows
        button.Size = UDim2.new(1, 0, 0, 44)
        words[i], first = word, first or button
    end
    local function resize()
        local size = root.AbsoluteSize
        if size.X <= 0 or size.Y <= 0 then return end
        local width = math.min(420, math.max(200, size.X - 24))
        local wanted = 24 + 44 + 12 + list.AbsoluteContentSize.Y + 16
        local height = math.min(wanted, math.max(100, size.Y - 24))
        panel.Size = UDim2.fromOffset(width, height)
        scroll.Size = UDim2.new(1, 0, 0, math.max(20, height - 24 - 44 - 12))
    end
    local function update()
        for i, row in rows do words[i].Text = row.text() end
        balance.Text = balanceText()
        resize()
    end
    root:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
    list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(resize)
    for _, attribute in watch do player:GetAttributeChangedSignal(attribute):Connect(update) end
    noticeRemote.OnClientEvent:Connect(function(message) -- a refusal, said here: the radio line is behind the scrim
        if not dialog.isOpen() then return end
        balance.Text = tostring(message)
        task.delay(2.5, update)
    end)
    dialog = H.dialog(panel, {scrim = scrim, first = first, freeze = true, onOpen = function()
        -- Free the mouse so the player can click (the first-person camera locks the cursor).
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        UserInputService.MouseIconEnabled = true
    end, onClose = function()
        -- GunClient decides whether the mouse is locked; forcing it here would fight that.
    end})
    local function toggle()
        if not aboard() then return end
        if dialog.isOpen() then
            dialog.close()
        else
            update()
            dialog.open()
            local scale = Instance.new("UIScale")
            scale.Scale = 0.96
            scale.Parent = panel
            TweenService:Create(scale, TweenInfo.new(0.18), {Scale = 1}):Play()
            task.delay(0.25, function() scale:Destroy() end)
        end
    end
    for _, attribute in {"Aboard", "Dropping"} do
        player:GetAttributeChangedSignal(attribute):Connect(function() if not aboard() and dialog.isOpen() then dialog.close() end end)
    end
    game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
        local at = prompt.Parent
        if at and at.Name == station and at:HasTag("ShipStation") then toggle() end
    end)
    update()
    return toggle
end

section("Upgrade Menu", function()
    local function row(name, icon, word, level, cost, remote)
        return {name = name, icon = icon, press = function() remote:FireServer() end, text = function()
            return word .. "  Lv " .. math.floor(pnum(level, 0)) .. "  |  " .. math.floor(pnum(cost, 100)) .. " points"
        end}
    end
    toggleUpgrades = stationMenu("Upgrade", 30, "WEAPON UPGRADES", "Gunsmith", {
        row("Damage", "crosshairs", "Damage", "DamageLevel", "DamageCost", damageRemote),
        row("FireRate", "lightning-bolt", "Fire rate", "FireRateLevel", "FireRateCost", fireRateRemote),
        row("Ammo", "cube", "Max ammo", "AmmoLevel", "AmmoCost", ammoRemote),
        row("ReloadSpeed", "arrow-rotate-right", "Reload speed", "ReloadLevel", "ReloadCost", reloadRemote),
    }, function() return "POINTS  " .. math.floor(pnum("Points", 0)) end,
    {"DamageLevel", "DamageCost", "FireRateLevel", "FireRateCost", "AmmoLevel", "AmmoCost", "ReloadLevel", "ReloadCost", "Points"})
end)

section("Gun Locker", function()
    local Arsenal = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
    local pick = remotes:WaitForChild("PickGun")
    local rows = {}
    for _, id in {"TC16", "AR01", "LMG03"} do
        local gun = Arsenal.GUNS[id]
        table.insert(rows, {name = id, icon = "crosshairs", press = function() pick:FireServer(id) end, text = function()
            return gun.label .. "  " .. gun.name .. "  |  " .. (if player:GetAttribute(gun.slot) == id then "Yours" else "Take")
        end})
    end
    stationMenu("Locker", 34, "GUN LOCKER", "WeaponsLocker", rows, function() return "ALWAYS WITH YOU   P-02 pistol, RL-04 launcher" end, {"Primary"})
end)

section("Turret Workshop", function()
    local remote = remotes:WaitForChild("UpgradeTurret")
    local function row(kind, stat, icon, word, unit)
        return {name = kind .. stat, icon = icon, press = function() remote:FireServer(kind, stat) end, text = function()
            local level = math.floor(pnum(TurretRules.SHOP[kind].word .. stat, 0))
            local now = word .. "  " .. TurretRules.stat(stat, level, kind) .. unit
            if level >= TurretRules.MAX_LEVEL then return now .. "  |  Max" end
            local points, xenite = TurretRules.price(level, kind)
            return now .. " to " .. TurretRules.stat(stat, level + 1, kind) .. unit .. "  |  " .. points .. " points" .. (if xenite > 0 then " + " .. xenite .. " Xenite" else "")
        end}
    end
    stationMenu("Workshop", 32, "TURRET WORKSHOP", "TurretWorkshop", {
        row("LaserGun", "Damage", "crosshairs", "Twin MG damage", ""),
        row("LaserGun", "Health", "shield-check", "Twin MG armor", ""),
        row("LaserGun", "Recall", "arrow-rotate-right", "Twin MG return", " s"),
        row("Guardian", "Damage", "crosshairs", "Guardian guns", ""),
        row("Guardian", "Health", "shield-check", "Guardian armor", ""),
        row("Guardian", "Recall", "arrow-rotate-right", "Guardian return", " s"),
    }, function() return "POINTS  " .. math.floor(pnum("Points", 0)) .. "   XENITE  " .. math.floor(pnum("Xenite", 0)) end,
    {"TurretDamage", "TurretHealth", "TurretRecall", "GuardianDamage", "GuardianHealth", "GuardianRecall", "Points", "Xenite"})
end)

section("Point Feedback", function()
    local gui = H.screen("PointFeedback", 14, Enum.ScreenInsets.CoreUISafeInsets, sheet)
    local root = H.new("Frame", "Root", gui, "HudRoot", {Size = UDim2.fromScale(1, 1)})
    H.consoleScale(root)
    local feed = H.new("Frame", "Feed", root, "Layout", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 62 + 70 * Marker.scale(workspace.CurrentCamera.ViewportSize)), Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY})
    local layout = H.list(feed, false, 8)
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
    local serial = 0
    local active = {}
    H.keepClearOfTouch(feed, function(over) feed.Visible = not over end)
    pointsRemote.OnClientEvent:Connect(function(amount, kind)
        if type(amount) ~= "number" or amount <= 0 then return end
        local s = Marker.scale(workspace.CurrentCamera.ViewportSize)
        local low = not aboard() and not UserInputService.TouchEnabled -- over the haul, wherever that is
        feed.AnchorPoint = Vector2.new(1, if low then 1 else 0)
        feed.Position = if low then UDim2.new(1, -26, 1, -132 * s) else UDim2.new(1, 0, 0, 62 + 70 * s)
        serial += 1
        local caption = if kind == "Kill" then "KILL BONUS" elseif kind == "Dropship" then "DROPSHIP DOWN" elseif kind == "Tank" then "TANK DESTROYED" elseif kind == "Training" then "TRAINING POINTS" else "HIT"
        local card = H.new("Frame", "Point", feed, "Layout", {Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = -serial})
        H.label(card, "Value", "+" .. tostring(math.floor(amount)) .. "  " .. caption, {tag = "Gold"})
        table.insert(active, card)
        if #active > 4 then local oldest = table.remove(active, 1) oldest:Destroy() end
        local scale = Instance.new("UIScale")
        scale.Scale = 0.9
        scale.Parent = card
        TweenService:Create(scale, TweenInfo.new(0.16), {Scale = 1}):Play()
        task.delay(1.6, function()
            local index = table.find(active, card)
            if index then table.remove(active, index) end
            card.Visible = false
            card:Destroy()
        end)
    end)
end)

H.rule(sheet, ".HitMark", {TextColor3 = "$Danger"}, 2)

section("Hit Marker", function()
    local gui = H.screen("HitMarker", 13, Enum.ScreenInsets.None, sheet)
    local mark = H.icon("x", 32, gui, true)
    mark:AddTag("HitMark")
    mark.AnchorPoint = Vector2.new(0.5, 0.5)
    mark.Position = UDim2.fromScale(0.5, 0.5)
    mark.Visible = false
    local serial = 0
    hitRemote.OnClientEvent:Connect(function()
        serial += 1
        local token = serial
        mark.Visible = true
        mark.TextTransparency = 0
        mark.Size = UDim2.fromOffset(40, 40)
        TweenService:Create(mark, TweenInfo.new(0.2), {Size = UDim2.fromOffset(32, 32)}):Play()
        task.delay(0.25, function()
            if serial == token then mark.Visible = false end
        end)
    end)
end)

-- What is left of the enemy you are hitting: a slim bar under the crosshair.
section("Enemy Health", function()
    local gui = H.screen("EnemyHealth", 12, Enum.ScreenInsets.None, sheet)
    local track = H.new("Frame", "Target", gui, "Groove", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 26), Size = UDim2.fromOffset(110, 5), Visible = false})
    local fill = H.new("Frame", "Fill", track, "HealthFill", {Size = UDim2.fromScale(1, 1)})
    local serial = 0
    enemyRemote.OnClientEvent:Connect(function(_, health, maxHealth)
        if type(health) ~= "number" or type(maxHealth) ~= "number" or maxHealth <= 0 then return end
        serial += 1
        local token = serial
        track.Visible = true
        TweenService:Create(fill, TweenInfo.new(0.12), {Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1)}):Play()
        task.delay(1.5, function()
            if serial == token then track.Visible = false end
        end)
    end)
end)

section("Pause", function()
    local scrimGui = H.screen("PauseScrim", 39, Enum.ScreenInsets.None, sheet)
    local scrim = H.new("TextButton", "Scrim", scrimGui, "Scrim", {Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false})
    local gui = H.screen("PauseMenu", 40, Enum.ScreenInsets.CoreUISafeInsets, sheet)
    local root = H.new("Frame", "Root", gui, "Layout", {Size = UDim2.fromScale(1, 1)})
    H.consoleScale(root)
    local panel = H.new("Frame", "Panel", root, "Panel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(340, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false})
    local limit = Instance.new("UISizeConstraint")
    limit.MaxSize = Vector2.new(340, math.huge)
    limit.Parent = panel
    H.list(panel, false, 12)
    local header = H.new("Frame", "Header", panel, "Layout", {Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 1})
    local title = H.label(header, "Title", "PAUSED", {tag = "Title"})
    title.AnchorPoint = Vector2.new(0, 0.5)
    title.Position = UDim2.fromScale(0, 0.5)
    local dialog
    local close = H.button(header, "Close", {icon = "x", tag = "QuietButton", height = 44, gamepad = Enum.KeyCode.ButtonB, onPress = function() if dialog then dialog.close() end end})
    close.AnchorPoint = Vector2.new(1, 0.5)
    close.Position = UDim2.fromScale(1, 0.5)
    local body = H.label(panel, "Body", "The mission is frozen for everyone.", {tag = "Word", order = 2, wrap = 270})
    local resume = H.button(panel, "Resume", {text = "Resume", icon = "play-large", tag = "PrimaryButton", height = 44, key = Enum.KeyCode.P, onPress = function() pauseRemote:FireServer(false) end})
    resume.LayoutOrder = 3
    -- what you see through and hear, saved for next time (SettingsService)
    local looks = H.new("Frame", "Looks", panel, "Layout", {Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 5})
    H.list(looks, true, 10).Wraps = true
    for i, look in {{"Blur", "Depth of field"}, {"Marks", "Visor marks"}, {"Music", "Music"}} do
        local key, word = look[1], look[2]
        local _, _, text = H.button(looks, key, {text = word, tag = "QuietButton", height = 44, order = i, onPress = function()
            local on = player:GetAttribute("Look" .. key) == false
            player:SetAttribute("Look" .. key, on)
            remotes:WaitForChild("SaveLook"):FireServer(key, on)
        end})
        local function show() text.Text = word .. (if player:GetAttribute("Look" .. key) == false then ": Off" else ": On") end
        player:GetAttributeChangedSignal("Look" .. key):Connect(show)
        show()
    end
    if UserInputService.TouchEnabled then
        H.button(panel, "MoveButtons", {text = "Move buttons", tag = "QuietButton", height = 44, order = 4, onPress = function() player:SetAttribute("EditingTouch", true) end})
    end
    dialog = H.dialog(panel, {scrim = scrim, first = resume, freeze = true, onOpen = function()
        -- Free the mouse so the player can interact with the pause menu while the turret camera holds it locked.
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        UserInputService.MouseIconEnabled = true
    end, onClose = function()
        if state:GetAttribute("Paused") == true then pauseRemote:FireServer(false) end
        -- Resuming flips the Paused attribute, which GunClient's applyInputMode()
        -- already reacts to -- no need to force the mouse state here too (see the
        -- matching note on the Upgrade Menu's onClose, above).
    end})
    local function sync()
        local paused = state:GetAttribute("Paused") == true
        if paused and not dialog.isOpen() then
            dialog.open()
        elseif not paused and dialog.isOpen() then
            dialog.close()
        end
    end
    state:GetAttributeChangedSignal("Paused"):Connect(sync)
    state:GetAttributeChangedSignal("Phase"):Connect(sync)
    sync()
end)

-- Everything the game has to say comes over the radio from the ship.
section("Comms", function()
    local gui = H.screen("OutpostNotices", 15, Enum.ScreenInsets.DeviceSafeInsets, sheet)
    local root = H.new("Frame", "Root", gui, "Layout", {Size = UDim2.fromScale(1, 1)})
    H.consoleScale(root)
    local plate = H.new("Frame", "Comms", root, "Plate", {BackgroundTransparency = 0.4, Size = UDim2.fromOffset(330, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false})
    compact(plate)
    spine(plate)
    local body = H.new("Frame", "Body", plate, "Layout", {Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y})
    H.list(body, false, 4)
    local pad = Instance.new("UIPadding")
    pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 10), UDim.new(0, 14), UDim.new(0, 12)
    pad.Parent = body
    local header = H.new("Frame", "Header", body, "Layout", {Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 1})
    H.list(header, true, 8)
    H.label(header, "From", "LONG WATCH", {tag = "Caption", order = 1})
    local bars = {}
    for i = 1, 7 do
        bars[i] = H.new("Frame", "Bar" .. i, header, "Lit", {Size = UDim2.fromOffset(2, 4), LayoutOrder = i + 1})
    end
    local label = H.label(body, "Message", "", {tag = "Word", order = 2, wrap = 300})
    local function place()
        -- bottom left with a mouse or gamepad; on touch the thumbstick is there, so top centre, below the other plates
        if H.inputMode() == "Touch" or workspace.CurrentCamera.ViewportSize.Y < 450 then
            plate.AnchorPoint, plate.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 68 + 70 * Marker.scale(workspace.CurrentCamera.ViewportSize))
        else
            local tracker = if aboard() then 0 else 190 * Marker.scale(workspace.CurrentCamera.ViewportSize) -- above it (Outpost/Tracker)
            plate.AnchorPoint, plate.Position = Vector2.new(0, 1), UDim2.new(0, 28, 1, -24 - tracker)
        end
    end
    H.onInputChanged(place)
    local generation = 0
    showNotice = function(message)
        if type(message) ~= "string" or message == "" then return end
        generation += 1
        local token = generation
        label.Text = string.sub(message, 1, 180)
        label.MaxVisibleGraphemes = 0
        place()
        plate.Visible = true
        local began, length = os.clock(), utf8.len(label.Text) or #label.Text
        while generation == token do
            local t = os.clock() - began
            local talking = t * 60 < length
            label.MaxVisibleGraphemes = if talking then math.floor(t * 60) else -1
            for i, bar in bars do
                bar.Size = UDim2.fromOffset(2, if talking then 4 + 9 * math.abs(math.sin(t * 17 + i * 1.9)) else 3)
            end
            if t > 3.5 + length / 60 then
                plate.Visible = false
                return
            end
            task.wait()
        end
    end
    noticeRemote.OnClientEvent:Connect(showNotice)
end)

section("Mission Result", function()
    local scrimGui = H.screen("ResultScrim", 19, Enum.ScreenInsets.None, sheet)
    local scrim = H.new("TextButton", "Scrim", scrimGui, "Scrim", {Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false})
    local gui = H.screen("MissionResult", 20, Enum.ScreenInsets.CoreUISafeInsets, sheet)
    local root = H.new("Frame", "Root", gui, "Layout", {Size = UDim2.fromScale(1, 1)})
    H.consoleScale(root)
    local panel = H.new("Frame", "Panel", root, "Panel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(340, 160), Visible = false})
    H.list(panel, false, 12)
    local header = H.new("Frame", "Header", panel, "Layout", {Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 1})
    local title = H.label(header, "Title", "EXTRACTED", {tag = "Title"})
    title.Position = UDim2.new(0, 0, 0.5, 0)
    title.AnchorPoint = Vector2.new(0, 0.5)
    local close = H.button(header, "Close", {icon = "x", tag = "QuietButton", height = 44, key = Enum.KeyCode.K, gamepad = Enum.KeyCode.ButtonB, onPress = function() if resultDialog then resultDialog.close() end end})
    close.AnchorPoint = Vector2.new(1, 0.5)
    close.Position = UDim2.new(1, 0, 0.5, 0)
    local scroll = H.new("ScrollingFrame", "Content", panel, "Scroll", {Size = UDim2.new(1, 0, 0, 70), LayoutOrder = 2, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar})
    local contentList = H.list(scroll, false, 8)
    H.label(scroll, "Summary", "", {tag = "Muted", order = 1, wrap = 280})
    local lines = {}
    for i, name in ipairs({"Points", "Xenite", "XP", "Streak"}) do
        lines[name] = H.label(scroll, name, "", {tag = if name == "Points" then "Gold" else "Word", order = i + 1, wrap = 280})
    end
    local function resize()
        local available = root.AbsoluteSize
        if available.X <= 0 or available.Y <= 0 then return end
        local width = math.min(360, math.max(200, available.X - 24))
        local wanted = 24 + 44 + 12 + contentList.AbsoluteContentSize.Y + 16
        local height = math.min(wanted, math.max(100, available.Y - 24))
        panel.Size = UDim2.fromOffset(width, height)
        scroll.Size = UDim2.new(1, 0, 0, math.max(20, height - 24 - 44 - 12))
    end
    root:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
    contentList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(resize)
    resultDialog = H.dialog(panel, {scrim = scrim, first = close, freeze = true})

    local waiting -- a result that arrived before we were back aboard
    local function show()
        task.wait(0.1)
        while player.PlayerGui:FindFirstChild("ShipReturn") do task.wait(0.1) end -- the black screen on the way back (ShipLight)
        local r = waiting
        if not r or not aboard() or not player.Character then return end
        waiting = nil
        local home = r.outcome == "extracted"
        title.Text = if home then "EXTRACTED" else "MISSION FAILED"
        scroll.Summary.Text = string.format("Survived %s  |  Threat %d", clock(r.seconds), r.threat)
        lines.Points.Text = if home then string.format("+%d POINTS  (haul %d + bonus)", r.points, r.haul) else string.format("+%d POINTS  (kept from a haul of %d)", r.points, r.haul)
        lines.Xenite.Text = if home then "+" .. r.xenite .. " Xenite" else (if r.foundXenite > 0 then r.foundXenite .. " Xenite lost" else "No Xenite lost")
        lines.XP.Text = if home then "+" .. r.xp .. " XP" else string.format("+%d XP  (of %d)", r.xp, r.foundXP)
        lines.Streak.Text = if home then string.format("Streak is now x%.1f", r.streak) else "Streak is back to x1.0"
        resize()
        resultDialog.open()
    end
    resultRemote.OnClientEvent:Connect(function(result)
        if type(result) ~= "table" then return end
        waiting = result
        task.defer(show)
    end)
    player:GetAttributeChangedSignal("Aboard"):Connect(function() task.defer(show) end)
    player:GetAttributeChangedSignal("Dropping"):Connect(function() if player:GetAttribute("Dropping") and resultDialog.isOpen() then resultDialog.close() end end)
    resize()
end)
