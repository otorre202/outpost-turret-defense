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
local startRemote = remotes:WaitForChild("StartWave")
local pauseRemote = remotes:WaitForChild("SetPaused")
local restartRemote = remotes:WaitForChild("RestartRun")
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

-- Tense outpost instrumentation: loud glass, cool steel and luminous amber; glowing edges and shaded buttons.
-- Palette: midnight blue steel surfaces and ice-white type, amber warning/action light, brass salvage and red breach alerts.
local C = {
    Surface = Color3.fromRGB(15, 27, 43), SurfaceRaised = Color3.fromRGB(27, 43, 61),
    SurfaceSunken = Color3.fromRGB(8, 17, 29), Text = Color3.fromRGB(239, 245, 249),
    TextMuted = Color3.fromRGB(172, 195, 210), Accent = Color3.fromRGB(255, 185, 72),
    AccentStrong = Color3.fromRGB(224, 144, 45), OnAccent = Color3.fromRGB(30, 21, 12),
    Secondary = Color3.fromRGB(43, 61, 80), Positive = Color3.fromRGB(154, 222, 191),
    Danger = Color3.fromRGB(255, 103, 91), Highlight = Color3.fromRGB(255, 211, 105),
    Edge = Color3.fromRGB(102, 146, 174), Shadow = Color3.fromRGB(4, 10, 18),
}
C.FontDisplay = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
C.FontBody = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Regular)
C.Radius = UDim.new(0, 8)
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
    glow(r, "$Edge")
    H.pad(r, "$PadSm")
    return r
end
H.rule(sheet, ".Layout", {BackgroundTransparency = 1, BorderSizePixel = 0})
local rootRule = H.rule(sheet, ".HudRoot", {BackgroundTransparency = 1, BorderSizePixel = 0})
H.pad(rootRule, "$Pad")
surface(".Panel")
surface(".Chip")
surface(".Card")
local sunken = H.rule(sheet, ".Track", {BackgroundColor3 = "$SurfaceSunken", BackgroundTransparency = 0, BorderSizePixel = 0})
round(sunken)
edge(sunken, "$Edge", 1)
local fill = H.rule(sheet, ".HealthFill", {BackgroundColor3 = "$Positive", BackgroundTransparency = 0, BorderSizePixel = 0})
round(fill)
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
local primary = buttonStyle(".PrimaryButton", "$Accent", "$OnAccent")
H.rule(primary, "> .Hint", {TextColor3 = "$OnAccent", BackgroundColor3 = "$AccentStrong", BackgroundTransparency = 0}, 3)
H.rule(sheet, ".Scrim", {BackgroundColor3 = "$Shadow", BackgroundTransparency = 0.25, BorderSizePixel = 0, TextTransparency = 1})
local scrollRule = H.rule(sheet, ".Scroll", {BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarImageColor3 = "$Edge", ScrollBarThickness = 4})
H.pad(scrollRule, "$PadSm")

local updateHud, showNotice, updateResult, toggleUpgrades, startButton
local hudRoot, salvageValue, waveValue, pointsValue, healthValue, healthFill, phaseLabel
local resultDialog, resultWave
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
    return type(value) == "string" and value or "Intermission"
end

