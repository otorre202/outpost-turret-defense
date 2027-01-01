--!strict
-- Coordinates relative to the imported Long Watch deck. Keep display art and walkable space together.
local HallPlan = require(script.Parent:WaitForChild("HallPlan"))
local Bay = {
	-- Each stand faces local -X. Keep the centre of the gallery open.
	stations = {
		{ stand = CFrame.new(39.1,0,-0.65)*CFrame.Angles(0,math.rad(70),0), demo = Vector3.new(33.25,0,2.2) },
		{ stand = CFrame.new(54,0,2.1)*CFrame.Angles(0,math.rad(16),0), demo = Vector3.new(47.55,0,2.1) },
		{ stand = CFrame.new(54,0,13.9)*CFrame.Angles(0,math.rad(-16),0), demo = Vector3.new(47.55,0,13.9) },
		{ stand = CFrame.new(39.1,0,16.65)*CFrame.Angles(0,math.rad(-70),0), demo = Vector3.new(33.25,0,13.8) },
	},
	extension = 8,
	-- The armory lies behind the other door: the turret bay's room turned half round its aisle. Everything in it is laid out as if it were
	-- the turret bay (door at X 29, going in along +X), and this turns that into the ship's own space.
	turned = CFrame.new(0,0,8)*CFrame.Angles(0,math.pi,0)*CFrame.new(0,0,-8),
	guns = { -- where each gun is on show: its place along the wall, and which wall
		{ id = "TC16", x = 35.5, side = -1 }, { id = "AR01", x = 43, side = -1 }, { id = "LMG03", x = 50.5, side = -1 },
		{ id = "P02", x = 35.5, side = 1 }, { id = "RL04", x = 43, side = 1 },
	},
	island = Vector3.new(40,0,8), counter = Vector3.new(50.6,0,8), shelf = Vector3.new(50.5,0,19.6), missiles = Vector3.new(50.5,0,16.3),
	map = Vector3.new(-16, 0, 15),
	-- The after end is the forward end turned half round the aisle between the two side rooms (owner, 2026-12-24: four pods). The room
	-- grows by one section for it.
	aft = CFrame.new(0,0,16)*CFrame.Angles(0,math.pi,0), section = 16,
	arrivals = { -4, 4, -11, 11 }, -- where you wake up aboard: X, on one line across the middle
}
local V = Vector3.new

-- Pod 1 to 4: which end of the bay it hangs in, and on which side as you walk up to it.
function Bay.pod(index: number): (CFrame, number)
	return if index > 2 then Bay.aft else CFrame.identity, if index % 2 == 1 then -1 else 1
end

-- The way a gun's display looks into the room, from the middle of its pedestal.
function Bay.show(gun: { x: number, side: number }): CFrame
	return CFrame.new(gun.x, 0, if gun.side < 0 then -3.3 else 19.3) * CFrame.Angles(0, if gun.side < 0 then 0 else math.pi, 0)
end

