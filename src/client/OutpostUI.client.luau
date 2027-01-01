local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer
local Fonts = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Fonts"))
local HudIcons = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("HudIcons"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers"))
local state = ReplicatedStorage:WaitForChild("GameState")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local noticeRemote = remotes:WaitForChild("UINotice")
local pointsRemote = remotes:WaitForChild("PointsGained")
local pickupRemote = remotes:WaitForChild("CallPickup")
local resultRemote = remotes:WaitForChild("RunResult")
local Progression = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Progression"))
local Marker = require(ReplicatedStorage.Shared:WaitForChild("Rules"):WaitForChild("Marker"))
local PadRules = require(ReplicatedStorage.Shared.Rules:WaitForChild("PadRules"))
local Holo = require(script.Parent:WaitForChild("Outpost"):WaitForChild("Holo"))
local Helmet = require(script.Parent.Outpost:WaitForChild("Helmet"))
local ArmorRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("ArmorRules"))
local hitRemote = remotes:WaitForChild("HitConfirmed")
local enemyRemote = remotes:WaitForChild("EnemyDamaged")
local function section(name, fn)
    local ok, err = xpcall(fn, debug.traceback)
    if not ok then warn("UI section " .. name .. ": " .. err) end
end

-- The Tideline look: light on the visor (Outpost/Holo) in the fight, plates of dark glass for the menus.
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
C.FontDisplay = Fonts.display()
C.FontBody = Fonts.body(Enum.FontWeight.Medium)
C.Radius = UDim.new(0, 10)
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
H.rule(sheet, ".Lit", {BackgroundColor3 = "$Friendly", BackgroundTransparency = 0.2, BorderSizePixel = 0})
H.rule(sheet, ".Crystal", {BackgroundColor3 = "$Friendly", BackgroundTransparency = 0, BorderSizePixel = 0})
H.rule(sheet, ".Groove", {BackgroundColor3 = "$Off", BackgroundTransparency = 0.5, BorderSizePixel = 0})
local portrait = H.rule(sheet, ".Portrait", {BackgroundColor3 = "$SurfaceRaised", BackgroundTransparency = 0.2, BorderSizePixel = 0})
round(portrait)
H.rule(sheet, ".Strong", {BackgroundTransparency = 1, TextColor3 = "$Text", FontFace = Fonts.body(Enum.FontWeight.Bold), TextSize = 16})
H.rule(sheet, ".Caption", {BackgroundTransparency = 1, TextStrokeTransparency = 0.75, TextColor3 = "$TextMuted", FontFace = Fonts.body(), TextSize = 13})
H.rule(sheet, ".Number", {BackgroundTransparency = 1, TextStrokeTransparency = 0.7, TextColor3 = "$Text", FontFace = "$FontDisplay", TextSize = 16})
H.rule(sheet, ".Big", {BackgroundTransparency = 1, TextStrokeTransparency = 0.7, TextColor3 = "$Highlight", FontFace = "$FontDisplay", TextSize = 26})
H.rule(sheet, ".Layout", {BackgroundTransparency = 1, BorderSizePixel = 0})
local rootRule = H.rule(sheet, ".HudRoot", {BackgroundTransparency = 1, BorderSizePixel = 0})
H.pad(rootRule, "$Pad")
surface(".Panel")
surface(".Card")
H.rule(sheet, ".HealthFill", {BackgroundColor3 = "$Danger", BackgroundTransparency = 0, BorderSizePixel = 0})
local rword = H.rule(sheet, ".Word", {BackgroundTransparency = 1, TextColor3 = "$Text", FontFace = "$FontBody", TextSize = 16})
local rmuted = H.rule(sheet, ".Muted", {BackgroundTransparency = 1, TextColor3 = "$TextMuted", FontFace = "$FontBody", TextSize = 16})
local rtitle = H.rule(sheet, ".Title", {BackgroundTransparency = 1, TextColor3 = "$Text", FontFace = "$FontDisplay", TextSize = 22})
local rvalue = H.rule(sheet, ".Value", {BackgroundTransparency = 1, TextColor3 = "$Text", FontFace = "$FontDisplay", TextSize = 17})
H.rule(rvalue, "::UIShadow", {Mode = Enum.ApplyShadowMode.Text, Color = "$Edge", Transparency = 0.4, BlurRadius = UDim.new(0, 6), Offset = UDim2.new()})
H.rule(sheet, ".Gold", {BackgroundTransparency = 1, TextColor3 = "$Highlight", FontFace = "$FontDisplay", TextSize = 17})
H.rule(sheet, ".Icon", {BackgroundTransparency = 1, ImageColor3 = "$Text"})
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
    H.rule(r, "> .Word", {TextColor3 = text, FontFace = "$FontDisplay", TextSize = 15}, 2)
    H.rule(r, "> .Icon", {ImageColor3 = text}, 2)
    H.rule(r, "> .Hint", {TextColor3 = text, BackgroundColor3 = "$SurfaceRaised", BackgroundTransparency = 0.2}, 2)
    H.rule(r, ":Hover", {BackgroundColor3 = "$Accent"}, 2)
    H.rule(r, ":Press", {BackgroundColor3 = "$AccentStrong"}, 2)
    return r
