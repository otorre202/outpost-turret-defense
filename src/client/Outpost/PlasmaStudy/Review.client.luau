--!strict
-- Local Blender review only. No asset uploads, damage, ammunition or camera writes.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Assets = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local player = Players.LocalPlayer
local config = require(game:GetService("ReplicatedStorage"):WaitForChild("GunneryConfig"))
local folder = script.Parent
local model = Instance.new("Model")
model.Name = "Tideline V16"
local units = 1 / 28 -- Blender centimetres to studs
local function decode(s: string): buffer
	return Encoding:Base64Decode(buffer.fromstring(s))
end
local function vector(data: buffer, i: number): Vector3
	return Vector3.new(buffer.readi16(data,i),buffer.readi16(data,i+2),buffer.readi16(data,i+4)) * (units / 200)
end
type Morph = {first: number, offsets: {Vector3}, weights: buffer}
type Section = {part: MeshPart, mesh: EditableMesh, poses: {CFrame}, ids: {number}, base: {Vector3}, shapes: {Morph}, previous: number}
local sections: {Section} = {}
local function build(row: any)
	local data = decode(require(folder:WaitForChild(row.name) :: ModuleScript))
	local mesh = assert(Assets:CreateEditableMesh(), "Mesh memory unavailable at "..row.name)
	local part: MeshPart
	local item: Section = {part=nil :: any,mesh=mesh,poses={},ids={},base={},shapes={},previous=-1}
	table.insert(sections,item)
	local count, faces, palette = buffer.readu16(data,0),buffer.readu16(data,2),buffer.readu8(data,4)
	local i = 5
	local colors = {}
	for j=1,palette do
		local id = mesh:AddColor(Color3.fromRGB(buffer.readu8(data,i),buffer.readu8(data,i+1),buffer.readu8(data,i+2)),1)
		colors[j] = {id,id,id}
		i += 3
	end
	for j=1,count do
		local v = vector(data,i)
		item.ids[j] = mesh:AddVertex(v)
		if #row.shapes > 0 then item.base[j] = v end
		i += 6
	end
	for j=1,faces do
		local a,d,c = item.ids[1+buffer.readu16(data,i)],item.ids[1+buffer.readu16(data,i+2)],item.ids[1+buffer.readu16(data,i+4)]
		local face = mesh:AddTriangle(a,d,c)
		mesh:SetFaceColors(face,colors[1+buffer.readu8(data,i+6)])
		if #row.shapes == 0 then
			local n = mesh:AddNormal()
			mesh:SetFaceNormals(face,{n,n,n})
		end
		i += 7
	end
	assert(i == buffer.len(data))
	local track = decode(row.track)
	for frame=0,174 do
		local k = frame*14
		local p = vector(track,k)
		item.poses[frame+1] = CFrame.new(p.X,p.Y,p.Z,buffer.readi16(track,k+6)/32767,buffer.readi16(track,k+8)/32767,buffer.readi16(track,k+10)/32767,buffer.readi16(track,k+12)/32767)
	end
	for _,shape in row.shapes do
		local delta = decode(shape[2])
		local offsets = {}
		for k=0,buffer.len(delta)-1,6 do table.insert(offsets,vector(delta,k)) end
		table.insert(item.shapes,{first=shape[1],offsets=offsets,weights=decode(shape[3])})
	end
	local content = Content.fromObject(mesh)
	if #item.shapes == 0 then
		local status, compact = Assets:CreateDataModelContentAsync(content)
		if status == Enum.CreateContentResult.Success then
			content = compact
			mesh:Destroy()
			table.clear(item.ids)
		end
	end
	part = Assets:CreateMeshPartAsync(content,{CollisionFidelity=Enum.CollisionFidelity.Box})
	item.part = part
	part.Anchored = true
	part.CanCollide,part.CanTouch,part.CanQuery,part.CastShadow = false,false,false,false
	part.Color = if row.name:match("^Glow") or row.name=="Flash" then Color3.new(1,1,1) else Color3.fromRGB(136,137,142)
	part.Material = if row.name:match("^Glow") or row.name=="Flash" then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Name = row.name
	part.Parent = model
end

local function flex(item: Section, f: number)
	if #item.shapes == 0 or item.previous == f then return end
	local points = table.clone(item.base)
	for _,shape in item.shapes do
		local weight = buffer.readi16(shape.weights,2*f)/10000
		if weight ~= 0 then
			for j,d in shape.offsets do points[shape.first+j] += d*weight end
		end
	end
	for j,p in points do item.mesh:SetPosition(item.ids[j],p) end
	item.previous = f
end

local ready = false
local replay, shot, reload = -math.huge,-math.huge,-math.huge
local duration = config.BaseReloadTime
local burst = 0
local ammo = player:GetAttribute("CurrentAmmo")
local gui = game:GetService("GuiService")
local previousView: CFrame? = nil
local turn = Vector2.zero
local stride, gait = 0, 0

