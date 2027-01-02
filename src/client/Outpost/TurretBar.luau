--!strict
-- The bar over a turret: its name, its health in the HUD's own pieces, and under it a thin line with the power it has left. Cyan, amber from
-- half, red for the last quarter. Further off only the bar stays. Turret.client says how it is doing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Look = require(Shared:WaitForChild("Config"):WaitForChild("Look"))
local TurretRules = require(Shared:WaitForChild("Rules"):WaitForChild("TurretRules"))
local Marker = require(Shared.Rules:WaitForChild("Marker"))
local Holo = require(script.Parent:WaitForChild("Holo"))

local PALE, DARK = Look.IVORY, Look.INK
local COLORS = { good = Holo.CYAN, worn = Holo.HEAT, bad = Look.RED }
local FAR, CLOSE = 120, 50 -- studs: it shows, and its words do
local WIDE = 170

-- up: how high over the ground it goes. Returns show(share, power left as a share), nil to hide it.
return function(body: BasePart, kind: string, up: number): (share: number?, power: number?) -> ()
	local gui = Instance.new("BillboardGui")
	gui.Name, gui.Adornee, gui.LightInfluence, gui.ResetOnSpawn, gui.Enabled = "TurretBar", body, 0, false, false -- not AlwaysOnTop: walls hide it
	gui.StudsOffsetWorldSpace, gui.MaxDistance = Vector3.new(0, up - body.Size.Y / 2, 0), FAR
	gui.Brightness = 2
	local frame, scale = Instance.new("Frame"), Instance.new("UIScale")
	frame.AnchorPoint, frame.Position, frame.Size, frame.BackgroundTransparency, frame.Parent = Vector2.one / 2, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(WIDE, 36), 1, gui
	scale.Parent = frame
	Holo.haze(frame, 0.3)
	local function text(size: number, side: number): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency, l.FontFace, l.TextSize, l.TextColor3, l.TextStrokeTransparency, l.TextStrokeColor3 = 1, Fonts.display(), size, PALE, 0.5, DARK
		l.Size, l.TextXAlignment, l.Parent = UDim2.new(1, 0, 0, 16), if side < 0 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right, frame
		return l
	end
	local name, number = text(15, -1), text(16, 1)
	name.Text = TurretRules.KINDS[kind].title:upper()
	local row = Instance.new("Frame")
	row.BackgroundTransparency, row.Position, row.Size, row.Parent = 1, UDim2.fromOffset(0, 18), UDim2.new(1, 0, 0, 10), frame
	local bar = Holo.bar(row, 12, WIDE, 10)
	local power = Instance.new("Frame")
	power.BorderSizePixel, power.Position, power.Parent = 0, UDim2.fromOffset(0, 32), frame
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	body.Destroying:Once(function()
		gui:Destroy()
	end)

	local last = -1
	return function(share, left)
		local camera = Workspace.CurrentCamera
		if not share or not camera then
			gui.Enabled = false
			return
		end
		gui.Enabled = true
		local close = (camera.CFrame.Position - body.Position).Magnitude < CLOSE
		local size = Marker.sign(camera.ViewportSize) * (if close then 1 else 0.7)
		if scale.Scale ~= size then
			scale.Scale, gui.Size = size, UDim2.fromOffset((WIDE + 60) * size, 90 * size)
		end
		name.Visible, number.Visible, power.Visible = close, close, close and left ~= nil
		if left then
			power.Size, power.BackgroundColor3 = UDim2.new(math.clamp(left, 0, 1), 0, 0, 2), PALE
		end
		if share ~= last then
			last = share
			local color = COLORS[TurretRules.mood(share)]
			bar(share, color)
			number.Text, number.TextColor3 = `{math.ceil(share * 100)}%`, color
		end
	end
end