end
buttonStyle(".Button", "$Secondary", "$Text")
buttonStyle(".QuietButton", "$Secondary", "$Text")
-- buttons that share the view with the fight
local glass = buttonStyle(".GlassButton", "$SurfaceSunken", "$Text")
H.rule(glass, "::UIStroke", {Color = Holo.LINE, Transparency = 0.35, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, 3)
H.rule(glass, "::UICorner", {CornerRadius = UDim.new(0, 10)}, 3)
H.rule(glass, "::UIShadow", {Transparency = 1}, 3)
H.rule(sheet, ".GlassButton", {BackgroundTransparency = 0.25}, 3)
H.rule(sheet, ".GlassButton:Hover", {BackgroundColor3 = "$Secondary", BackgroundTransparency = 0.3}, 4)
local primary = buttonStyle(".PrimaryButton", "$Accent", "$OnAccent")
H.rule(primary, "> .Hint", {TextColor3 = "$OnAccent", BackgroundColor3 = "$AccentStrong", BackgroundTransparency = 0}, 3)
local action = H.rule(sheet, ".HoloAction", {BackgroundTransparency = 0.72}, 5)
H.rule(action, "::UIStroke", {Color = "$Accent", Transparency = 0}, 5)
H.rule(action, "> .Word", {TextColor3 = "$Text"}, 5)
H.rule(action, "> .Icon", {ImageColor3 = "$Highlight"}, 5)
H.rule(sheet, ".Scrim", {BackgroundColor3 = "$Shadow", BackgroundTransparency = 0.25, BorderSizePixel = 0, TextTransparency = 1})
local scrollRule = H.rule(sheet, ".Scroll", {BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarImageColor3 = "$Edge", ScrollBarThickness = 4})
H.pad(scrollRule, "$PadSm")

local updateHud, showNotice, toggleUpgrades, toggleClass, actionButton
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
            scaleFactor = Helmet.scale(size)
        end
        scale.Scale = scaleFactor
    end
    camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
    fit()
end
local function aboard() return player:GetAttribute("Aboard") ~= false end
local function clock(seconds) return string.format("%d:%02d", seconds // 60, seconds % 60) end

section("Battle HUD", function()
    H.setCore(Enum.CoreGuiType.Backpack, false) -- one gun, always in hand: Roblox's slot only covered Deploy
    local gui = H.screen("OutpostHUD", 5, Enum.ScreenInsets.DeviceSafeInsets, sheet)
    hudRoot = H.new("Frame", "Root", gui, "Layout", {Size = UDim2.fromScale(1, 1)})

    -- What is drawn on the visor floats a little behind your head (Outpost/Visor moves it); the buttons don't.
    local float = H.new("Frame", "Float", hudRoot, "Layout", {Size = UDim2.fromScale(1, 1)})

    -- ===== the soldier, aboard only: who you are, health, and the way to the next level =====
    local me = H.new("Frame", "Soldier", float, "Layout", {Position = UDim2.fromOffset(16, 62), Size = UDim2.fromOffset(270, 74)})
    compact(me)
    Holo.plate(me)
    local face = H.new("ImageLabel", "Face", me, "Portrait", {Size = UDim2.fromOffset(54, 54), Position = UDim2.fromOffset(10, 10), Image = "rbxthumb://type=AvatarHeadShot&id=" .. math.max(1, player.UserId) .. "&w=150&h=150"})
    face.ScaleType = Enum.ScaleType.Crop
    local name = H.label(me, "Name", player.DisplayName, {tag = "Strong"})
    name.AutomaticSize, name.Size, name.Position, name.TextTruncate = Enum.AutomaticSize.None, UDim2.fromOffset(134, 20), UDim2.fromOffset(76, 12), Enum.TextTruncate.AtEnd
    local level = H.label(me, "Level", "LV 1", {tag = "Caption"})
    level.AnchorPoint, level.Position = Vector2.new(1, 0), UDim2.new(1, -14, 0, 14)
    local xpTrack = H.new("Frame", "XP", me, "Layout", {Position = UDim2.fromOffset(76, 45), Size = UDim2.fromOffset(180, 10)})
    local xpFill = Holo.bar(xpTrack, 16, 180, 10)

    -- The brow of the visor holds the suit's two readings: a picture, a bar and a number each, armor left and health right, the numbers
    -- together in the middle. The tray they stand in is Helmet's; over the shoulder there is no visor, so it brings its own.
    local mission = H.new("Frame", "Mission", float, "Layout", {AnchorPoint = Vector2.new(0.5,0), Position = UDim2.fromScale(0.5,0), Size = UDim2.fromOffset(Helmet.BROW.X,88)})
    compact(mission)
    local tray = HudIcons.new("brow", mission, Color3.new(1,1,1), 0)
    tray.Size, tray.ZIndex = UDim2.fromOffset(Helmet.BROW.X,Helmet.BROW.Y), -5
    for _, side in {0,1} do -- its rim runs out to both sides
        local rim, fade = HudIcons.new("strip", tray, Color3.new(1,1,1), 0), Instance.new("UIGradient")
        rim.ScaleType, rim.AnchorPoint, rim.Position, rim.Size, rim.ZIndex = Enum.ScaleType.Stretch, Vector2.new(1-side,0), UDim2.fromScale(side,0), UDim2.fromOffset(180,48), -5
        fade.Transparency, fade.Parent = NumberSequence.new(1-side,side), rim
    end
    local function shoulder() tray.Visible = player:GetAttribute("Shoulder") ~= nil end
    player:GetAttributeChangedSignal("Shoulder"):Connect(shoulder)
    shoulder()
    local ice, mint = Color3.fromRGB(96,215,255), Color3.fromRGB(129,242,184)
    local ROW, MIDDLE = 27, Helmet.BROW.X/2 -- units: how low they stand, and the middle of the tray
    local function gauge(id, icon, side, tint) -- side: -1 left, 1 right
        local sign = HudIcons.new(icon, mission, tint, 0)
        sign.Name, sign.AnchorPoint = id.."Sign", Vector2.new(0.5,0.5)
        sign.Position, sign.Size = UDim2.fromOffset(MIDDLE+side*176,ROW), UDim2.fromOffset(24,24)
        local number = H.label(mission,id.."Value","–",{tag="Number"})
        number.TextSize, number.AnchorPoint, number.Position = 24, Vector2.new(0.5,0.5), UDim2.fromOffset(MIDDLE+side*28,ROW)
        local halo = Holo.glow(number, tint)
        local track = H.new("Frame", id.."Track", mission, "Layout", {AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromOffset(MIDDLE+side*107,ROW), Size = UDim2.fromOffset(104,13)})
        local bar = Holo.bar(track, 8, 104, 13, side < 0) -- both empty towards the numbers
        return function(value, maximum)
            local fraction = math.clamp(value/math.max(1, maximum),0,1)
            local color = if id=="Health" and fraction<=0.35 then C.Danger elseif id=="Armor" and value<=0 then C.Heat else tint
            bar(fraction, color)
            number.Text, number.TextColor3, sign.ImageColor3, halo.Color = tostring(math.min(999, math.ceil(value))), color, color, color
        end
    end
    local armor = gauge("Armor","shield-check",-1,ice)
    local health = gauge("Health","heart-pulse",1,mint)
    local split = Instance.new("Frame")
    split.AnchorPoint, split.Position, split.Size = Vector2.new(0.5,0.5), UDim2.fromOffset(MIDDLE,ROW), UDim2.fromOffset(2,18)
    split.BackgroundColor3, split.BackgroundTransparency, split.BorderSizePixel, split.Rotation, split.Parent = ice, 0.55, 0, 14, mission
    local line = H.new("Frame", "Line", mission, "Layout", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 60), AutomaticSize = Enum.AutomaticSize.XY})
    H.list(line, true, 14)
    Holo.haze(mission, 0.5)
    threatValue = H.label(line, "Threat", "THREAT 1", {tag = "Caption", order = 1})
    local time = H.label(line, "Clock", "0:00", {tag = "Strong", order = 2})
    phaseLabel = H.label(line, "Pickup", "", {tag = "Caption", order = 3})
    threatValue.TextSize, phaseLabel.TextSize = 15,15
    threatValue.TextColor3, phaseLabel.TextColor3 = C.Highlight, C.Text
    Holo.glow(time, nil, 0.5)
    local danger = Holo.glow(threatValue, C.Heat, 0.5)
    local threatBar = H.new("Frame", "ThreatBar", mission, "Layout", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 82), Size = UDim2.fromOffset(200, 5)})
    local threat = Holo.bar(threatBar, 10, 200, 5)
    -- what to do next, and what it pays; on a phone the clock's line also says what you would take home
    local objective = require(script.Parent:WaitForChild("Outpost"):WaitForChild("ObjectiveCard"))(float)
    compact(objective.frame)
    local bankLabel = H.label(line, "Bank", "", {tag = "Caption", order = 4})
    bankLabel.TextSize, bankLabel.TextColor3 = 15, C.Heat

    -- ===== what you stand to lose (down there) or own (aboard), top right =====
    local loot = H.new("Frame", "Haul", float, "Layout", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 62), Size = UDim2.fromOffset(206, 74)})
    compact(loot)
    Holo.plate(loot, true)
    local lootTitle = H.label(loot, "Title", "HAUL AT RISK", {tag = "Caption"})
    lootTitle.Position = UDim2.fromOffset(14, 10)
    local streak = H.label(loot, "Streak", "x1.0", {tag = "Caption"})
    streak.AnchorPoint, streak.Position = Vector2.new(1, 0), UDim2.new(1, -14, 0, 10)
    salvageValue = H.label(loot, "Points", "0", {tag = "Big"})
    salvageValue.Position = UDim2.fromOffset(14, 31)
    Holo.glow(salvageValue, C.Heat, 0.5)
    local xenite = H.new("Frame", "Xenite", loot, "Layout", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 36), Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X})
    H.list(xenite, true, 6)
    local holder = H.new("Frame", "Holder", xenite, "Layout", {Size = UDim2.fromOffset(14, 14), LayoutOrder = 1})
    H.new("Frame", "Crystal", holder, "Crystal", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), Rotation = 45})
    local xeniteValue = H.label(xenite, "Value", "0", {tag = "Number", order = 2})

    -- ===== buttons =====
    local strip = H.topBar(sheet, nil, {displayOrder = 6})
    strip.row:FindFirstChildWhichIsA("UIPadding").PaddingRight = UDim.new(0, 40) -- clear of the visor's round corner
    local toggleSettings = require(script.Parent:WaitForChild("Outpost"):WaitForChild("PauseMenu")).build(sheet)
    local function mayGoHome() return not aboard() and state:GetAttribute("Phase") == "OnPlanet" and num("PickupWait", 0) == 0 and player:GetAttribute("Haul") ~= nil end
    local toggleMenu = require(script.Parent:WaitForChild("Outpost"):WaitForChild("WristMenu")).build(sheet, aboard, {
        upgrades = function() if toggleUpgrades then toggleUpgrades() end end,
        class = function() if toggleClass then toggleClass() end end,
        settings = toggleSettings,
        home = function() pickupRemote:FireServer() end,
        mayGoHome = mayGoHome,
    })
    local pauseButton, _, pauseWord = H.button(strip.row, "Pause", {text = "Pause", icon = "pause-large", tag = "GlassButton", height = 44, key = Enum.KeyCode.P, gamepad = PadRules.MENU, onPress = toggleMenu})
    pauseButton.LayoutOrder = 51
    local upgradeButton = H.button(hudRoot, "OpenUpgrades", {text = "Upgrades", icon = "crosshairs", tag = "GlassButton", height = 44, key = Enum.KeyCode.M, gamepad = Enum.KeyCode.DPadUp, onPress = function() if toggleUpgrades then toggleUpgrades() end end})
    upgradeButton.AnchorPoint, upgradeButton.Position = Vector2.new(1, 0), UDim2.new(1, -16, 0, 142)
    compact(upgradeButton)
    local classButton, _, classWord = H.button(hudRoot, "OpenClass", {text = "Class", icon = "person", tag = "GlassButton", height = 44, key = Enum.KeyCode.Q, gamepad = Enum.KeyCode.DPadLeft, onPress = function() if toggleClass then toggleClass() end end})
    compact(classButton)
    for _, b in {upgradeButton, classButton} do b.AutomaticSize, b.Size = Enum.AutomaticSize.None, UDim2.fromOffset(206,44) end -- as wide as the card under them
    -- Down there: call the ride home. Aboard, the way down is a drop pod.
    local button, _, actionWord = H.button(hudRoot, "Action", {text = "CALL PICKUP", icon = "play-large", tag = "PrimaryButton", height = 52, key = Enum.KeyCode.N, onPress = function() pickupRemote:FireServer() end})
    button:AddTag("HoloAction") -- in the fight it is light like the rest
    actionButton = button
    UserInputService.InputBegan:Connect(function(input) -- on a controller: hold the button that changes your gun
        if input.KeyCode == PadRules.SWAP and actionButton.Visible then
            task.delay(PadRules.HOLD, function()
                if actionButton.Visible and input.UserInputState ~= Enum.UserInputState.End then pickupRemote:FireServer() end
            end)
        end
    end)
    compact(button)

    H.setCore(Enum.CoreGuiType.Health, false)
    local function updateArmor()
        armor(if aboard() then ArmorRules.most(player) else pnum("SuitArmor",0), ArmorRules.most(player)) -- a fresh one for every drop
    end
    player:GetAttributeChangedSignal("Aboard"):Connect(updateArmor)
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
        local wait = math.max(0, num("PickupWait", 0))
        local rank = pnum("Level", 1)
        level.Text = "LV " .. rank
        xpFill(math.clamp(pnum("XP", 0) / Progression.xpToNext(rank), 0, 1), Holo.CYAN)

        -- One layout, aboard and down there: the calls and the gun above, you (or the tracker) and what you have below.
        -- With a thumbstick and buttons in the lower corners, both go up.
        local touch, inset = UserInputService.TouchEnabled, Helmet.INSET * Helmet.scale(workspace.CurrentCamera.ViewportSize)
        loot.AnchorPoint = Vector2.new(1,if touch then 0 else 1)
        loot.Position = if touch then UDim2.new(1,-16,0,62) else UDim2.new(1,-inset.X,1,-inset.Y)
        me.AnchorPoint = Vector2.new(0,if touch then 0 else 1)
        me.Position = if touch then UDim2.fromOffset(16,62) else UDim2.new(0,inset.X,1,-inset.Y)
        local off = loot.AbsoluteSize.Y + 8
        upgradeButton.AnchorPoint = loot.AnchorPoint
        upgradeButton.Position = loot.Position + UDim2.fromOffset(0, if touch then off else -off)
        classButton.AnchorPoint = loot.AnchorPoint
        classButton.Position = upgradeButton.Position + UDim2.fromOffset(0, if touch then 50 else -upgradeButton.AbsoluteSize.Y - 8)
        classWord.Text = string.upper(player:GetAttribute("Class") or "Class")
        loot.Visible = up or not touch
        lootTitle.Text = if up then "BANKED" else "ON EXTRACT"
        local bank = pnum("ExtractPoints", 0)
        bankLabel.Visible, bankLabel.Text = touch and not up, "+" .. bank
        salvageValue.Text = tostring(math.floor(if up then pnum("Points", 0) else bank))
        xeniteValue.Text = tostring(if up then pnum("Xenite", 0) else pnum("RunXenite", 0))
        streak.Visible = not up and pnum("Streak",1) > 1
        streak.Text = string.format("STREAK x%.1f", pnum("Streak", 1))

        local alone = up and now == "Ship" -- nobody is down there
        mission.Visible, me.Visible = not dropping, up
        threatValue.Visible, time.Visible, threatBar.Visible = not alone, not alone, not alone
        local reached = num("Threat", 1)
        threatValue.Text = "THREAT " .. reached
        danger.Color = C.Heat:Lerp(C.Danger, reached / 10)
        time.Text = clock(num("RunTime", 0))
        threat(reached / 10, danger.Color)
        phaseLabel.Text = if alone then "BOARD A DROP POD TO DEPLOY"
            elseif up then "SQUAD DEPLOYED: BOARD A POD TO JOIN"
            elseif now == "Extracting" then (if num("PickupIn", 0) > 0 then "YOUR RIDE LANDS IN " .. clock(num("PickupIn", 0)) else "CLIMB ABOARD  " .. clock(num("PickupLeaves", 0)))
            elseif wait > 0 and state:GetAttribute("Drill") then "TRAINING"
            elseif wait > 0 then "PICKUP IN " .. clock(wait)
            else "PICKUP READY"

        actionWord.Text = if H.inputMode() == "Gamepad" then "GO HOME: HOLD " .. string.upper(H.padWord(PadRules.SWAP)) else "GO HOME  +" .. bank
        actionButton.Visible = not player:GetAttribute("Menu") and not dropping and not up and now == "OnPlanet" and wait == 0 and player:GetAttribute("Haul") ~= nil
        local under = 8 + mission.AbsoluteSize.Y -- under the mission plate, out of the gun's way: the order, then the way home
        objective.frame.Position = UDim2.new(0.5, if touch then -30 else 0, 0, under)
        actionButton.AnchorPoint, actionButton.Position = Vector2.new(0.5, 0), UDim2.new(0.5, if touch then -30 else 0, 0, under + (if objective.frame.Visible then objective.frame.AbsoluteSize.Y + 6 else 0))
        upgradeButton.Visible, classButton.Visible = up and not dropping, up and not dropping -- aboard the ship
        pauseButton.Visible = not dropping
        pauseWord.Text = "Menu"
        HudIcons.show(pauseButton.Icon, if up then "person" else "pause-large")
    end
    updateHud()
    H.onInputChanged(updateHud)
    for _, key in ipairs({"Phase", "Drill", "Threat", "RunTime", "PickupWait", "PickupIn", "PickupLeaves"}) do
        state:GetAttributeChangedSignal(key):Connect(updateHud)
    end
    for _, key in ipairs({"Points", "Xenite", "Streak", "Level", "XP", "Aboard", "Dropping", "Haul", "RunXenite", "ExtractPoints", "Menu", "Class"}) do
        player:GetAttributeChangedSignal(key):Connect(updateHud)
    end
    mission:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateHud)
    objective.frame:GetPropertyChangedSignal("Visible"):Connect(updateHud)
    loot:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateHud)
