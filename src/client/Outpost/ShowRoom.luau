--!strict
-- What the ship's rooms say and light (TurretBay, ArmoryHall, HonorHall, ShipLife): small glass screens, lamps and words.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fonts = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Fonts"))

local ShowRoom = {}
local V, RGB = Vector3.new, Color3.fromRGB
ShowRoom.CYAN, ShowRoom.PALE, ShowRoom.GOLD, ShowRoom.GREEN = RGB(70, 225, 255), RGB(239, 245, 249), RGB(255, 190, 72), RGB(120, 230, 165)
ShowRoom.DARK, ShowRoom.GLASS = RGB(30, 36, 43), RGB(6, 18, 30)
ShowRoom.DISPLAY = Fonts.display()
ShowRoom.BODY = Fonts.body(Enum.FontWeight.Bold)

function ShowRoom.new(room: Instance, origin: CFrame)
	local kit = {}
	function kit.part(name: string, size: Vector3, at: CFrame, color: Color3): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, origin * at, color, Enum.Material.Metal
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Parent = room
		return p
	end
	function kit.text(parent: Instance, words: string, font: Font, size: number, color: Color3, at: UDim2, room_: UDim2): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency, t.Text, t.FontFace, t.TextSize, t.TextColor3 = 1, words, font, size, color
		t.Position, t.Size, t.TextXAlignment, t.TextYAlignment, t.TextWrapped, t.Parent = at, room_, Enum.TextXAlignment.Left, Enum.TextYAlignment.Top, true, parent
		return t
	end
	function kit.light(kind: string, at: CFrame, color: Color3, range: number, bright: number, angle: number?): Light
		local p = kit.part("Light", V(0.2, 0.2, 0.2), at, ShowRoom.DARK)
		p.Transparency = 1
		local l = Instance.new(kind) :: any
		l.Color, l.Range, l.Brightness = color, range, bright
		if angle then
			l.Angle, l.Face = angle, Enum.NormalId.Front
		end
		l.Parent = p
		return l
	end
	-- What a screen shows, just in front of it. to: where it looks. px: to a stud.
	function kit.glass(at: Vector3, to: Vector3, wide: number, tall: number, px: number): Frame
		local p = kit.part("Glass", V(wide, tall, 0.02), CFrame.lookAlong(at, to) * CFrame.new(0, 0, -0.035), ShowRoom.GLASS)
		p.Transparency = 1
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.LightInfluence, gui.Brightness, gui.SizingMode, gui.PixelsPerStud, gui.MaxDistance, gui.Parent = Enum.NormalId.Front, 0, 1.5, Enum.SurfaceGuiSizingMode.PixelsPerStud, px, 70, p
		local back = Instance.new("Frame")
		back.Size, back.BorderSizePixel, back.BackgroundColor3, back.ClipsDescendants, back.Parent = UDim2.fromScale(1, 1), 0, ShowRoom.GLASS, true, gui
		return back
	end
	return kit
end

return ShowRoom