-- The armory, out of the finished turret bay: its walls, deck, lamps and what you bump into. The little storeroom that was there goes.
local function armory(ship: Model, origin: CFrame)
	local function at(p: BasePart): Vector3
		return origin:PointToObjectSpace(p.Position)
	end
	local crates = {}
	for _, p in ship:GetDescendants() do
		if not p:IsA("BasePart") then continue end
		local v, group = at(p), (p.Parent :: Instance).Name
		if group == "Props" and v.X < -30 then
			if math.abs(v.Z-12.2) < 1 then
				table.insert(crates, p) -- the loader's: his boxes are smaller copies of it
			else
				p:Destroy()
			end
		elseif v.X < -30 and math.abs(v.Z-8) < 8 and (group == "Bay_Shell_Structure" or group == "RoomLights") or group == "OuterShell" and v.X < -38 then
			p:Destroy()
		end
	end
	for _, p in crates do
		p.CFrame += origin:VectorToWorldSpace(Bay.turned * Bay.island - V(-34.3,0,12.4))
	end
	local turn = origin * Bay.turned * origin:Inverse()
	for _, name in { "Bay_Shell_Structure", "Emissive_Trim", "RoomLights" } do
		local group = ship:FindFirstChild(name)
		for _, p in if group then group:GetChildren() else {} do
			if p:IsA("BasePart") and at(p).X > 29.5 then
				local q = p:Clone()
				q.CFrame, q.Parent = turn * p.CFrame, group
			end
		end
	end
	for _, name in { "OuterShell", "Collision" } do -- plain boxes: across to the other side
		local group = ship:FindFirstChild(name)
		for _, p in if group then group:GetChildren() else {} do
			if p:IsA("BasePart") and at(p).X > 29 and (name == "OuterShell" or p.Name:match("^Bay") or p.Name == "Lintel") then
				local v, q = at(p), p:Clone()
				q.CFrame, q.Parent = q.CFrame.Rotation + origin:PointToWorldSpace(V(-v.X,v.Y,v.Z)), group
			end
		end
	end
	local solids = ship:FindFirstChild("Collision") :: Instance
	local wall: BasePart? = nil
	for _, p in solids:GetChildren() do
		if p.Name == "Wall" and p:IsA("BasePart") and at(p).X < 0 then
			wall = p
		end
	end
	if wall then -- open at the door, like the one across
		local rest = wall:Clone()
		for p, z in { [wall] = Vector2.new(-32,3.5), [rest] = Vector2.new(12.5,32) } do
			p.Size = V(2,12,z.Y-z.X)
			p.CFrame = origin * CFrame.new(-29.4,6,(z.X+z.Y)/2)
		end
		rest.Parent = solids
	end
	local function solid(name: string, cf: CFrame, size: Vector3)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame = name, size, origin * Bay.turned * cf * CFrame.new(0,size.Y/2,0)
		p.Anchored, p.CanTouch, p.Transparency, p.CastShadow, p.Parent = true, false, 1, false, solids
	end
	for _, gun in Bay.guns do
		solid("GunShow", Bay.show(gun) * CFrame.new(0,0,1.4), V(4.9,3.4,5.2))
	end
	solid("Island", CFrame.new(Bay.island), V(2.5,3,4))
	solid("Counter", CFrame.new(Bay.counter), V(2.6,3.2,8.2))
	solid("AmmoShelf", CFrame.new(Bay.shelf), V(6,6.2,1.6))
	solid("Missiles", CFrame.new(Bay.missiles), V(4,2.2,4.6))
	local station = ship:FindFirstChild("WeaponsLocker")
	for name, spot in if station then { Armory = V(35,4.5,8), ArmoryBench = V(48.4,4.5,8) } else {} do -- its two ways into the shop
		local s = station:Clone() :: BasePart
		local prompt = s:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.ActionText = if name == "Armory" then "Open Armory" else "Upgrade Weapons"
		end
		s.Name, s.CFrame, s.Parent = name, origin * Bay.turned * CFrame.new(spot), ship
	end
end