end)

-- The two picture shops on the ship (Outpost/ShopFrame).
section("Armory", function()
    toggleUpgrades = require(script.Parent:WaitForChild("Outpost"):WaitForChild("ArmoryMenu")).build(sheet, aboard)
end)

section("Classes", function()
    toggleClass = require(script.Parent:WaitForChild("Outpost"):WaitForChild("ClassMenu")).build(sheet, aboard)
end)

section("Turret Workshop", function()
    require(script.Parent:WaitForChild("Outpost"):WaitForChild("WorkshopMenu")).build(sheet, aboard)
end)

section("Point Feedback", function()
    local gui = H.screen("PointFeedback", 14, Enum.ScreenInsets.CoreUISafeInsets, sheet)
    local root = H.new("Frame", "Root", gui, "HudRoot", {Size = UDim2.fromScale(1, 1)})
    local feed = H.new("Frame", "Feed", root, "Layout", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 62 + 70 * Marker.scale(workspace.CurrentCamera.ViewportSize)), Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY})
    local layout = H.list(feed, false, 8)
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
    local serial = 0
    local active = {}
    H.keepClearOfTouch(feed, function(over) feed.Visible = not over end)
    local function show(amount, kind, gems)
        if type(amount) ~= "number" or amount <= 0 then return end
        -- The compact order strip already updates the total. Keep the aim and crouch targets clear.
        if UserInputService.TouchEnabled and not aboard() then return end
        local s = Marker.scale(workspace.CurrentCamera.ViewportSize)
        local low = not aboard() and not UserInputService.TouchEnabled -- over the haul, wherever that is
        feed.AnchorPoint = Vector2.new(1, if low then 1 else 0)
        feed.Position = if low then UDim2.new(1, -26, 1, -132 * s) else UDim2.new(1, 0, 0, 62 + 70 * s)
        serial += 1
        local caption = if kind == "Kill" then "KILL BONUS" elseif kind == "Dropship" then "DROPSHIP DOWN" elseif kind == "Tank" then "TANK DESTROYED" elseif kind == "Crawler" then "CRAWLER DESTROYED" elseif kind == "Loot" then "LOOT" .. (if gems and gems > 0 then "  +" .. gems .. " XENITE" else "") elseif kind == "Training" then "TRAINING POINTS" else "HIT"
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
    end
    pointsRemote.OnClientEvent:Connect(show)
    remotes:WaitForChild("Loot").OnClientEvent:Connect(function(_, pieces, points, gems) -- when the pieces reach you
        task.delay(1.2, show, pieces * points, "Loot", gems)
    end)