section("Battle HUD", function()
    local gui = H.screen("OutpostHUD", 5, Enum.ScreenInsets.CoreUISafeInsets, sheet)
    hudRoot = H.new("Frame", "Root", gui, "HudRoot", {Size = UDim2.fromScale(1, 1)})
    H.consoleScale(hudRoot)
    local left = H.new("Frame", "LeftStack", hudRoot, "Layout", {Size = UDim2.new(0.48, 0, 1, 0)})
    local leftLayout = H.list(left, false, 12)
    leftLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
    local underBar = H.new("Frame", "UnderBar", left, "Layout", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1})
    H.list(underBar, false, 12)
    local right = H.new("Frame", "RightStack", hudRoot, "Layout", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.48, 0, 1, 0)})
    local rightLayout = H.list(right, false, 12)
    rightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
    local underRight = H.new("Frame", "UnderBarRight", right, "Layout", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1})
    local underRightList = H.list(underRight, false, 12)
    underRightList.HorizontalAlignment = Enum.HorizontalAlignment.Right
    local strip = H.topBar(sheet, underBar, {displayOrder = 6, underBarRight = underRight})
    local salvageChip
    salvageChip, salvageValue = H.chip(strip.row, "Salvage", {icon = "circle-dollar-sign", text = "0", order = 1})
    salvageValue:AddTag("Gold")
    local pointsChip
    pointsChip, pointsValue = H.chip(strip.row, "Points", {icon = "star", text = "0 PTS", order = 2})
    local waveChip
    waveChip, waveValue = H.chip(strip.row, "Wave", {icon = "flag", text = "WAVE 0", order = 3})
    local health = H.new("Frame", "Outpost", left, "Card", {Size = UDim2.fromOffset(190, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2})
    local healthLimit = Instance.new("UISizeConstraint")
    healthLimit.MaxSize = Vector2.new(220, math.huge)
    healthLimit.Parent = health
    H.list(health, false, 6)
    local top = H.new("Frame", "HealthHeader", health, "Layout", {Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 1})
    local title = H.label(top, "Label", "OUTPOST", {tag = "Muted"})
    title.Position = UDim2.fromOffset(0, 0)
    healthValue = H.label(top, "Health", "100 / 100", {tag = "Word"})
    healthValue.AnchorPoint = Vector2.new(1, 0)
    healthValue.Position = UDim2.fromScale(1, 0)
    local track = H.new("Frame", "HealthTrack", health, "Track", {Size = UDim2.new(1, 0, 0, 9), LayoutOrder = 2})
    healthFill = H.new("Frame", "Fill", track, "HealthFill", {Size = UDim2.fromScale(1, 1)})
    phaseLabel = H.label(left, "Phase", "NEXT WAVE IN 0s", {tag = "Word", order = 3, wrap = 190})
    phaseLabel:AddTag("Card")
    local upgradeButton, _, upgradeWord = H.button(right, "OpenUpgrades", {text = "Upgrades", icon = "gear", tag = "PrimaryButton", height = 44, key = Enum.KeyCode.M, gamepad = Enum.KeyCode.DPadUp, onPress = function() if toggleUpgrades then toggleUpgrades() end end})
    upgradeButton.LayoutOrder = 2
    -- Doubles as "Play again" after a defeat, so closing the defeat panel never strands the player.
    local button, _, startWord = H.button(right, "StartWave", {text = "Start Wave", icon = "play-large", tag = "PrimaryButton", height = 44, key = Enum.KeyCode.N, onPress = function() (if phase() == "Defeat" then restartRemote else startRemote):FireServer() end})
    startButton = button
    startButton.LayoutOrder = 3
    local pauseButton = H.button(strip.row, "Pause", {text = "Pause", icon = "pause-large", tag = "QuietButton", height = 44, key = Enum.KeyCode.P, gamepad = Enum.KeyCode.DPadDown, onPress = togglePause})
    pauseButton.LayoutOrder = 51
    H.keepClearOfTouch(health, function(over) top.Visible = not over end)
    H.keepClearOfTouch(phaseLabel, function(over) phaseLabel.Visible = not over end)
    H.keepClearOfTouch(upgradeButton, function(over) if upgradeWord then upgradeWord.Visible = not over end end)
    updateHud = function()
        local wave = math.max(0, math.floor(num("Wave", 0)))
        local current = math.max(0, num("OutpostHealth", 100))
        local maximum = math.max(1, num("OutpostMaxHealth", 100))
        local salvage = pnum("Points", 0)
        waveValue.Text = "WAVE " .. wave
        salvageValue.Text = tostring(math.floor(salvage))
        if startButton then
            local aboard = player:GetAttribute("Aboard") == true
            startButton.Visible = (phase() ~= "Wave" or aboard) and state:GetAttribute("Paused") ~= true
            upgradeButton.Visible = phase() == "Intermission" or phase() == "Tutorial" -- nothing can be bought in a wave or after a defeat
            if startWord then startWord.Text = if phase() == "Defeat" then "Play again" elseif aboard then "Deploy" else "Start Wave" end
        end
        pointsValue.Text = tostring(math.floor(pnum("Score", 0))) .. " SCORE"
        healthValue.Text = string.format("%d / %d", math.ceil(current), math.ceil(maximum))
        TweenService:Create(healthFill, TweenInfo.new(0.2), {Size = UDim2.fromScale(math.clamp(current / maximum, 0, 1), 1)}):Play()
        local currentPhase = phase()
        if player:GetAttribute("Aboard") == true and currentPhase ~= "Defeat" then
            phaseLabel.Text = "ABOARD THE LONG WATCH - PRESS DEPLOY"
        elseif currentPhase == "Intermission" then
            phaseLabel.Text = "WAVE " .. (wave + 1) .. " READY - PRESS START"
        elseif currentPhase == "Tutorial" then
            phaseLabel.Text = "TUTORIAL WAVE READY - PRESS START"
        elseif currentPhase == "Defeat" then
            phaseLabel.Text = "OUTPOST LOST"
        elseif state:GetAttribute("TutorialActive") == true then
            phaseLabel.Text = "TUTORIAL WAVE"
        else
            local left = math.max(0, math.floor(num("WaveTimeLeft", 0)))
            phaseLabel.Text = string.format("WAVE %d  |  %d:%02d", wave, left // 60, left % 60)
        end
    end
    updateHud()
    for _, name in ipairs({"Wave", "OutpostHealth", "OutpostMaxHealth", "Phase", "WaveTimeLeft", "TutorialActive"}) do
        state:GetAttributeChangedSignal(name):Connect(updateHud)
    end
    player:GetAttributeChangedSignal("Points"):Connect(updateHud)
    player:GetAttributeChangedSignal("Score"):Connect(updateHud)
    player:GetAttributeChangedSignal("Aboard"):Connect(updateHud)
    state:GetAttributeChangedSignal("Paused"):Connect(updateHud)
end)

section("Upgrade Menu", function()
    local scrimGui = H.screen("UpgradeScrim", 29, Enum.ScreenInsets.None, sheet)
    local scrim = H.new("TextButton", "Scrim", scrimGui, "Scrim", {Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false})
    local gui = H.screen("UpgradeMenu", 30, Enum.ScreenInsets.CoreUISafeInsets, sheet)
    local root = H.new("Frame", "Root", gui, "Layout", {Size = UDim2.fromScale(1, 1)})
    H.consoleScale(root)
    local panel = H.new("Frame", "Panel", root, "Panel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(400, 220), Visible = false})
    H.list(panel, false, 12)
    local header = H.new("Frame", "Header", panel, "Layout", {Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 1})
    local title = H.label(header, "Title", "WEAPON UPGRADES", {tag = "Title"})
    title.Position = UDim2.new(0, 0, 0.5, 0)
    title.AnchorPoint = Vector2.new(0, 0.5)
    local dialog
    local close = H.button(header, "Close", {icon = "x", tag = "QuietButton", height = 44, key = Enum.KeyCode.M, gamepad = Enum.KeyCode.ButtonB, onPress = function() if dialog then dialog.close() end end})
    close.AnchorPoint = Vector2.new(1, 0.5)
    close.Position = UDim2.new(1, 0, 0.5, 0)
    local scroll = H.new("ScrollingFrame", "Content", panel, "Scroll", {Size = UDim2.new(1, 0, 0, 150), LayoutOrder = 2, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar})
    local list = H.list(scroll, false, 12)
    local damageButton, _, damageWord = H.button(scroll, "Damage", {text = "Damage  Lv 0  |  100 points", icon = "crosshairs", tag = "PrimaryButton", height = 44, onPress = function() damageRemote:FireServer() end})
    damageButton.LayoutOrder = 1
    local fireButton, _, fireWord = H.button(scroll, "FireRate", {text = "Fire rate  Lv 0  |  100 points", icon = "lightning-bolt", tag = "PrimaryButton", height = 44, onPress = function() fireRateRemote:FireServer() end})
    fireButton.LayoutOrder = 2
    local ammoButton, _, ammoWord = H.button(scroll, "Ammo", {text = "Max ammo  Lv 0  |  80 points", icon = "cube", tag = "PrimaryButton", height = 44, onPress = function() ammoRemote:FireServer() end})
    ammoButton.LayoutOrder = 3
    local reloadButton, _, reloadWord = H.button(scroll, "ReloadSpeed", {text = "Reload speed  Lv 0  |  80 points", icon = "arrow-rotate-right", tag = "PrimaryButton", height = 44, onPress = function() reloadRemote:FireServer() end})
    reloadButton.LayoutOrder = 4
    local balance = H.label(scroll, "Balance", "POINTS  0", {tag = "Gold", order = 0}) -- first, so a short phone screen shows it without scrolling
    for _, row in {damageButton, fireButton, ammoButton, reloadButton} do -- equal-width rows
        row.AutomaticSize = Enum.AutomaticSize.None
        row.Size = UDim2.new(1, 0, 0, 44)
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
    local function updateUpgrades()
        local salvage = pnum("Points", 0)
        damageWord.Text = "Damage  Lv " .. math.floor(pnum("DamageLevel", 0)) .. "  |  " .. math.floor(pnum("DamageCost", 100)) .. " points"
        fireWord.Text = "Fire rate  Lv " .. math.floor(pnum("FireRateLevel", 0)) .. "  |  " .. math.floor(pnum("FireRateCost", 100)) .. " points"
        ammoWord.Text = "Max ammo  Lv " .. math.floor(pnum("AmmoLevel", 0)) .. "  |  " .. math.floor(pnum("AmmoCost", 80)) .. " points"
        reloadWord.Text = "Reload speed  Lv " .. math.floor(pnum("ReloadLevel", 0)) .. "  |  " .. math.floor(pnum("ReloadCost", 80)) .. " points"
        balance.Text = "POINTS  " .. math.floor(salvage)
        resize()
    end
    root:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
    list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(resize)
    for _, name in ipairs({"DamageLevel", "DamageCost", "FireRateLevel", "FireRateCost", "AmmoLevel", "AmmoCost", "ReloadLevel", "ReloadCost", "Points"}) do player:GetAttributeChangedSignal(name):Connect(updateUpgrades) end
    dialog = H.dialog(panel, {scrim = scrim, first = damageButton, freeze = true, onOpen = function()
        -- Free the mouse so the player can click upgrade buttons while seated at the turret (its first-person camera locks the cursor).
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        UserInputService.MouseIconEnabled = true
    end, onClose = function()
        -- GunClient's Phase/Paused-driven applyInputMode() is the sole authority
        -- on mouse lock now -- it already holds the correct state (free during
        -- Intermission/Defeat, locked during an active Wave) independent of
        -- whether this dialog happens to be open. Forcing a relock here on every
        -- close used to fight that: closing the shop mid-Intermission would
        -- immediately re-lock and hide the mouse even though Start Wave should
        -- still be clickable.
    end})
    toggleUpgrades = function()
        if phase() == "Defeat" then return end
        if dialog.isOpen() then
            dialog.close()
        else
            updateUpgrades()
            dialog.open()
            local scale = Instance.new("UIScale")
            scale.Scale = 0.96
            scale.Parent = panel
            TweenService:Create(scale, TweenInfo.new(0.18), {Scale = 1}):Play()
            task.delay(0.25, function() scale:Destroy() end)
        end
    end
    state:GetAttributeChangedSignal("Phase"):Connect(function() if phase() == "Defeat" and dialog.isOpen() then dialog.close() end end)
    -- The Weaponsmith's bench on the ship opens the same menu.
    game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
        local station = prompt.Parent
        if not station or station.Name ~= "Gunsmith" or not station:HasTag("ShipStation") then return end
        if phase() == "Intermission" or phase() == "Tutorial" then
            toggleUpgrades()
        elseif showNotice then
            showNotice("Upgrades open between waves")
        end
    end)
    updateUpgrades()
end)

section("Point Feedback", function()
    local gui = H.screen("PointFeedback", 14, Enum.ScreenInsets.CoreUISafeInsets, sheet)
    local root = H.new("Frame", "Root", gui, "HudRoot", {Size = UDim2.fromScale(1, 1)})
    H.consoleScale(root)
    local feed = H.new("Frame", "Feed", root, "Layout", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 70), Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY})
    local layout = H.list(feed, false, 8)
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
    local serial = 0
    local active = {}
    H.keepClearOfTouch(feed, function(over) feed.Visible = not over end)
    pointsRemote.OnClientEvent:Connect(function(amount, kind)
        if type(amount) ~= "number" or amount <= 0 then return end
        serial += 1
        local caption = kind == "Kill" and "KILL BONUS" or "HIT"
        local card = H.new("Frame", "Point", feed, "Card", {Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = -serial})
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

section("Enemy Health", function()
    local gui = H.screen("EnemyHealth", 12, Enum.ScreenInsets.CoreUISafeInsets, sheet)
    local root = H.new("Frame", "Root", gui, "HudRoot", {Size = UDim2.fromScale(1, 1)})
    local card = H.new("Frame", "Target", root, "Card", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 64), Size = UDim2.fromOffset(200, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false})
    H.list(card, false, 6)
    local top = H.new("Frame", "Top", card, "Layout", {Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 1})
    H.label(top, "Name", "ROBOT", {tag = "Muted"})
    local amountLabel = H.label(top, "Amount", "0 / 0", {tag = "Word"})
    amountLabel.AnchorPoint = Vector2.new(1, 0)
    amountLabel.Position = UDim2.fromScale(1, 0)
    local track = H.new("Frame", "Track", card, "Track", {Size = UDim2.new(1, 0, 0, 9), LayoutOrder = 2})
    local fill = H.new("Frame", "Fill", track, "HealthFill", {Size = UDim2.fromScale(1, 1)})
    local serial = 0
    enemyRemote.OnClientEvent:Connect(function(enemyName, health, maxHealth, damage)
        if type(health) ~= "number" or type(maxHealth) ~= "number" or maxHealth <= 0 then return end
        serial += 1
        local token = serial
        health = math.max(0, health)
        amountLabel.Text = math.ceil(health) .. " / " .. math.ceil(maxHealth)
        card.Visible = true
        TweenService:Create(fill, TweenInfo.new(0.18), {Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1)}):Play()
        task.delay(2.5, function()
            if serial == token then card.Visible = false end
        end)
    end)