-- Only the camera-local model trails the turn. The camera and server shot direction are unchanged.
local function carry(cam: Camera, hum: Humanoid, dt: number, now: number): CFrame
	local view = cam.CFrame
	local last = previousView or view
	previousView = view
	local pitch,yaw = last:ToObjectSpace(view):ToOrientation()
	local rate = Vector2.new(pitch,yaw) / math.max(dt, 1/240)
	local target = if rate.Magnitude > 4 then rate.Unit * 4 else rate
	turn = turn:Lerp(target, 1 - math.exp(-14 * dt))
	local root = hum.RootPart
	local velocity = if root then root.AssemblyLinearVelocity * Vector3.new(1,0,1) else Vector3.zero
	local speed = if hum.FloorMaterial == Enum.Material.Air then 0 else math.min(velocity.Magnitude, 20)
	stride = (stride + speed * dt * 0.63) % (2 * math.pi)
	gait += (speed / 20 - gait) * (1 - math.exp(-10 * dt))
	local scale = if gui.ReducedMotionEnabled then 0.15 else 1
	local walk = math.sin(stride) * gait
	local lift = 0.012 * math.sin(now * 1.9) + 0.031 * math.sin(2 * stride - 0.6) * gait
	return CFrame.new(Vector3.new(walk * 0.04, lift, 0) * scale)
		* CFrame.Angles(-turn.X * 0.006 * scale, -turn.Y * 0.007 * scale, (walk * 0.014 - turn.Y * 0.008) * scale)
end

local function reset()
	previousView, turn, gait = nil, Vector2.zero, 0
	replay,shot,reload = -math.huge,-math.huge,-math.huge
	model.Parent = nil
end
player.CharacterRemoving:Connect(reset)
player:GetAttributeChangedSignal("CurrentAmmo"):Connect(function()
	local nextAmmo = player:GetAttribute("CurrentAmmo")
	if ammo and nextAmmo and nextAmmo < ammo then
		local now = os.clock()
		burst = if now-shot < 0.55 then (burst+1)%3 else 0
		shot,reload,replay = now,-math.huge,-math.huge
	end
	ammo = nextAmmo
end)
player:GetAttributeChangedSignal("Reloading"):Connect(function()
	if player:GetAttribute("Reloading") then
		reload,shot,replay = os.clock(),-math.huge,-math.huge
		duration = config.GetReloadTime(player:GetAttribute("ReloadLevel") or 0)
	end
end)
Input.InputBegan:Connect(function(input,processed)
	if not processed and input.KeyCode == Enum.KeyCode.V and not Input:GetFocusedTextBox() then
		replay = os.clock()
	end
end)

local function draw(dt: number)
	local cam, char = workspace.CurrentCamera, player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (ready and cam and char and hum and hum.Health>0) or player:GetAttribute("Dropping") or cam.CameraType == Enum.CameraType.Scriptable then
		reset()
		return
	end
	local tool = char:FindFirstChild("PlasmaMG")
	local now = os.clock()
	local demo = (now-replay)*50
	local reviewing = demo < 175
	if not reviewing and (not tool or (cam.Focus.Position-cam.CFrame.Position).Magnitude>1.25) then
		model.Parent = nil
		return
	end
	local frame = 0
	if reviewing then frame = demo
	elseif now-reload < duration then frame = 65+90*(now-reload)/duration
	elseif now-shot < 0.32 then frame = 10+burst*17+(now-shot)*50 end
	local t = math.min(174,frame)
	local f = math.floor(t)
	local movement = carry(cam, hum, math.min(dt,0.1), now)
	local ref = cam.CFrame * movement * CFrame.new(.10,-.10,.29)
	for _,item in sections do
		local part = item.part
		local pose = item.poses[f+1]:Lerp(item.poses[math.min(175,f+2)],t-f)
		part.CFrame = ref * pose
		if part.Name=="Flash" then
			part.Transparency = if (t>=10 and t<12) or (t>=27 and t<29) or (t>=44 and t<46) then 0 else 1
		elseif part.Name=="Drum" then part.Transparency = if f==100 or f==101 then 1 else 0 end
		flex(item,math.round(t))
	end
	model.Parent = cam
	if tool then
		for _,p in tool:GetDescendants() do
			if p:IsA("BasePart") then p.LocalTransparencyModifier = 1 end
		end
	end
	for _,p in char:GetChildren() do
		if p:IsA("BasePart") and (p.Name:match("Arm$") or p.Name:match("Hand$")) then p.LocalTransparencyModifier = 1 end
	end
end

local function cleanup()
	Run:UnbindFromRenderStep("TidelineStudy")
	model:Destroy()
	for _,item in sections do item.mesh:Destroy() end
end
script.Destroying:Connect(cleanup)
local ok,err = pcall(function()
	for _,row in require(folder:WaitForChild("Tracks") :: ModuleScript) do build(row) end
end)
if not ok then
	cleanup()
	warn("Tideline study unavailable",err)
	return
end
ready = true
Run:BindToRenderStep("TidelineStudy",Enum.RenderPriority.Camera.Value+5,draw)
print("Tideline v16 ready. V replays firing and reload.")