end)

H.rule(sheet, ".HitMark", {ImageColor3 = "$Danger"}, 2)

section("Hit Marker", function()
    local gui = H.screen("HitMarker", 13, Enum.ScreenInsets.None, sheet)
    local mark = H.icon("hit", 32, gui)
    mark:AddTag("HitMark")
    mark.AnchorPoint = Vector2.new(0.5, 0.5)
    mark.Position = UDim2.fromScale(0.5, 0.5)
    mark.Visible = false
    -- over the crosshair when it was the head
    local critical = H.label(gui, "Critical", "CRITICAL HIT", {tag = "Big"})
    critical.AnchorPoint, critical.TextSize, critical.TextTransparency, critical.TextStrokeTransparency = Vector2.new(0.5, 0.5), 22, 1, 1
    local outline = Instance.new("UIStroke")
    outline.Thickness, outline.Color, outline.Transparency, outline.Parent = 2, C.Shadow, 1, critical
    Instance.new("UIScale", critical)
    local serial = 0
    local play = require(script.Parent:WaitForChild("Outpost"):WaitForChild("SoundRecipes")).play
    hitRemote.OnClientEvent:Connect(function(_, zone)
        serial += 1
        local token = serial
        mark.Visible = true
        -- gold, big and with a clink on the head; small on an arm or a leg
        local head = zone == "head" or zone == "knife"
        critical.Text = if zone == "knife" then "TAKEDOWN" else "CRITICAL HIT"
        local size = if head then 56 elseif zone == "limb" then 32 else 42
        mark.ImageColor3 = if head then C.Highlight else C.Text -- the enemy itself is red then
        mark.Size = UDim2.fromOffset(size * 1.25, size * 1.25)
        TweenService:Create(mark, TweenInfo.new(0.2), {Size = UDim2.fromOffset(size, size)}):Play()
        if head then
            play("HeadHit")
            critical.Position = UDim2.new(0.5, 0, 0.5, -46)
            critical.TextTransparency, critical.UIStroke.Transparency, critical.UIScale.Scale = 0, 0.2, 1.35
            TweenService:Create(critical.UIScale, TweenInfo.new(0.12, Enum.EasingStyle.Back), {Scale = 1}):Play()
            local away = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.45)
            TweenService:Create(critical, away, {TextTransparency = 1, Position = UDim2.new(0.5, 0, 0.5, -64)}):Play()
            TweenService:Create(critical.UIStroke, away, {Transparency = 1}):Play()
        end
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
    local play = require(script.Parent:WaitForChild("Outpost"):WaitForChild("SoundRecipes")).play
    enemyRemote.OnClientEvent:Connect(function(_, health, maxHealth)
        if type(health) ~= "number" or type(maxHealth) ~= "number" or maxHealth <= 0 then return end
        if health <= 0 then play("Kill") end
        serial += 1
        local token = serial
        track.Visible = true
        TweenService:Create(fill, TweenInfo.new(0.12), {Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1)}):Play()
        task.delay(1.5, function()
            if serial == token then track.Visible = false end
        end)
    end)
