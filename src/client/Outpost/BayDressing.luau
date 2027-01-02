--!strict
-- The four berths on this client: who can take which pod, the clamps and the bridge as one goes, and the escort in the window.
local Plan = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("BayPlan"))
local Dressing = {}
local PhaseRules = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("PhaseRules"))
local Fonts = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Fonts"))
local V, RGB = Vector3.new, Color3.fromRGB
local READY, HOT = RGB(96,212,159), RGB(255,146,41)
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
	local gantries: {(number) -> ()} = {}
	local shut: {[number]: string} = {} -- why a pod can't be taken
	local moving = ship:WaitForChild("Moving")
	for index = 1,4 do
		local turn,side = Plan.pod(index)
		local pod = ship:FindFirstChild("Pod"..index,true)
		if pod then Dressing.number(pod,index) end
		-- the right half of its board, beside the painted number
		local plate = Instance.new("Part")
		plate.Name, plate.Size, plate.Transparency = "Pod status", V(1.12,0.9,0.02), 1
		plate.Anchored, plate.CanCollide, plate.CanQuery, plate.CanTouch, plate.CastShadow = true,false,false,false,false
		plate.CFrame = origin*turn*CFrame.new(side*6.95,0,-12.4)*CFrame.Angles(0,math.rad(-side*32),0)*CFrame.new(0.55,7.06,0.19)
		plate.Parent = room
		local sign = label(plate,"READY",READY,Enum.NormalId.Back)
		sign.Size, sign.Position, sign.TextWrapped = UDim2.fromScale(1,0.62), UDim2.fromScale(0,0), true
		local bar = Instance.new("Frame")
		bar.BorderSizePixel, bar.Size, bar.Position, bar.Parent = 0, UDim2.fromScale(0.86,0.11), UDim2.fromScale(0.07,0.76), sign.Parent
		local function piece(name: string): {model: Model, home: CFrame}
			local m = moving:WaitForChild(name) :: Model
			return {model = m, home = m:GetPivot()}
		end
		local bridge, left, right, cables = piece("Bridge"..index), piece(`Clamp{index}_ArmL`), piece(`Clamp{index}_ArmR`), piece("Hoist_Cables_A"..index)
		local inward = (origin*turn):VectorToWorldSpace(V(-side,0,0))
		local last, slid, said = -2, 0, nil :: string?
		local glows: {[BasePart]: Color3} = {}
		for _,p in if pod then pod:GetDescendants() else {} do
			if p:IsA("BasePart") and p.Material == Enum.Material.Neon then glows[p] = p.Color end
		end
		gantries[index] = function(progress: number) -- -1: it hangs there; 0 to 1: it is going
			local alert = progress >= 0
			local why = if alert then nil else shut[index] -- yours lights up as it goes, whoever holds it
			local slide = if alert then (ship:GetAttribute("BridgeIn") :: number?) or 0 else 0
			if progress == last and slide == slid and why == said then return end
			sign.Text = if alert then "LAUNCH" else why or "READY"
			sign.TextColor3 = if alert then HOT elseif why then SHUT else READY
			bar.BackgroundColor3 = sign.TextColor3
			for p,color in glows do
				p.Color = if why then SHUT else color
			end
			local open = math.max(0,progress)
			if open ~= math.max(0,last) then
				left.model:PivotTo(left.home*CFrame.Angles(0,0,-open*Plan.CLAMP))
				right.model:PivotTo(right.home*CFrame.Angles(0,0,open*Plan.CLAMP))
				for _,p in cables.model:GetChildren() do
					(p :: BasePart).LocalTransparencyModifier = if open > 0 then 1 else 0 -- cast off first
				end
			end
			if slide ~= slid then bridge.model:PivotTo(bridge.home+inward*(slide*Plan.BRIDGE)) end
			last, slid, said = progress, slide, why
		end
	end
	local house: {[Light]: number} = {} -- the room dims for a launch
	for _,p in ship:WaitForChild("Lamps"):WaitForChild("deck"):GetChildren() do
		local light = p.Name:match("^Ceil") and p:FindFirstChildWhichIsA("Light")
		if light then house[light] = light.Brightness end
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
	ship:GetAttributeChangedSignal("BridgeIn"):Connect(cue)
	cue()
end
return Dressing