-- The after end: the last section moves back, and a turned copy of the forward end's pits, chutes and pods takes its place.
local function after(ship: Model, origin: CFrame)
	local turn, back = origin * Bay.aft * origin:Inverse(), origin:VectorToWorldSpace(V(0,0,Bay.section))
	local function copy(p: BasePart, cf: CFrame)
		local q = p:Clone()
		q.CFrame, q.Parent = cf, p.Parent
	end
	local all = {}
	for _, p in ship:GetDescendants() do
		if p:IsA("BasePart") then table.insert(all, p) end
	end
	for _, p in all do
		local at, group, name = origin:PointToObjectSpace(p.Position), (p.Parent :: Instance).Name, p.Name
		local x = math.abs(at.X)
		local shell = group == "Bay_Shell_Structure" or group == "Bay_Walls" or group == "Emissive_Trim"
		if group == "Launch_Pits" then
			if not name:match("^Deck_Number") then copy(p, turn * p.CFrame) end
		elseif group == "Slide_Chute" then
			copy(p, turn * p.CFrame)
		elseif group == "Collision" then
			if name:match("^TrenchFence") or name:match("^Platform") or name:match("^Stair") or name:match("^Bridge") or name == "Pod" then
				copy(p, turn * p.CFrame)
			elseif name == "Rib" and at.Z > 30 then
				copy(p, p.CFrame + back)
			elseif name == "Aft" then
				p.CFrame += back
			elseif p.Size.Z > 15 and math.abs(at.Z + p.Size.Z/2 - 32) < 0.2 then -- deck, ceiling, walls
				p.Size += V(0,0,Bay.section)
				p.CFrame += back/2
			end
		elseif group == "OuterShell" then
			if name == "Dark" and at.Y < 0 and x < 30 then
				if at.Z > 10 then -- the floor under the room: shorter, then the pits' own pieces
					p.Size -= V(0,0,12)
					p.CFrame -= origin:VectorToWorldSpace(V(0,0,6))
				else
					copy(p, turn * p.CFrame)
				end
			elseif p.Size.Z > 2 and at.Z + p.Size.Z/2 > 36 then
				p.Size += V(0,0,Bay.section)
				p.CFrame += back/2
			elseif at.Z > 36 then
				p.CFrame += back
			end
		elseif group == "Lights" and x < 30 then
			if name == "AftLight" then
				p:Destroy()
			elseif at.Z < -14.5 or math.abs(x-6.5) < 0.1 then
				copy(p, turn * p.CFrame)
			end
		elseif shell and x < 30 then
			if at.Z > 30.5 then -- the end wall and the frame it hangs on
				if name:match("^Rib_") or name:match("^Emissive_Trim_") then copy(p, p.CFrame) end
				p.CFrame += back
			elseif name:match("^Deck_") and at.Z > 24 and x > 4 and x < 20 then
				p:Destroy() -- the pits
			elseif group == "Emissive_Trim" then
				local what = name:match("^Emissive_(%a+)")
				if what == "Collar" or what == "Trench" or what == "Chute" or what == "Shaft" or (name:match("^Lamp") and at.Z < -20) then
					copy(p, turn * p.CFrame)
				end
			elseif at.Z < -16.9 and at.Z > -30 and not name:match("^Stencil") then
				copy(p, turn * p.CFrame)
			end
		end
	end
	for index = 3, 4 do
		local pod = ship:FindFirstChild("Pod" .. index - 2, true)
		if pod and pod:IsA("Model") then
			local q = pod:Clone()
			q.Name = "Pod" .. index
			q:PivotTo(turn * pod:GetPivot())
			q.Parent = pod.Parent
		end
		local first = ship:FindFirstChild("ShipSpot1")
		if first then
			local spot = first:Clone()
			spot.Name = "ShipSpot" .. index
			spot:SetAttribute("Index", index)
			spot.Parent = ship
		end
	end
	for index, x in Bay.arrivals do
		local spot = ship:FindFirstChild("ShipSpot" .. index)
		if spot and spot:IsA("BasePart") then
			spot.CFrame = spot.CFrame.Rotation + origin:PointToWorldSpace(V(x,0.03,14))
		end
	end
end