end)

-- Everything the game has to say comes over the radio from the ship.
section("Comms", function()
    local gui = H.screen("OutpostNotices", 15, Enum.ScreenInsets.DeviceSafeInsets, sheet)
    local root = H.new("Frame", "Root", gui, "Layout", {Size = UDim2.fromScale(1, 1)})
    local plate = H.new("Frame", "Comms", root, "Layout", {Size = UDim2.fromOffset(330, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false})
    compact(plate)
    Holo.plate(plate)
    local body = H.new("Frame", "Body", plate, "Layout", {Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y})
    H.list(body, false, 4)
    local pad = Instance.new("UIPadding")
    pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 10), UDim.new(0, 14), UDim.new(0, 12)
    pad.Parent = body
    local header = H.new("Frame", "Header", body, "Layout", {Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 1})
    H.list(header, true, 8)
    local from = H.label(header, "From", "LONG WATCH", {tag = "Caption", order = 1})
    local RadioLines = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("RadioLines"))
    local Radio = require(script.Parent:WaitForChild("Outpost"):WaitForChild("Radio"))
    local bars = {}
    for i = 1, 7 do
        bars[i] = H.new("Frame", "Bar" .. i, header, "Lit", {Size = UDim2.fromOffset(2, 4), LayoutOrder = i + 1})
    end
    local label = H.label(body, "Message", "", {tag = "Word", order = 2, wrap = 300})
    local defaultSize = label.TextSize
    local function place()
        -- bottom left with a mouse or gamepad; on touch the thumbstick is there, so between the crosshair and the gun
        local small = UserInputService.TouchEnabled or workspace.CurrentCamera.ViewportSize.Y < 450
        header.Visible = not small
        if small then
            plate.Size = UDim2.fromOffset(204, 0)
            label:FindFirstChildOfClass("UISizeConstraint").MaxSize = Vector2.new(178, math.huge)
            label.TextSize = 15
            plate.AnchorPoint, plate.Position = Vector2.new(0.5, 1), UDim2.new(0.5, -44, 1, if aboard() then -24 else -106)
        else
            label.TextSize = defaultSize
            plate.Size = UDim2.fromOffset(330, 0)
            label:FindFirstChildOfClass("UISizeConstraint").MaxSize = Vector2.new(300, math.huge)
            local tracker = (if aboard() then 125 else 190) * Marker.scale(workspace.CurrentCamera.ViewportSize) -- above your card, or the tracker (Outpost/Tracker)
            plate.AnchorPoint, plate.Position = Vector2.new(0, 1), UDim2.new(0, 28, 1, -24 - tracker)
        end
    end
    H.onInputChanged(place)
    local generation = 0
    showNotice = function(message, line, lane) -- line, lane: what is said with it (RadioLines)
        if type(message) ~= "string" or message == "" then return end
        generation += 1
        local token = generation
        if not player:GetAttribute("Menu") then require(script.Parent:WaitForChild("Outpost"):WaitForChild("UiSound")).play("Radio") end -- in a shop the refusal has its own
        local spoken = RadioLines.get(line)
        from.Text = RadioLines.WHO[if spoken then spoken.who else "Watch"].title
        Radio.say(line, lane)
        label.Text = string.sub(message, 1, 180)
        label.MaxVisibleGraphemes = 0
        place()
        plate.Visible = true
        local began, length = os.clock(), utf8.len(label.Text) or #label.Text
        while generation == token do
            local t = os.clock() - began
            local typing = t * 60 < length
            local talking = typing or (spoken ~= nil and Radio.talking())
            label.MaxVisibleGraphemes = if typing then math.floor(t * 60) else -1
            for i, bar in bars do
                bar.Size = UDim2.fromOffset(2, if talking then 4 + 9 * math.abs(math.sin(t * 17 + i * 1.9)) else 3)
            end
            if t > 3.5 + length / 60 and not (talking and t < 12) then
                plate.Visible = false
                return
            end
            task.wait()
        end
    end
    noticeRemote.OnClientEvent:Connect(showNotice)
    -- two that only you need, so the server doesn't send them
    local warned = -math.huge
    player:GetAttributeChangedSignal("Vitals"):Connect(function()
        if os.clock() - warned > 40 then
            warned = os.clock()
            showNotice("Your vitals are dropping. Get to cover!", "Hurt")
        end
    end)
    local mission = ReplicatedStorage:WaitForChild("GameState")
    local coming = false
    mission:GetAttributeChangedSignal("PickupIn"):Connect(function()
        local left = mission:GetAttribute("PickupIn")
        if coming and not left and mission:GetAttribute("PickupAt") and not aboard() then
            showNotice("Your ship is on the ground. Get aboard!", "Landed")
        end
        coming = left ~= nil
    end)
