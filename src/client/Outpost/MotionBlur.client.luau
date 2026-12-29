-- Motion blur: anything fast (missiles, ships, troopers, falling pieces) leaves see-through copies of itself along the way it came, very fast
-- things stretch into streaks, and a quick turn of the view softens it. From the owner's "Place1" (script "motion blur", 2026-12-26), with
-- its numbers. Changed here: not your own gun, a third of it while you aim, none in cutscenes and menus, fewer copies on a phone, and the
-- Blur switch of the pause menu (LookBlur) turns it off. A part with the attribute NoMotionBlur is left out: the bolts, which have trails.
local GuiService = game:GetService("GuiService")
local VRService = game:GetService("VRService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local UserInputService = game:GetService("UserInputService")

local localPlayer = game:GetService("Players").LocalPlayer
local MAX_VISIBLE = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 36 else 80
local AIMED = 0.33 -- the share of the view's blur left while you aim
local MAX_PER_PART = 26
local MAX_HISTORY = 20
local CACHE_TIME = 0.45
local layer = Instance.new("Folder")
layer.Name = "_LocalMotionBlur"
layer.Archivable = false
layer.Parent = Workspace

local bodyParts = {}
local tracked = {}
local awake = {}
local pools = {}
local candidates = {}
local movingParts, movingPoses = table.create(MAX_VISIBLE), table.create(MAX_VISIBLE)
local averageDt = 1 / 60
local budget = MAX_VISIBLE
local now = 0
local previousCamera
local frame = 0

local function setting(name, default, limit)
	local value = script:GetAttribute(name)
	return if typeof(value) == "number" then math.clamp(value, 0, limit) else default
end

local minSpeed, shutter, strength, minTurn, cameraGain, softnessGain
local warpStart, warpFull, warpGain, historyWindow
local function readSettings()
	minSpeed = setting("MinSpeed", 30, 5000)
	shutter = setting("ShutterTime", 0.035, 0.08)
	strength = setting("Strength", 1, 1)
	minTurn = setting("CameraMinTurn", 30, 1440)
	cameraGain = setting("CameraStrength", 0.66, 1)
	softnessGain = setting("CameraSoftness", 6, 24)
	warpStart = setting("WarpStartSpeed", 110, 3000)
	warpFull = math.max(warpStart+1, setting("WarpFullSpeed", 420, 5000))
	warpGain = setting("HighSpeedWarp", 0.5, 1.5)
	historyWindow = math.min(.115, shutter*(1+.72*warpGain))
end
readSettings()
script.AttributeChanged:Connect(readSettings)

local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function visualCopy(source)
	local copy = Instance.fromExisting(source)
	for _, tag in copy:GetTags() do copy:RemoveTag(tag) end
	for key in copy:GetAttributes() do
		if key:sub(1, 3) ~= "RBX" then copy:SetAttribute(key, nil) end
	end
	return copy
end

local function newSample(part, prototype)
	if prototype and prototype.simple then
		return {
			part = Instance.fromExisting(prototype.part),
			simple = true,
			appearance = prototype.appearance,
			scale = prototype.scale,
			baseSize = prototype.baseSize,
		}
	end
	local sample
	if part:IsA("Seat") or part:IsA("VehicleSeat") or part:IsA("SpawnLocation") then
		sample = Instance.new("Part")
	else
		sample = visualCopy(part)
	end
	sample.Reflectance = 0
	sample.Name = "Exposure"
	sample.Archivable = false
	sample.Anchored = true
	sample.CanCollide = false
	sample.CanTouch = false
	sample.CanQuery = false
	sample.CastShadow = false
	sample.LocalTransparencyModifier = 0
	sample.Locked = true
	local decals
	local simple = true
	for _, child in part:GetChildren() do
		if child:IsA("DataModelMesh") or child:IsA("SurfaceAppearance") then
			simple = false
			visualCopy(child).Parent = sample
		elseif child:IsA("Decal") and child.Transparency < 1 then
			local decal = visualCopy(child)
			decal.Parent = sample
			decals = decals or {}
			decals[decal] = 1 - child.Transparency
		end
	end
	return {part = sample, decals = decals, simple = simple and not decals}
end

local function release(part)
	local pool = pools[part]
	if pool then
		for _, sample in pool.copies do sample.part:Destroy() end
		pools[part] = nil
	end
end

local function forget(part)
	local state = tracked[part]
	if not state then return end
	state.anchorChanged:Disconnect()
	if state.moved then state.moved:Disconnect() end
	tracked[part] = nil
	awake[part] = nil
	release(part)
end

local function watch(part)
	if not part:IsA("BasePart") or part:IsA("Terrain") or part.Parent == layer
		or tracked[part] or not part:IsDescendantOf(Workspace) or part:FindFirstAncestorOfClass("Camera") then return end -- your own gun hangs in the camera
	local state = {part = part, primitive = part:IsA("Part")}
	tracked[part] = state
	local function anchorChanged()
		if tracked[part] ~= state then return end
		if state.moved then state.moved:Disconnect() end
		state.last = part.CFrame
		state.history = nil
		if part.Anchored then
			state.moved = part:GetPropertyChangedSignal("CFrame"):Connect(function()
				if tracked[part] == state then awake[part] = state end
			end)
			awake[part] = nil
		else
			state.moved = nil
			awake[part] = state
		end
	end
	state.anchorChanged = part:GetPropertyChangedSignal("Anchored"):Connect(anchorChanged)
	anchorChanged()
end

local function poseAt(history, time, i)
	while i < #history - 1 and history[i + 1].time > time do i += 1 end
	local a, b = history[i], history[i + 1]
	return a.pose:Lerp(b.pose, math.clamp((a.time-time)/(a.time-b.time),0,1)), i
end

local function arcLength(ball, a, b, radius)
	return if ball then 0 else a:AngleBetween(b) * radius
end

local viewHistory = {}
local activeCamera, softness
local cameraQuery = OverlapParams.new()
cameraQuery.MaxParts = 320
cameraQuery.ExcludeInstances = {layer}

local function sampleHistory(history, pose, shutter)
	local entry
	local n = #history
	local cutoff = now - shutter
	while n > 1 and (history[n - 1].time <= cutoff or n >= MAX_HISTORY) do
		entry = history[n]
		history[n] = nil
		n -= 1
	end
	entry = entry or {}
	entry.pose, entry.time = pose, now
	table.insert(history, 1, entry)
	return math.min(shutter, now - history[n+1].time)
end

local function resetCamera(camera)
	if softness then softness:Destroy() end
	activeCamera = camera
	softness = nil
	if camera then
		softness = Instance.new("BlurEffect")
		softness.Name = "CameraMotionSoftness"
		softness.Size = 0
		softness.Enabled = false
		softness.Parent = camera
	end
end

local motionState = {}
local function cameraMotion(camera, dt, shutter)
	if activeCamera ~= camera then
		resetCamera(camera)
		previousCamera = nil
	end
	local view = if camera then camera.CFrame else nil
	local cut = not view or not previousCamera or dt <= 0 or dt >= 0.12 or shutter <= 0
		or view:AngleBetween(previousCamera) > math.rad(38)
		or (view.Position - previousCamera.Position).Magnitude > math.max(12, dt * 550)
	if cut then
		table.clear(viewHistory)
		motionState.softness = nil
		if view then sampleHistory(viewHistory, view, shutter) end
		if softness then
			softness.Size = 0
			softness.Enabled = false
		end
		return nil
	end

	if #viewHistory >= 2 and view ~= previousCamera then
		local older = viewHistory[2].pose
		local a = previousCamera.LookVector - older.LookVector
		local b = view.LookVector - previousCamera.LookVector
		local x = previousCamera.Position - older.Position
		local y = view.Position - previousCamera.Position
		if a:Dot(b) < -0.00001 or (x:Dot(y) < -0.0025 and a.Magnitude + b.Magnitude < 0.005) then
			for j = #viewHistory, 2, -1 do viewHistory[j] = nil end
		end
	end
	local window = sampleHistory(viewHistory, view, historyWindow)
	motionState.window = window
	local duration = math.min(shutter, window)
	local past, turn, translation = view, 0, 0
	if view ~= viewHistory[#viewHistory].pose or view ~= viewHistory[#viewHistory - 1].pose then
		past = poseAt(viewHistory, now - duration, 1)
		turn = math.deg(view:AngleBetween(past)) / duration
		translation = (view.Position - past.Position).Magnitude / duration
	end
	local amount = math.max(smooth((turn - minTurn) / 125), smooth((translation - 14) / 58))
	amount *= cameraGain * (if localPlayer:GetAttribute("Aiming") then AIMED else 1)
	if amount > 0 and (GuiService.ReducedMotionEnabled or VRService.VREnabled) then amount = 0 end
	local size = softnessGain * amount
	if motionState.softness ~= size then
		softness.Size = size
		if not motionState.softness or (motionState.softness > 0.08) ~= (size > 0.08) then
			softness.Enabled = size > 0.08
		end
		motionState.softness = size
	end
	local viewport, fov = camera.ViewportSize, camera.FieldOfView
	if motionState.viewport ~= viewport or motionState.fov ~= fov then
		motionState.viewport, motionState.fov = viewport, fov
		motionState.focal = 0.5 * viewport.Y / math.tan(math.rad(fov) * 0.5)
	end
	motionState.view, motionState.duration = view, duration
	motionState.still = turn < 0.05 and translation < 0.005
	motionState.delta = if motionState.still then CFrame.identity else view * past:Inverse()
	motionState.amount = if amount > 0.015 then amount else 0
	return motionState
end

local function rank(list, state, limit, key)
	local n = #list
	local score = state[key]
	if n < limit then
		local i = n + 1
		while i > 1 do
			local parent = math.floor(i * 0.5)
			if list[parent][key] <= score then break end
			list[i] = list[parent]
			i = parent
		end
		list[i] = state
	elseif score > list[1][key] then
		local i = 1
		while i * 2 <= n do
			local child = i * 2
			if child < n and list[child+1][key] < list[child][key] then child += 1 end
			if list[child][key] >= score then break end
			list[i] = list[child]
			i = child
		end
		list[i] = state
	end
end

local maxCandidates = 16
local function offer(part, state, motion, minSpeed, strength, history)
	local pose = if history then state.last else part.CFrame
	local view = motion.view
	local p = view:PointToObjectSpace(pose.Position)
	local z = -p.Z
	if z < .3 then return end
	local size = part.Size
	local radius = vector.magnitude(size)*.5
	if not history and radius > z * 1.15 then return end
	local pixelsPerStud = motion.focal / z
	local r = radius * pixelsPerStud
	local viewport = motion.viewport
	local margin = r + viewport.Y * (if history then .14+.17*warpGain else .14)
	local px, py = p.X*pixelsPerStud, p.Y*pixelsPerStud
	if r < 0.8 or math.abs(px) > viewport.X*.5 + margin or math.abs(py)>viewport.Y*.5 + margin then return end
	if #candidates == maxCandidates then
		local cap = if history then warpGain else 0
		local ceiling = math.min(viewport.Y*(.14+.17*cap),(5+4*cap)*r)*math.min(r,100)*(if history then 1.6 else 1)*1.18
		if ceiling < candidates[1].priority then return end
	end
	local opacity = (1 - part.Transparency) * (1 - part.LocalTransparencyModifier)
	if opacity < 0.99 then return end
	local material = part.Material
	if material == Enum.Material.Glass or part:GetAttribute("NoMotionBlur") == true then return end
	local shape = if state.primitive then part.Shape else nil
	local ball = shape == Enum.PartType.Ball

	local duration, tail, delta = motion.duration, pose, motion.delta
	local objectAmount, objectArc, warp = 0, 0, 0
	if history then
		if now - history[#history].time < duration then
			duration = now - history[#history].time
			local past = poseAt(viewHistory, now - duration, 1)
			delta = motion.view * past:Inverse()
		end
		tail = poseAt(history, now - duration, 1)
		objectArc = arcLength(ball, pose, tail, radius)
		local travel = vector.magnitude(pose.Position - tail.Position)
		local speed = (travel + objectArc) / duration
		objectAmount = strength * smooth((speed - minSpeed) / math.max(minSpeed, 15))
		if warpGain > 0 and objectAmount > 0 and travel > warpStart * duration then
			warp = warpGain * smooth((travel/duration-warpStart)/(warpFull-warpStart))
			local longer = math.min(shutter*(1+.72*warp),motion.window,now-history[#history].time)
			if longer > duration then
				duration = longer
				tail = poseAt(history, now-duration, 1)
				objectArc = arcLength(ball,pose,tail,radius)
				if not motion.still then
					local past = poseAt(viewHistory, now-duration, 1)
					delta = view * past:Inverse()
				end
			end
		end
	end

	if math.max(objectAmount, motion.amount) * opacity < 0.02 then return end
	local relative = if motion.still then tail else delta * tail
	local screen = view:PointToObjectSpace(relative.Position)
	if screen.Z > -.3 then return end
	local factor = motion.focal / -screen.Z
	local x, y = px - screen.X*factor, py - screen.Y*factor
	local apparent = math.sqrt(x*x + y*y)
		+ (if motion.still then objectArc else arcLength(ball, pose, relative, radius)) * pixelsPerStud
		+ r * math.abs(p.Z - screen.Z) / -screen.Z
	local span = apparent
	local reproject = motion.amount > 0
	if not reproject and not motion.still then
		local old = view:PointToObjectSpace(tail.Position)
		if old.Z > -.3 then return end
		factor = motion.focal / -old.Z
		x, y = px - old.X*factor, py - old.Y*factor
		span = math.sqrt(x*x + y*y)
			+ objectArc * pixelsPerStud
			+ r * math.abs(p.Z - old.Z) / -old.Z
	end
	if span < 1.2 then return end
	local amount = math.max(objectAmount, motion.amount) * opacity
		* smooth((math.min(span, apparent) - 1) / 6) * math.min(1, apparent / span)
	if amount < 0.02 then return end

	if warp > 0 then
		local shift = tail.Position-pose.Position
		local distance = vector.magnitude(shift)
		warp *= smooth((math.min(span,apparent)/r-.13)/.95)
		if distance > .001 and warp > .001 then
			local direction = shift/distance
			state.direction = direction
			local axis = pose:VectorToObjectSpace(direction)
			local align = axis*axis
			align = align*align*align
			if shape == Enum.PartType.Cylinder then align = Vector3.xAxis*align.X end
			local extra = size*align
			state.stretch = extra
			state.offset = axis*extra*.5
		else
			warp = 0
		end
	end
	state.warp = warp
	local length = math.min(span,viewport.Y*(.14+.17*warp),(5+4*warp)*r)
	state.duration = duration * length / span
	state.weight = amount
	state.priority = amount * length * math.min(r, 100) * (if history then 1.6 else 1)
	local existing = pools[part]
	if existing and existing.visible > 0 then state.priority *= 1.18 end
	state.count = if length < 12 then 6 elseif length < 25 then 10
		elseif length < 45 then 16 elseif history then MAX_PER_PART else 20
	state.pose, state.size, state.material, state.shape = pose, size, material, shape
	state.reproject = reproject
	rank(candidates,state,maxCandidates,"priority")
end

local function observe(part, state, motion, dt, shutter, minSpeed, strength)
	local pose, last = part.CFrame, state.last
	state.last = pose
	local history = state.history
	if pose == last and not history then
		if state.moved then awake[part] = nil end
		return
	end
	local travel = pose.Position - last.Position
	local step = vector.magnitude(travel)
	local angle = if pose == last then 0 else pose:AngleBetween(last)
	if step > math.max(12, dt * 1200) or angle > 2.4 then
		state.history = nil
		state.skipFrame = frame
		return
	end
	if history and step > minSpeed*dt*.35 then
		local previous = history[2]
		if previous then
			local arriving = last.Position - previous.pose.Position
			if arriving == Vector3.zero then arriving = last.Position - history[#history].pose.Position end
			local dot = vector.dot(arriving,travel)
			if dot < 0 and dot < -0.25*step*arriving.Magnitude then
				for i = #history, 2, -1 do history[i] = nil end
			end
		end
	end
	if not history then
		if motion.amount == 0 and step <= minSpeed*dt then
			if angle == 0 or (state.primitive and part.Shape == Enum.PartType.Ball)
				or step + angle*part.Size.Magnitude*.5 <= minSpeed*dt then return end
		end
		history = {{pose = last, time = now - dt}}
		state.history = history
	end
	sampleHistory(history, pose, historyWindow)
	if pose == last and history[#history].pose == pose then
		state.history = nil
		return
	end
	offer(part, state, motion, minSpeed, strength, history)
end

local function shorten(pool, count)
	for i = count + 1, pool.visible do
		local entry = pool.copies[i]
		entry.part.Transparency = 1
		entry.exponent, entry.alpha = nil, nil
		if entry.decals then
			for decal in entry.decals do decal.Transparency = 1 end
		end
	end
	pool.visible = count
end

local frameBounds = {}
local function halfDepth(cf, size, forward)
	return 0.5 * vector.dot(vector.abs(cf:VectorToObjectSpace(forward)), size)
end

local function backPlane(cf, size, eye, forward)
	return (cf.Position - eye):Dot(forward) + halfDepth(cf, size, forward)
end

local function sourceBounds(part, pose, size, eye, forward)
	local rear = backPlane(pose, size, eye, forward)
	local owner = part:FindFirstAncestorOfClass("Model")
	if not owner then return rear + 0.10, nil end
	local avatar = localPlayer.Character
	local cached = frameBounds[owner]
	if cached then return math.max(rear, cached.rear) + 0.10, cached end
	local nearest = owner
	if avatar and (owner == avatar or part:IsDescendantOf(avatar)) then
		owner = avatar
	else
		local ancestor = owner
		while ancestor do
			if ancestor:FindFirstChildOfClass("Humanoid") then
				owner = ancestor
				break
			end
			ancestor = ancestor:FindFirstAncestorOfClass("Model")
		end
	end
	local info = frameBounds[owner]
	if not info then
		local cf, boxSize = owner:GetBoundingBox()
		local rig = owner:FindFirstChildOfClass("Humanoid") ~= nil
		local padding = 0
		if rig then
			local root = owner.PrimaryPart or part
			local away = root.AssemblyLinearVelocity:Dot(forward)
			local swing = math.clamp(boxSize.Magnitude * 0.20, 0.35, 2.5)
			padding = swing + math.clamp(away * averageDt, 0, 1.5)
		end
		info = {
			rear = backPlane(cf, boxSize, eye, forward) + padding,
			rig = rig,
			clothed = rig and (owner:FindFirstChildOfClass("Shirt") ~= nil
				or owner:FindFirstChildOfClass("Pants") ~= nil
				or owner:FindFirstChildOfClass("ShirtGraphic") ~= nil),
			model = owner,
		}
		frameBounds[owner] = info
	end
	frameBounds[nearest] = info
	return math.max(rear, info.rear) + 0.10, info
end

local clothingTint = Color3.fromRGB(39, 45, 58)

local sharedViews = {}
local function getViews(count, duration, view)
	local cached = sharedViews[count]
	if not cached then
		cached = table.create(count)
		sharedViews[count] = cached
	end
	if cached.frame ~= frame then
		local index = 1
		for i = 1, count do
			local past
			past, index = poseAt(viewHistory, now - duration * ((i - 0.5) / count), index)
			cached[i] = view * past:Inverse()
		end
		cached.frame = frame
	end
	return cached
end

local floorQuery = RaycastParams.new()
floorQuery.IgnoreWater = true
floorQuery.RespectCanCollide = true
local floorSkip = {layer}

local function supportPlane(state,group,eye)
	local center = state.pose.Position
	local radius = vector.magnitude(state.size)*.5
	if eye.Y < center.Y-radius-2 then return nil end
	floorSkip[2] = if group and group.rig then group.model else state.part
	floorSkip[3] = localPlayer.Character
	floorQuery.ExcludeInstances = floorSkip
	local depth = math.clamp(4*math.max(0,eye.Y-center.Y)+radius*6+12,20,1500)
	local hit = Workspace:Raycast(center,-Vector3.yAxis*depth,floorQuery)
	if not hit or hit.Normal.Y < .55 then return nil end
	local height = vector.dot(eye-hit.Position,hit.Normal)-.025
	if height <= .05 then return nil end
	return hit.Normal,height
end

local function placeSample(baseSize, entry, pose, eye, forward, guard, fade, normal, height)
	local sample = entry.part
	local ray = pose.Position - eye
	local near = vector.dot(ray, forward) - .5 * vector.dot(vector.abs(pose:VectorToObjectSpace(forward)),baseSize)
	if near <= 0.05 then return false end
	local ratio = guard / near
	local scale = math.max(1, math.ceil(ratio * 32) / 32)
	if normal then
		local drop = halfDepth(pose,baseSize,normal) - vector.dot(ray,normal)
		if drop * scale > height then
			local allowed = height / drop
			scale = math.max(1,allowed)
			ratio = math.min(ratio,scale)
			if drop > height then pose += normal*(drop-height) end
		end
	end
	if ratio >= 5 then return false end
	if scale > 1 then pose += ray * (scale - 1) end
	if entry.scale ~= scale or entry.baseSize ~= baseSize then
		sample.Size = baseSize * scale
		entry.scale, entry.baseSize = scale, baseSize
	end
	local exponent = if ratio <= 3.8 then fade else fade * smooth((5 - ratio) / 1.2)
	if entry.exponent ~= exponent then
		entry.exponent = exponent
		local transparency = math.exp(exponent)
		if not entry.alpha or transparency == 1 or math.abs(entry.alpha - transparency) > 0.001 then
			sample.Transparency = transparency
			entry.alpha = transparency
			if entry.decals then
				for decal, opacity in entry.decals do
					decal.Transparency = 1 - (1 - transparency) * opacity
				end
			end
		end
	end
	if not entry.resident then
		sample.CFrame = pose
		sample.Parent = layer
		entry.resident = true
	else
		local j = #movingParts + 1
		movingParts[j], movingPoses[j] = sample, pose
	end
	return true
end

local weights = {}
for n = 1, MAX_PER_PART do
	local taps = table.create(n)
	for i = 1, n do
		local u = (i - 0.5) / n
		taps[i] = {offset = u, fade = -2*(1-u)/n}
	end
	weights[n] = taps
end

local function draw(state, count, view)
	local part = state.part
	local pool = pools[part]
	if not pool then
		pool = {copies = {}, visible = 0}
		pools[part] = pool
	end
	pool.frame = frame
	pool.lastUsed = now
	local size, color, material, shape = state.size, part.Color, state.material, state.shape
	local eye, forward = view.Position, view.LookVector
	local guard, group = sourceBounds(part, state.pose, size, eye, forward)
	local normal, height = supportPlane(state,group,eye)
	local weight = state.weight
	local variant = part.MaterialVariant
	if group and group.rig then
		if group.clothed and part.Parent == group.model and part.Name ~= "Head" then
			color = clothingTint
			material, variant = Enum.Material.Plastic, ""
		end
		weight *= 0.42
	end
	if pool.size ~= size or pool.color ~= color or pool.material ~= material or pool.shape ~= shape
		or pool.variant ~= variant then
		pool.variant = variant
		pool.size, pool.color, pool.material, pool.shape = size, color, material, shape
		pool.appearance = frame
	end
	local warp = math.round(state.warp*32)/32
	local depth = -math.log(1 - math.min(0.96, weight))*(1+.30*warp)
	local index, viewIndex = 1, 1
	local duration = state.duration
	local history = state.history
	local views = if state.reproject and duration == motionState.duration then getViews(count, duration, view) else nil
	local taps = weights[count]
	local projected = state.reproject
	local copies = pool.copies
	local appearance = pool.appearance
	local roundWarp
	if warp > 0 and shape == Enum.PartType.Ball and size.X == size.Y and size.Y == size.Z then
		local d = state.direction
		roundWarp = CFrame.lookAt(Vector3.zero,d,if math.abs(d.Y) > .99 then Vector3.xAxis else Vector3.yAxis)
	end
	for i = 1, count do
		local entry = copies[i]
		if not entry then
			entry = newSample(part, copies[1])
			copies[i] = entry
		end
		local sample = entry.part
		local tap = taps[i]
		local time = now - duration * tap.offset
		local pose = state.pose
		if history then pose, index = poseAt(history, time, index) end
		if roundWarp and entry.simple then
			if not entry.ellipsoid then
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Scale = Vector3.one
				mesh.Parent = sample
				entry.ellipsoid = mesh
			end
			pose = roundWarp + pose.Position
		end
		if views then
			pose = views[i] * pose
		elseif projected then
			local past
			past, viewIndex = poseAt(viewHistory, time, viewIndex)
			pose = view * past:ToObjectSpace(pose)
		end
		if entry.appearance ~= appearance then
			if entry.ellipsoid and shape ~= Enum.PartType.Ball then
				entry.ellipsoid:Destroy()
				entry.ellipsoid = nil
			end
			if shape then sample.Shape = shape end
			sample.Color, sample.Material = color, material
			sample.MaterialVariant = variant
			entry.appearance = appearance
			entry.scale = nil
		end
		local fade = depth * tap.fade
		local sampleSize = size
		if warp > 0 then
			local u = tap.offset
			local stretch = warp*(1.12-.50*u)
			local taper = 1-.39*warp*u*u
			if roundWarp and entry.ellipsoid then
				local extra = size.Z*stretch
				sampleSize = size*taper + Vector3.zAxis*extra
				pose += pose.LookVector*(extra*.5)
			else
				sampleSize = size*taper+state.stretch*stretch
				pose += pose:VectorToWorldSpace(state.offset)*stretch
			end
		end
		if not placeSample(sampleSize, entry, pose, eye, forward, guard, fade, normal, height) then
			shorten(pool, i - 1)
			return
		end
	end
	if pool.visible ~= count then shorten(pool, count) end
end

local function higherPriority(a, b)
	return a.priority > b.priority
end

local scenery, nextRefresh, lastView = {}, 0, nil
local function larger(a, b)
	return a.areaScore > b.areaScore
end

local function addScenery(motion, minSpeed, strength)
	local view = motion.view
	if now >= nextRefresh or not lastView or view:AngleBetween(lastView) > 0.30
		or (view.Position - lastView.Position).Magnitude > 10 then
		table.clear(scenery)
		lastView, nextRefresh = view, now + 0.10
		local viewport = motion.viewport
		local xLimit, yLimit = viewport.X * 0.55, viewport.Y * 0.55
		for _, part in Workspace:GetPartBoundsInRadius(view.Position, 240, cameraQuery) do
			local state = tracked[part]
			if not state or state.history or bodyParts[part] ~= nil then continue end
			local p = view:PointToObjectSpace(state.last.Position)
			if p.Z > -0.3 then continue end
			local scale = motion.focal / -p.Z
			local r = part.Size.Magnitude * 0.5 * scale
			if r < 3 or r > motion.focal * 1.15 or math.abs(p.X)*scale > xLimit + r
				or math.abs(p.Y)*scale > yLimit + r then continue end
			local score = r / (1 + 0.4 * (p.X*p.X + p.Y*p.Y) / (p.Z*p.Z))
			if #scenery == 18 and score <= scenery[1].areaScore then continue end
			if part.Transparency >= 1 or part:GetAttribute("NoMotionBlur") == true then continue end
			state.areaScore = score
			rank(scenery,state,18,"areaScore")
		end
		table.sort(scenery, larger)
	end
	for i = 1, #scenery do
		local state = scenery[i]
		if tracked[state.part] == state and not state.history and state.skipFrame ~= frame then
			offer(state.part, state, motion, minSpeed, strength, nil)
		end
	end
end

local currentCharacter, joined, left
local function registerBody(part)
	if part:IsA("BasePart") then bodyParts[part] = not part:FindFirstAncestorOfClass("Tool") end
end
local function bindCharacter(character)
	if joined then joined:Disconnect() end
	if left then left:Disconnect() end
	table.clear(bodyParts)
	currentCharacter = character
	if not character then return end
	joined = character.DescendantAdded:Connect(registerBody)
	left = character.DescendantRemoving:Connect(function(part) bodyParts[part] = nil end)
	for _, part in character:GetDescendants() do registerBody(part) end
end

local paused = false
local function render(dt)
	if Workspace:GetAttribute("SimulationPaused") then
		paused = true
		return
	end
	if paused then
		paused, previousCamera, lastView = false, nil, nil
	end
	debug.profilebegin("MotionBlur.Update")
	frame += 1
	now += dt
	table.clear(candidates)
	table.clear(frameBounds)
	table.clear(movingParts)
	table.clear(movingPoses)
	averageDt += (math.min(dt, 0.06) - averageDt) * math.min(1, dt * 3)
	if averageDt > 1/32 then budget = 36
	elseif averageDt > 1/44 and budget > 52 then budget = 52
	elseif averageDt < 1/52 then budget = MAX_VISIBLE
	elseif averageDt < 1/39 and budget < 52 then budget = 52 end
	budget = math.min(budget, MAX_VISIBLE)

	local camera = Workspace.CurrentCamera
	local on = localPlayer:GetAttribute("LookBlur") ~= false and not localPlayer:GetAttribute("Dropping") and not localPlayer:GetAttribute("Menu") and not localPlayer:GetAttribute("Mortar")
	if not on and softness then
		softness.Enabled, motionState.softness = false, nil
		table.clear(viewHistory)
	end
	local motion = if on then cameraMotion(camera, dt, shutter) else nil
	if motion and (strength > 0 or motion.amount > 0) then
		local character = localPlayer.Character
		if currentCharacter ~= character then bindCharacter(character) end
		local root = character and character.PrimaryPart
		local walking = root and root.AssemblyLinearVelocity.Magnitude < minSpeed
		maxCandidates = math.floor(budget / 5)
		debug.profilebegin("MotionBlur.Gather")
		for part, state in awake do
			if walking and bodyParts[part] then
				state.last, state.history = part.CFrame, nil
			else
				observe(part, state, motion, dt, shutter, minSpeed, strength)
			end
		end
		if motion.amount > 0 then
			addScenery(motion, minSpeed, strength)
		elseif now >= nextRefresh and #scenery > 0 then
			table.clear(scenery)
			lastView = nil
		end
		if #candidates > 1 then table.sort(candidates, higherPriority) end
		debug.profileend()
		debug.profilebegin("MotionBlur.Draw")
		local remaining = budget
		local slots = #candidates
		for i = 1, slots do
			local state = candidates[i]
			local share = math.floor(remaining / (slots - i + 1))
			local count = math.min(state.count, share)
			draw(state, count, motion.view)
			remaining -= count
		end
		if #movingParts > 0 then
			Workspace:BulkMoveTo(movingParts, movingPoses, Enum.BulkMoveMode.FireCFrameChanged)
		end
		debug.profileend()
	else
		for part, state in awake do
			state.history = nil
			state.last = part.CFrame
		end
	end
	previousCamera = if camera and on then camera.CFrame else nil
	local spare = MAX_VISIBLE
	for part, pool in pools do
		if pool.frame ~= frame and pool.visible > 0 then shorten(pool, 0) end
		if now - pool.lastUsed > CACHE_TIME then
			release(part)
		else
			while #pool.copies > pool.visible + spare do
				table.remove(pool.copies).part:Destroy()
			end
			spare -= #pool.copies - pool.visible
			if #pool.copies == 0 then pools[part] = nil end
		end
	end
	debug.profileend()
end

Workspace.DescendantAdded:Connect(watch)
Workspace.DescendantRemoving:Connect(forget)
for _, instance in Workspace:GetDescendants() do watch(instance) end
RunService:BindToRenderStep("PerObjectMotionBlur", Enum.RenderPriority.Last.Value, render)
script.Destroying:Connect(function()
	RunService:UnbindFromRenderStep("PerObjectMotionBlur")
	for part in tracked do forget(part) end
	bindCharacter(nil)
	resetCamera(nil)
	layer:Destroy()
end)
