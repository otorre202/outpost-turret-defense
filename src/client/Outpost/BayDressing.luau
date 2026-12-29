--!strict
-- Client set dressing. All parts share the ship's lifetime and never affect movement.
local Plan = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("BayPlan"))
local Dressing = {}
local PhaseRules = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("PhaseRules"))
local Fonts = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Fonts"))
local V, RGB = Vector3.new, Color3.fromRGB
local STEEL, DARK, GOLD = RGB(102,111,120), RGB(32,39,47), RGB(203,135,40)
local ICE, READY, HOT = RGB(65,166,193), RGB(96,212,159), RGB(255,146,41)
local SHUT = RGB(255,58,44) -- you can't take this one: red, and a word for who can't tell red from green

local function label(p: BasePart, text: string, color: Color3, face: Enum.NormalId): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face, gui.LightInfluence, gui.Brightness = "Marking", face, 0.12, 1.05
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 52
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.FontFace, l.TextScaled = 1, Fonts.display(), true
	l.Size, l.Position = UDim2.fromScale(0.9,0.76), UDim2.fromScale(0.05,0.12)
	l.Text, l.TextColor3, l.Parent = text, color, gui
	gui.Parent = p
	return l
end

-- DoorDecals includes a baked 03. The carrier plate stays with the moving hatch.
function Dressing.number(pod: Instance, index: number)
	local decal = pod:FindFirstChild("DoorDecals",true)
	if not decal or not decal:IsA("BasePart") or decal:FindFirstChild("Marking") then return end
	decal.Transparency = 1
	local l = label(decal, ("DROP POD\n0%d"):format(index), RGB(233,226,202), Enum.NormalId.Front)
	l.Position, l.Size = UDim2.fromScale(0.06,0.09), UDim2.fromScale(0.88,0.23)
end