end)

section("Mission Result", function()
    local scrimGui = H.screen("ResultScrim", 19, Enum.ScreenInsets.None, sheet)
    local scrim = H.new("TextButton", "Scrim", scrimGui, "Scrim", {Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false})
    local gui = H.screen("MissionResult", 61, Enum.ScreenInsets.CoreUISafeInsets, sheet)
    local root = H.new("Frame", "Root", gui, "Layout", {Size = UDim2.fromScale(1, 1)})
    local panel = H.new("Frame", "Panel", root, "Layout", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false})
    H.consoleScale(panel) -- the panel itself: scaling a root as big as the screen pushes everything off it
    local card = require(script.Parent:WaitForChild("Outpost"):WaitForChild("ResultCard"))(panel)
    local close = H.button(card.foot, "Close", {text = "CONTINUE", tag = "PrimaryButton", height = 46, key = Enum.KeyCode.K, gamepad = Enum.KeyCode.ButtonB, onPress = function() if resultDialog then resultDialog.close() end end})
    close.AnchorPoint, close.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
    local function resize()
        if root.AbsoluteSize.Y > 0 then card.fit(root.AbsoluteSize) end
    end
    root:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
    resultDialog = H.dialog(panel, {scrim = scrim, first = close, freeze = true})

    -- a result that arrived before we were back aboard. It shows over the black screen on the way back (ShipLight, order 60): something to read
    local waiting
    local function show()
        task.wait(0.1)
        local r = waiting
        if not r or not aboard() or not player.Character then return end
        waiting = nil
        resize()
        resultDialog.open()
        card.show(r)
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