function Bay.apply(ship: Model)
	local solids = ship:FindFirstChild("Collision")
	local pits = ship:FindFirstChild("Launch_Pits")
	if not solids or not pits or ship:GetAttribute("BayDressed") then
		return
	end
	local origin = ship:GetPivot()
	local function position(p: BasePart, v: Vector3)
		p.CFrame = p.CFrame.Rotation + origin:PointToWorldSpace(v)
	end
	local function rail(a: Vector3, b: Vector3, width: number, gold: boolean)
		local part = Instance.new("Part")
		part.Name = "Guard"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Size = V(width, width, (b-a).Magnitude)
		part.CFrame = origin * CFrame.lookAt((a+b)/2, b)
		part.Material = Enum.Material.Metal
		part.Color = if gold then Color3.fromRGB(238,166,57) else Color3.fromRGB(81,87,94)
		part.Parent = pits
	end
	-- Derive the guard runs and invisible boundaries from the angled hatch decks.
	local decks: {[number]: CFrame} = {}
	local collars: {[number]: CFrame} = {}
	for _,p in pits:GetChildren() do
		if not p:IsA("BasePart") then continue end
		local cf = origin:ToObjectSpace(p.CFrame)
		local side = math.sign(cf.X)
		if p.Name == "Hatch_Bridge_Deck" then
			decks[side] = cf
		elseif p.Name == "Release_Collar_Plate" then
			collars[side] = cf
		end
	end
	local function edge(side: number, front: number): (Vector3, Vector3)
		local cf = decks[side]
		local tip = cf * V(-side*front*1.76,0,2.1)
		local endPoint = V(tip.X,3.2,tip.Z)
		local axis = cf.ZVector
		return endPoint + axis*((side*5.6-tip.X)/axis.X), endPoint
	end
	-- Add one full deck tile behind the displays. Stretch panels only along
	-- ship X (local Y on the overhead meshes). Keep the entrance fixed.
	local extra = Bay.extension
	for _,p in ship:GetDescendants() do
		if not p:IsA("BasePart") then continue end
		local at = origin:PointToObjectSpace(p.Position)
		if at.X < 31 or at.X > 53 then continue end
		local group = p.Parent.Name
		local function extend(start: number, span: number, axis: Vector3)
			local scale = extra/span
			p.Size += p.Size * axis * scale
			position(p,at+V((at.X-start)*scale,0,0))
		end
		if group=="Bay_Shell_Structure" then
			if p.Name:match("^Deck_") and at.X>45 then
				local tile = p:Clone()
				position(tile,at+V(extra,0,0))
				tile.Parent = p.Parent
			elseif p.Name:match("^Wall_Panel") then
				if at.Y>10 then
					extend(31,19,Vector3.yAxis)
				elseif math.abs(at.Z-8)>12 then
					extend(29.6,27.2,Vector3.xAxis)
				else
					position(p,at+V(extra,0,0))
				end
			elseif p.Name=="Ceiling_Lamp_Plate" then
				extend(29,22,Vector3.xAxis)
			end
		elseif group=="Emissive_Trim" and p.Name=="Lamp_Tube_Lamp" then
			extend(29,22,Vector3.xAxis)
		elseif group=="RoomLights" then
			position(p,at+V(extra/2,0,0))
		elseif group=="OuterShell" then
			if at.X>51 then
				position(p,at+V(extra,0,0))
			elseif at.X>40 then
				p.Size += V(extra,0,0)
				position(p,at+V(extra/2,0,0))
			end
		elseif group=="Collision" then
			if p.Name=="BayWall" and at.X>49 then
				position(p,at+V(extra,0,0))
			elseif p.Name=="BayWall" or p.Name=="BayDeck" or p.Name=="BayCeiling" then
				extend(29,22,Vector3.xAxis)
			end
		end
	end
	local stands: {BasePart} = {}
	local tableBase = Instance.new("Part")
	tableBase.Name = "BriefingTable"
	tableBase.Shape = Enum.PartType.Cylinder
	tableBase.Size = V(2.5,4.6,4.6)
	tableBase.CFrame = origin * CFrame.new(Bay.map+V(0,1.25,0)) * CFrame.Angles(0,0,math.pi/2)
	tableBase.Anchored, tableBase.CanTouch, tableBase.Transparency = true,false,1
	tableBase.Parent = solids
	for _, p in solids:GetChildren() do
		if not p:IsA("BasePart") then continue end
		local at = origin:PointToObjectSpace(p.Position)
		local side = math.sign(at.X)
		if p.Name == "Stand" then
			table.insert(stands, p)
		elseif p.Name == "Wall" and side > 0 then
			local length = if at.Z < 8 then 35.5 else 19.5
			p.Size = V(2,12,length)
			position(p,V(at.X,6, if at.Z < 8 then -32+length/2 else 32-length/2))
		elseif p.Name == "Stairs" then
			p.Size = V(8, p.Size.Y, p.Size.Z)
		elseif p.Name == "StairRail" then
			position(p, V(side*4.2,3,at.Z))
		elseif p.Name == "PlatformRail" and side == 0 then
			local rear = edge(1,-1)
			position(p,V(0,6,rear.Z))
			p.Size = V(11.2,8,0.26)
		elseif p.Name == "PlatformRail" and p.Size.X < 1 then
			local front = edge(side,1)
			position(p,V(side*5.6,5,(front.Z-9)/2))
			p.Size = V(0.26,8,-9-front.Z)
		elseif p.Name == "PlatformRail" then
			position(p,V(side*4.875,5,-9))
			p.Size = V(1.45,8,0.26)
		elseif p.Name == "Bridge" then
			p.Size = V(3.72,0.6,5.2)
			p.CFrame = origin * decks[side] * CFrame.new(0,-0.13,-0.4)
		elseif p.Name == "BridgeRail" then
			local a,b = edge(side,math.sign(at.Z+14.8))
			p.Size = V(0.2,8,(b-a).Magnitude)
			p.CFrame = origin * CFrame.lookAt((a+b)/2,b) * CFrame.new(0,2.8,0)
		end
	end
	if stands[1] then
		for i,station in Bay.stations do
			local p = stands[i] or stands[1]:Clone()
			p.CFrame = origin * station.stand * CFrame.new(0,4,0)
			p.Size = V(5.6,8,5.6)
			p.Parent = solids
			local plinth = tableBase:Clone()
			plinth.Name = "DemoBase"
			plinth.Size = V(2.7,4.15,4.15)
			position(plinth,station.demo+V(0,1.35,0))
			plinth.Parent = solids
		end
	end
	for _,p in pits:GetChildren() do
		if not p:IsA("BasePart") then continue end
		if p.Name == "Boarding_Stairs_Yellow" then
			-- Original handrails are all baked together.
			p.Transparency = 1
		elseif p.Name == "Boarding_Stairs_Deck" then
			p.Size = V(8,p.Size.Y,p.Size.Z)
		elseif p.Name == "Hatch_Bridge_Deck" then
			p.Size = V(3.72,p.Size.Y,5.2)
			p.CFrame *= CFrame.new(0,0,-0.4)
		elseif p.Name:match("^Slide_Rails_") then
			-- Clip each layer in the tilted collar frame, preserving the lower end.
			local cf = origin:ToObjectSpace(p.CFrame)
			local collar = collars[math.sign(cf.X)]
			local top = collar:PointToObjectSpace(cf.Position).Y + p.Size.Y/2
			local cut = top + (if p.Name=="Slide_Rails_Hazard" then 1.55 else 1.1)
			if cut > 0 and cut < p.Size.Y then
				p.Size -= V(0,cut,0)
				p.CFrame *= CFrame.new(0,-cut/2,0)
			end
		end
	end
	local posts: {[string]: boolean} = {}
	local function post(v: Vector3)
		local key = ("%.2f,%.2f,%.2f"):format(v.X,v.Y,v.Z)
		if posts[key] then return end
		posts[key] = true
		rail(v,v+V(0,2.9,0),0.16,false)
	end
	for _,i in {-1,1} do
		local function fence(a: Vector3, b: Vector3)
			local rise = V(0,2.9,0)
			post(a)
			post(b)
			rail(a+rise,b+rise,0.18,true)
			rail(a+rise*0.48,b+rise*0.48,0.09,false)
		end
		fence(V(i*4.15,0,-2.5),V(i*4.15,3.2,-9))
		fence(V(i*4.15,3.2,-9),V(i*5.6,3.2,-9))
		local front = edge(i,1)
		fence(V(i*5.6,3.2,-9),front)
		fence(edge(i,1))
		fence(edge(i,-1))
		local rear = edge(i,-1)
		fence(rear,V(0,3.2,rear.Z))
	end
	local doors = ship:FindFirstChild("Bay_Doors")
	if doors then
		for _,p in doors:GetChildren() do
			if not p:IsA("BasePart") then continue end
			local at = origin:PointToObjectSpace(p.Position)
			if math.abs(at.X) < 24 then continue end
			if p.Name:match("^Bay_Leaf") then -- both stand open
				position(p,V(at.X,at.Y,8+math.sign(at.Z-8)*6.05))
			elseif p.Name:match("^Bay_Door") then
				p.Size = V(p.Size.X*1.4,p.Size.Y,p.Size.Z)
			end
		end
	end
	armory(ship, origin)
	after(ship, origin)
	HallPlan.solids(ship, origin, solids)
	ship:SetAttribute("BayDressed",true)
end
return Bay