function Dressing.install(ship: Model, room: Model, steps: {(number, number) -> ()}, low: boolean)
	local origin = ship:GetPivot()
	local frame = origin -- what part, rod and cylinder measure from
	local function part(name: string, at: Vector3, size: Vector3, color: Color3, glow: boolean?): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color = name, size, color
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true,false,false,false,false
		p.Material = if glow then Enum.Material.Neon else Enum.Material.Metal
		p.CFrame, p.Parent = frame * CFrame.new(at), room
		return p
	end
	local function rod(name: string, a: Vector3, b: Vector3, width: number, color: Color3): Part
		local p = part(name,(a+b)/2,V(width,width,(a-b).Magnitude),color)
		p.CFrame = frame * CFrame.lookAt((a+b)/2,b)
		return p
	end
	local function cylinder(name: string, at: Vector3, diameter: number, height: number, color: Color3): Part
		local p = part(name,at,V(height,diameter,diameter),color)
		p.Shape = Enum.PartType.Cylinder
		p.CFrame *= CFrame.Angles(0,0,math.pi/2)
		return p
	end

	-- Keep warm pools at the worktops, neutral keys on the two capsule faces.
	local house: {[Light]: number} = {}
	for _,p in ship:GetDescendants() do
		if not p:IsA("BasePart") then continue end
		local at = origin:PointToObjectSpace(p.Position)
		local x = math.abs(at.X)
		if p.Parent == ship:FindFirstChild("Props") and at.X < -22 and math.abs(at.Z+1.5)<1 then
			p.CFrame += origin:VectorToWorldSpace(V(0,0,4.5))
		elseif p.Parent == ship:FindFirstChild("Emissive_Trim") then
			if p.Name:match("_Cyan$") then p.Color = p.Color:Lerp(RGB(32,72,88),0.46) end
			if p.Name:match("_Lamp$") then p.Color = RGB(184,186,182) end
		end
		local light = p:FindFirstChildWhichIsA("Light")
		if not light then continue end
		if p.Parent == ship:FindFirstChild("Lights") then
			if math.abs(x-6.5)<0.1 then
				light.Color, light.Brightness = RGB(248,238,221), 2.45
			elseif math.abs(x-22.6)<0.1 then
				light.Brightness = 0.91
			elseif math.abs(x-25.2)<0.1 then
				light.Brightness = 1.45
			elseif at.Y<0 then
				light.Brightness = 1.35
			elseif x<1 then
				house[light] = light.Brightness
			end
		elseif p.Parent == ship:FindFirstChild("RoomLights") then
			light.Brightness *= 0.76
		end
	end

	-- Briefing station, recessed controls and a physical projector below the globe.
	local m = Plan.map
	cylinder("Plot pedestal",m+V(0,1.25,0),2.5,2.1,DARK)
	cylinder("Plot bezel",m+V(0,2.25,0),4.75,0.38,STEEL)
	cylinder("Plot glass",m+V(0,2.46,0),4.42,0.08,DARK)
	for i=0,7 do
		local a = math.pi*i/4
		local p = part("Plot controls",m+V(math.sin(a)*2.12,2.53,math.cos(a)*2.12),V(0.59,0.08,0.16),if i==0 then HOT else ICE,true)
		p.CFrame *= CFrame.Angles(0,a,0)
	end
	local console = part("Plot console",m+V(0,2.22,2.34),V(3,0.76,0.32),DARK)
	label(console,"BEACHHEAD   /   LZ",ICE,Enum.NormalId.Back)
	-- Aim a clamped task light at the bench, away from the projection.
	rod("Task lamp",V(28,4.1,-3.6),V(28,6.6,-3.6),0.12,STEEL)
	rod("Task lamp",V(28,6.6,-3.6),V(26.9,6.6,-3.6),0.12,GOLD)
	part("Task shade",V(26.9,6.5,-3.6),V(0.7,0.22,1.25),DARK)
	part("Task lens",V(26.9,6.36,-3.6),V(0.54,0.06,1.08),RGB(240,200,142),true)
	for i=0,2 do
		local pos = V(26.8,4.42,-6.5+i*0.47)
		cylinder("Service cell",pos,0.32,0.71,STEEL)
		cylinder("Cell cap",pos+V(0,0.35,0),0.33,0.12,GOLD)
	end
	-- Low-detail display silhouettes until imported weapons are available.
	local function rack(name: string, z: number, y: number, len: number, h: number, color: Color3, tilt: number?): Part
		local p = part(name,V(-29.06,y,z),V(0.3,h,len),color,color==ICE)
		p.CFrame *= CFrame.Angles(tilt or 0,0,0)
		return p
	end
	rack("Riptide",-3.3,7.8,2.55,0.34,STEEL)
	rack("Rifle stock",-4.8,7.8,0.63,0.23,DARK)
	rack("Rifle heel",-5.08,7.66,0.14,0.52,DARK)
	rack("Rifle grip",-3.94,7.46,0.18,0.53,DARK,0.3)
	rack("Power cell",-3.4,7.45,0.27,0.48,DARK,-0.22)
	rack("Rifle optic",-3.65,8.04,0.32,0.17,DARK)
	rack("Emitter",-1.92,7.8,0.27,0.28,ICE)
	rack("Skipper",-3.45,4.76,1.35,0.39,STEEL)
	rack("Pistol grip",-3.89,4.41,0.29,0.59,DARK,0.28)
	rack("Charge",-2.76,4.76,0.14,0.29,ICE)
	local tube = rack("Breaker",-8,5.95,3.8,0.68,DARK)
	tube.Shape,tube.Size = Enum.PartType.Cylinder,V(3.8,0.68,0.68)
	tube.CFrame *= CFrame.Angles(0,math.pi/2,0)
	for j,z in {-9.83,-6.44,-6.2} do
		local band = rack("Shroud",z,5.95,0.22,0.96,if j==3 then ICE else STEEL)
		band.Shape,band.Size = Enum.PartType.Cylinder,V(0.2,0.91,0.91)
		band.CFrame *= CFrame.Angles(0,math.pi/2,0)
	end
	local optic = rack("Offset optic",-8.2,6.05,0.72,0.3,STEEL)
	optic.CFrame += origin.RightVector*0.43
	for _,z in {-8.8,-7.4} do rack("Handle",z,5.43,0.19,0.54,DARK,0.15) end
	for j=1,5 do
		local pos = V(-29.05,4.16,-9.1+0.52*(j-1))
		cylinder("Reserve",pos,0.37,0.94,STEEL)
		cylinder("Terminal",pos+V(0,0.44,0),0.38,0.11,ICE)
	end
	local suit = game:GetService("StarterPlayer"):FindFirstChild("StarterCharacter")
	local helmet = suit and suit:FindFirstChild("Suit_Head")
	if helmet and helmet:IsA("BasePart") then
		local helmetProp = helmet:Clone()
		for _,child in helmetProp:GetChildren() do
			if not child:IsA("SurfaceAppearance") then child:Destroy() end
		end
		helmetProp.Anchored,helmetProp.CanCollide,helmetProp.CanTouch,helmetProp.CanQuery = true,false,false,false
		helmetProp.CFrame = origin * CFrame.new(-29,7.37,-8)*CFrame.Angles(0,-math.pi/2,0)
		helmetProp.Parent = room
	end
	-- Foreground silhouette against the planet. Keep the orbit cheap on phones.
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local source = assets and assets:FindFirstChild("LongWatchExterior")
	if not low and source and source:IsA("Model") then
		local escort = source:Clone()
		escort.Name = "Escort"
		for _,node in escort:GetChildren() do
			if not node:IsA("BasePart") or node.Name=="Burn" or node.Name:find("Detail") then
				node:Destroy()
			else
				node.Anchored,node.CanCollide,node.CanQuery,node.CanTouch,node.CastShadow = true,false,false,false,false
			end
		end
		escort:ScaleTo(0.029)
		local elapsed = 0
		local function drift(t: number)
			local x = 58 - ((t*1.65+44)%116)
			escort:PivotTo(origin*CFrame.new(x,13.5+math.sin(t*0.09),-69)*CFrame.Angles(0,1.33,-0.07))
		end
		drift(0)
		escort.Parent = room
		table.insert(steps,function(t,dt)
			elapsed += dt
			if elapsed >= 1/24 then
				elapsed = 0
				drift(t)
			end
		end)
	end
	local fill = Instance.new("PointLight")
	fill.Color,fill.Range,fill.Brightness = RGB(249,194,129),13,1.1
	local beacon = part("Deck fill",V(-17.8,6,2),V(0.2,0.2,0.2),HOT)
	beacon.Transparency = 1
	fill.Parent = beacon
	-- A hard light behind each shoulder catches the contours against space.
	local gantries: {(number) -> ()} = {}
	local shut: {[number]: string} = {} -- why a pod can't be taken
	for index = 1,4 do
		local turn,side = Plan.pod(index)
		frame = origin*turn
		local out = frame:VectorToWorldSpace(V(side,0,0))
		local pod = ship:FindFirstChild("Pod"..index,true)
		if pod then Dressing.number(pod,index) end
		local hub = V(side*18,11.8,-17)
		local elbow = V(side*16.9,9.3,-17)
		local spine = part("Loader spine",V(side*18.25,6.72,-17),V(0.77,12.84,1.26),DARK)
		rod("Lift cylinder",hub,elbow,0.76,STEEL)
		rod("Lift ram",hub:Lerp(elbow,0.37),elbow,0.82,GOLD)
		local carriage = part("Retracting jaw",V(side*16.32,9.3,-17),V(1.85,0.56,0.91),STEEL)
		local clamp = part("Clamp",V(side*15.52,9.3,-17),V(0.55,1.48,1.24),GOLD)
		local lens = part("Lock light",V(side*16.25,9.3,-16.53),V(0.75,0.17,0.07),READY,true)
		local status = part("Pod status",V(side*12,1.58,-8.12),V(5.8,1.22,0.36),DARK)
		for _,dx in {-2.5,2.5} do
			part("Sign mount",V(side*12+dx,0.68,-8.12),V(0.24,0.8,0.32),STEEL)
		end
		part("Sign brow",V(side*12,2.23,-8.12),V(5.96,0.1,0.48),STEEL)
		if index > 2 then -- the forward two are painted on the deck
			local plate = part("Deck number",V(side*12,0.03,-5.7),V(1.5,0.05,2.2),DARK)
			plate.Transparency = 1
			plate.CFrame *= CFrame.Angles(0,math.pi/2,0)
			label(plate,"0"..index,RGB(200,205,210),Enum.NormalId.Top)
		end
		local sign = label(status,("0%d    /    READY"):format(index),READY,Enum.NormalId.Back)
		if not low then
			local lamp = Instance.new("PointLight")
			lamp.Color,lamp.Brightness,lamp.Range,lamp.Parent = RGB(146,190,240),1.6,10,clamp
			local hose = Instance.new("Beam")
			local a,b = Instance.new("Attachment"),Instance.new("Attachment")
			a.Parent,b.Parent = spine,clamp
			a.Position,b.Position = V(0,4.4,0),V(0,0.6,0)
			hose.Attachment0,hose.Attachment1,hose.FaceCamera = a,b,true
			hose.Color,hose.Width0,hose.Width1 = ColorSequence.new(DARK),0.16,0.16
			hose.CurveSize0,hose.CurveSize1,hose.Parent = side*1.3,side*2,clamp
		end
		local moving = {[carriage]=carriage.CFrame,[clamp]=clamp.CFrame,[lens]=lens.CFrame}
		local last, said = -2, nil :: string?
		local glows: {[BasePart]: Color3} = {}
		for _,p in if pod then pod:GetDescendants() else {} do
			if p:IsA("BasePart") and p.Material == Enum.Material.Neon then glows[p] = p.Color end
		end
		gantries[index] = function(progress: number)
			local alert = progress >= 0
			local why = if alert then nil else shut[index] -- yours lights up as it goes, whoever holds it
			if progress == last and why == said then return end
			last, said = progress, why
			lens.Color = if alert then HOT elseif why then SHUT else READY
			sign.TextColor3 = lens.Color
			sign.Text = ("0%d    /    %s"):format(index,if alert then "LAUNCH" else why or "READY")
			for p,color in glows do
				p.Color = if why then SHUT else color
			end
			ship:SetAttribute("Shut"..index, why) -- this client's own: ShipLife colours the shield over its pit
			for p,cf in moving do
				p.CFrame = cf + out*(math.max(0,progress)*1.5)
			end
		end
	end
	local function cue()
		local selected = ship:GetAttribute("Launching")
		for i,move in gantries do
			move(if i==selected then (ship:GetAttribute("JawTravel") or 0) else -1)
		end
		for light,normal in house do light.Brightness = normal * (if selected then 0.57 else 1) end
	end
	-- Which of them can you still take? (the server has the last word: DropService.choose)
	local me = game:GetService("Players").LocalPlayer
	local state = game:GetService("ReplicatedStorage"):WaitForChild("GameState")
	local doors: {[number]: Instance} = {}
	local function ask()
		for index,door in doors do
			shut[index] = PhaseRules.shut(state:GetAttribute("Phase") or "Ship", me:GetAttribute("BeenDown") == true, door:GetAttribute("Holder"), me.UserId) :: any
			local prompt = door:FindFirstChildOfClass("ProximityPrompt")
			if prompt then prompt.Enabled = shut[index] == nil end
		end
		cue()
	end
	local function door(d: Instance)
		if d.Name == "DropPod" and d:GetAttribute("Index") then
			doors[d:GetAttribute("Index") :: number] = d
			d:GetAttributeChangedSignal("Holder"):Connect(ask)
			ask()
		end
	end
	ship.ChildAdded:Connect(door)
	for _,d in ship:GetChildren() do door(d) end
	state:GetAttributeChangedSignal("Phase"):Connect(ask)
	me:GetAttributeChangedSignal("BeenDown"):Connect(ask)
	ship:GetAttributeChangedSignal("Launching"):Connect(cue)
	ship:GetAttributeChangedSignal("JawTravel"):Connect(cue)
	cue()
end
return Dressing