end)

section("Pause", function()
    local scrimGui = H.screen("PauseScrim", 39, Enum.ScreenInsets.None, sheet)
    local scrim = H.new("TextButton", "Scrim", scrimGui, "Scrim", {Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false})
    local gui = H.screen("PauseMenu", 40, Enum.ScreenInsets.CoreUISafeInsets, sheet)
    local root = H.new("Frame", "Root", gui, "Layout", {Size = UDim2.fromScale(1, 1)})
    H.consoleScale(root)
    local panel = H.new("Frame", "Panel", root, "Panel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false})
    local limit = Instance.new("UISizeConstraint")
    limit.MaxSize = Vector2.new(300, math.huge)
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
    local body = H.label(panel, "Body", "The match is frozen for everyone.", {tag = "Word", order = 2, wrap = 270})
    local resume = H.button(panel, "Resume", {text = "Resume", icon = "play-large", tag = "PrimaryButton", height = 44, key = Enum.KeyCode.P, onPress = function() pauseRemote:FireServer(false) end})
    resume.LayoutOrder = 3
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
        local paused = state:GetAttribute("Paused") == true and phase() ~= "Defeat"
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

section("Notices", function()
    local gui = H.screen("OutpostNotices", 15, Enum.ScreenInsets.CoreUISafeInsets, sheet)
    local root = H.new("Frame", "Root", gui, "HudRoot", {Size = UDim2.fromScale(1, 1)})
    H.consoleScale(root)
    local toast = H.new("Frame", "Notice", root, "Card", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, Visible = false})
    local label = H.label(toast, "Message", "", {tag = "Word", wrap = 260})
    local generation = 0
    showNotice = function(message)
        if type(message) ~= "string" or message == "" then return end
        generation += 1
        local token = generation
        label.Text = string.sub(message, 1, 180)
        toast.Visible = true
        task.delay(3, function()
            if generation == token then toast.Visible = false end
        end)
    end
    noticeRemote.OnClientEvent:Connect(showNotice)
end)

section("Defeat", function()
    local scrimGui = H.screen("DefeatScrim", 19, Enum.ScreenInsets.None, sheet)
    local scrim = H.new("TextButton", "Scrim", scrimGui, "Scrim", {Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false})
    local gui = H.screen("Defeat", 20, Enum.ScreenInsets.CoreUISafeInsets, sheet)
    local root = H.new("Frame", "Root", gui, "Layout", {Size = UDim2.fromScale(1, 1)})
    H.consoleScale(root)
    local panel = H.new("Frame", "Panel", root, "Panel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(340, 160), Visible = false})
    local list = H.list(panel, false, 12)
    local header = H.new("Frame", "Header", panel, "Layout", {Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 1})
    local title = H.label(header, "Title", "OUTPOST LOST", {tag = "Title"})
    title.Position = UDim2.new(0, 0, 0.5, 0)
    title.AnchorPoint = Vector2.new(0, 0.5)
    local close
    close = H.button(header, "Close", {icon = "x", tag = "QuietButton", height = 44, key = Enum.KeyCode.K, gamepad = Enum.KeyCode.ButtonB, onPress = function() if resultDialog then resultDialog.close() end end})
    close.AnchorPoint = Vector2.new(1, 0.5)
    close.Position = UDim2.new(1, 0, 0.5, 0)
    local scroll = H.new("ScrollingFrame", "Content", panel, "Scroll", {Size = UDim2.new(1, 0, 0, 70), LayoutOrder = 2, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar})
    local contentList = H.list(scroll, false, 8)
    local subtitle = H.label(scroll, "Subtitle", "The outpost has fallen.", {tag = "Word", order = 1, wrap = 280})
    resultWave = H.label(scroll, "FinalWave", "FINAL WAVE  0", {tag = "Gold", order = 2})
    local again = H.button(scroll, "PlayAgain", {text = "Play again", icon = "play-large", tag = "PrimaryButton", height = 44, key = Enum.KeyCode.U, onPress = function() restartRemote:FireServer() end})
    again.LayoutOrder = 3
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
    updateResult = function()
        resultWave.Text = "FINAL WAVE  " .. tostring(math.max(0, math.floor(num("Wave", 0))))
        if phase() == "Defeat" then
            if not resultDialog.isOpen() then
                UserInputService.MouseBehavior = Enum.MouseBehavior.Default
                UserInputService.MouseIconEnabled = true
                resize()
                resultDialog.open()
                local scale = Instance.new("UIScale")
                scale.Scale = 0.96
                scale.Parent = panel
                TweenService:Create(scale, TweenInfo.new(0.18), {Scale = 1}):Play()
                task.delay(0.25, function() scale:Destroy() end)
            end
        elseif resultDialog.isOpen() then
            resultDialog.close()
            panel.Visible = false
        end
    end
    state:GetAttributeChangedSignal("Phase"):Connect(updateResult)
    state:GetAttributeChangedSignal("Wave"):Connect(function()
        resultWave.Text = "FINAL WAVE  " .. tostring(math.max(0, math.floor(num("Wave", 0))))
    end)
    resize()
    updateResult()
end)
