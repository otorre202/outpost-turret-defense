--!strict
-- Coordinates relative to the imported Long Watch deck. Keep display art and walkable space together.
local Bay = {
	-- Each stand faces local -X. Keep the centre of the gallery open.
	stations = {
		{ stand = CFrame.new(39.1,0,-0.65)*CFrame.Angles(0,math.rad(70),0), demo = Vector3.new(33.25,0,2.2) },
		{ stand = CFrame.new(54,0,2.1)*CFrame.Angles(0,math.rad(16),0), demo = Vector3.new(47.55,0,2.1) },
		{ stand = CFrame.new(54,0,13.9)*CFrame.Angles(0,math.rad(-16),0), demo = Vector3.new(47.55,0,13.9) },
		{ stand = CFrame.new(39.1,0,16.65)*CFrame.Angles(0,math.rad(-70),0), demo = Vector3.new(33.25,0,13.8) },
	},
	extension = 8,
	map = Vector3.new(-16, 0, 15),
}
local V = Vector3.new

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
			if at.X < 24 then continue end
			if p.Name:match("^Bay_Leaf") then
				position(p,at + V(0,0,math.sign(at.Z-8)*1.3))
			elseif p.Name:match("^Bay_Door") then
				p.Size = V(p.Size.X*1.4,p.Size.Y,p.Size.Z)
			end
		end
	end
	ship:SetAttribute("BayDressed",true)
end
return Bay
