--!strict
-- Client-only Long Watch miniature and its two-station handling deck.
local Film = require(game:GetService("ReplicatedStorage").Shared.Rules.DropFilm)
local Yard = {}
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local steel, plate, chalk = Color3.fromRGB(48,58,73), Color3.fromRGB(125,141,157), Color3.fromRGB(199,205,202)
local recess, gold = Color3.fromRGB(17,24,35), Color3.fromRGB(233,164,49)
local ice, amber = Color3.fromRGB(86,213,255), Color3.fromRGB(255,160,57)
local neon, metal = Enum.Material.Neon, Enum.Material.Metal
local function factory(parent: Instance, frame: CFrame)
	return function(size: Vector3, at: CFrame, color: Color3, material: Enum.Material?, cylinder: boolean?): Part
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true,false,false,false,false
		if cylinder then p.Shape = Enum.PartType.Cylinder end
		p.Size, p.CFrame, p.Color, p.Material = size,frame*at,color,material or Enum.Material.SmoothPlastic
		p.Parent = parent
		return p
	end
end
local function ease(x: number): number
	x = math.clamp(x,0,1)
	return x*x*(3-2*x)
end
function Yard.ship(parent: Instance, stage: CFrame): Model
	local hull = Instance.new("Model")
	hull.Name = "Long Watch"
	local part = factory(hull,stage)
	local function shell(x: number,y: number,z: number,w: number,h: number,l: number,r: number,col: Color3)
		-- Continuous bevel seams along the keel.
		part(V(w-2*r,h,l),C(x,y,z),col)
		part(V(w,h-2*r,l),C(x,y,z),col)
		for _,i in {-1,1} do
			for _,j in {-1,1} do
				part(V(r*1.414,r*1.414,l),C(x+i*(w/2-r),y+j*(h/2-r),z)*A(0,0,math.pi/4),col)
			end
		end
	end
	local function disk(x: number,y: number,z: number,d: number,len: number,col: Color3,lit: boolean?)
		return part(V(len,d,d),C(x,y,z)*A(0,math.pi/2,0),col,if lit then neon else metal,true)
	end
	-- Keep the central 16 studs open all the way through the ventral collar.
	shell(0,26,-53,27,23,64,6,plate)
	shell(0,26,-53,28,6,65,1,steel)
	shell(0,27,45,35,29,59,7,plate)
	shell(0,34,-1,46,16,52,5,plate)
	for _,i in {-1,1} do
		shell(i*16,18,-2,16,16,46,4,steel)
		part(V(1.2,1,26),C(i*8.4,9.9,0),gold)
		part(V(.55,.25,21),C(i*9.6,9.8,0),ice,neon)
		for n=-2,2 do
			part(V(3,.3,1.2),C(i*13.5,9.9,n*4)*A(0,.45,0),plate)
		end
		-- Recessed service galleries, braces and illuminated pressure doors.
		part(V(1,7,39),C(i*23,25,-2),recess)
		for n=-2,2 do
			local z = n*7.7-2
			part(V(.6,5,5.9),C(i*23.6,25,z),steel)
			part(V(.6,3.8,4.6),C(i*24,25,z),recess)
			part(V(.4,4.1,.28),C(i*24.4,25,z-2.5),ice,neon)
			part(V(4,7,.85),C(i*24,25,z+3.6),plate)
			part(V(4,.8,7.7),C(i*24,21.3,z),chalk)
			part(V(5,1.2,7.7),C(i*24,28.7,z),plate)
		end
		for _,z in {-25,-22,19,22} do
			part(V(49,1.2,1.8),C(0,42,z),steel)
			part(V(1.6,19,1.8),C(i*24,31.9,z),steel)
		end
		-- Forked prow with central optical slot.
		shell(i*7.5,29,-76,11,16,25,3,chalk)
		part(V(.35,1,45),C(i*14.2,26,-53),ice,neon)
		part(V(.6,3,2),C(i*14,30,-67),gold)
		part(V(7.6,.24,1.65),C(i*3.8,37.59,-67),gold)
		disk(i*3,17,-87,.7,17,steel)
		disk(i*3,17,-95.5,.64,.6,amber,true)
		for n=0,6 do
			part(V(8,.2,.35),C(i*6,37.6,-60+n*1.1),steel)
		end
		-- Outboard paired drives and their mounting pylons.
		part(V(23,10,26),C(i*24,26,45),steel)
		shell(i*33,26,54,20,35,50,6,chalk)
		for _,z in {32,68} do shell(i*33,26,z,21,36,2,6,steel) end
		for _,h in {18,34} do
			disk(i*33,h,29,14,4,steel)
			disk(i*33,h,26.7,11,1,recess)
			disk(i*33,h,26,6,1,ice,true)
			disk(i*33,h,80,15,7,steel)
			disk(i*33,h,84,11,2,ice,true)
			for k=1,3 do
				local glow=disk(i*33,h,85+k*3,10-k*1.8,6,ice,true)
				glow.Transparency=.55+k*.11
			end
		end
		part(V(1,4,42),C(i*43.2,26,54),steel)
		part(V(.4,.5,31),C(i*43.8,26,54),ice,neon)
		for k=1,3 do part(V(.35,6,1.5),C(i*43,34,37+k*3)*A(.45,0,0),gold) end
	end
	-- Break broad panels into armoured service sections. Each sits on a real backing.
	shell(0,28,-86,10,14,2,2,steel)
	part(V(3,9,.5),C(0,29,-87.1),ice,neon)
	for _,i in {-1,1} do
		for n=0,3 do
			part(V(6.8,.26,8),C(i*3.6,37.7,-36-n*9),if n%2==0 then chalk else plate)
			part(V(2,.35,8),C(i*9.7,37.2,-36-n*9)*A(0,0,-i*.76),steel)
		end
		for n=0,4 do
			part(V(11,.4,7),C(i*11,42.2,-17+n*7.6),if n%2==0 then chalk else plate)
			part(V(10,.27,.6),C(i*10,42.48,-19+n*7.6),steel)
		end
		for n=0,3 do
			local z=39+n*8.6
			part(V(10,.38,8.2),C(i*33,43.6,z),plate)
			part(V(5,.25,5),C(i*33,43.9,z),steel)
			part(V(1,10,7.3),C(i*42.7,18,z),plate)
		end
		part(V(8,.4,2),C(i*33,43.9,34),gold)
		part(V(2,2,27),C(i*20.4,15,-.5),recess)
		for n=0,4 do
			part(V(6,1.3,3.5),C(i*15,10,-10+n*5),plate)
			part(V(4,.25,.25),C(i*15,9.22,-10+n*5),steel)
		end
		for _,z in {-61,-35,34,51} do
			part(V(9,1,6),C(i*5,if z<0 then 14.2 else 12.4,z),steel)
		end
		for n=0,2 do
			local z=2+n*5.6
			part(V(4,1.4,4.7),C(i*15,43.4,z),steel)
			part(V(3.4,1.8,3.6),C(i*15,44.5,z),plate)
			disk(i*15,44.6,z-3,.65,4,steel)
		end
	end
	for n=0,3 do
		part(V(21,1,3),C(0,40.5,43+n*6),steel)
	end
	part(V(17,4,15),C(0,41,28),steel)
	part(V(14,3,11),C(0,44,17)*A(-.47,0,0),plate)
	for _,z in {-42,-9} do
		local y=if z==-42 then 38 else 42
		part(V(2,13,13),C(0,y,z)*A(0,0,math.pi/2),steel,metal,true)
		shell(0,y+2.7,z,10,5,11,2,chalk)
		for _,x in {-2,2} do disk(x,y+2.7,z-10,1.2,14,steel) end
	end
	-- Command island, armoured brow, slotted glass and mast.
	-- Stern heat exchangers and the keel access spine.
	shell(0,26,75,28,22,3,4,steel)
	shell(0,26,77,23,16,2,3,recess)
	part(V(4,14,1),C(0,26,78),plate)
	for _,i in {-1,1} do
		for n=0,4 do
			part(V(7,.9,1.4),C(i*6.4,20.7+n*2.6,78.6)*A(.22,0,0),if n==2 then ice else plate,if n==2 then neon else metal)
		end
		for _,h in {18,34} do
			disk(i*33,h,84.7,12.8,1,plate)
			disk(i*33,h,85.45,10.6,.7,recess)
			disk(i*33,h,86,8.7,.65,ice,true)
			disk(i*33,h,25.6,9.2,.6,plate)
			disk(i*33,h,25.1,7.8,.6,steel)
			disk(i*33,h,24.6,5.6,.6,ice,true)
		end
		for n=0,5 do
			part(V(9,.38,4.5),C(i*6,40.85,41+n*5.5),if n%2==0 then chalk else plate)
		end
		part(V(2,2,28),C(i*13.5,39.2,54),steel)
		part(V(.3,.4,21),C(i*13.55,40.3,54),ice,neon)
		part(V(8,9,1),C(i*7.5,29,-88.65),steel)
		part(V(6,7,1.2),C(i*7.5,29,-89.1),plate)
		for n=0,3 do part(V(4.3,.52,.23),C(i*7.5,26.7+n*1.5,-89.8),recess) end
	end
	shell(0,45,28,18,15,16,4,plate)
	shell(0,54,26,25,6,18,2,steel)
	part(V(26,1,19),C(0,57.5,26),chalk)
	for i=-3,3 do part(V(2.6,2.5,.35),C(i*3,54,16.9),ice,neon) end
	for i=-1,1 do
		part(V(.35,10,.35),C(i*6,62,27),plate)
		part(V(.5,.5,.5),C(i*6,67,27),amber,neon)
	end
	part(V(9,1,2),C(0,63,27),plate)
	hull.Parent = parent
	return hull
end

export type Bay = {
	step: (number) -> (CFrame, CFrame, number),
	pose: (number) -> (CFrame, {[string]: Vector3}, {[string]: Vector3}, number),
	destroy: () -> (),
}

function Yard.bay(parent: Instance, template: Model, side: number): Bay
	local room = Instance.new("Model")
	room.Name = "Transfer deck"
	local base = C(0,3200,0)
	local part = factory(room,base)
	local lane = side*9
	local other = template:Clone()
	for _,v in other:GetDescendants() do
		if v:IsA("BasePart") then v.Anchored,v.CanCollide,v.CanTouch,v.CanQuery=true,false,false,false end
	end
	other:PivotTo(base*C(-lane,9.5,0))
	other.Parent = room
	part(V(47,1,19),C(0,8.45,-15),steel,metal)
	part(V(47,1,9),C(0,8.45,10),steel)
	part(V(47,25,.8),C(0,19,9),recess)
	part(V(47,1,35),C(0,32,0),steel)
	for _,i in {-1,1} do
		part(V(17,1,12),C(i*14,8.45,0),steel)
		part(V(1,25,38),C(i*22,19,-4),steel)
		part(V(9,.6,9),C(i*9,9.2,0),plate,metal)
		part(V(.23,.12,10),C(i*5.6,9,0),amber,neon)
		for n=1,6 do
			local h = .69*n
			part(V(5.2,h,1.05),C(i*9,8.95+h/2,n-10.1),plate,Enum.Material.DiamondPlate)
			part(V(4.7,.09,.07),C(i*9,8.85+h,n-10.65),if n==6 then amber else ice,neon)
		end
		for k=-2,2 do
			part(V(2,21,.8),C(9*i+k*3,20,8.35),steel)
			part(V(.15,11,.18),C(9*i+k*3,19,7.85),if k==0 then amber else ice,neon)
		end
		for _,x in {5.9,12.1} do
			part(V(.13,.13,7.3),C(x*i,13,-6.9)*A(-.57,0,0),gold)
			for _,n in {0,1} do part(V(.14,2.7,.14),C(x*i,9.8+3.7*n,-9.8+5.6*n),gold) end
		end
		for k=0,3 do
			local z=6-k*7
			part(V(1.4,23,1.6),C(i*19,20,z),plate,metal)
			part(V(.3,15,.4),C(i*18.2,19,z),ice,neon)
			part(V(8,1.4,1.7),C(i*16.6,29,z)*A(0,0,i*-.75),plate)
			part(V(28,1,1.4),C(0,31,z),plate)
		end
		local lamp=part(V(.5,.6,9),C(i*16,24,-5),chalk,neon)
		local wash = Instance.new("PointLight")
		wash.Range,wash.Brightness,wash.Color,wash.Parent=21,1.25,if i==side then Color3.fromRGB(255,219,180) else ice,lamp
		part(V(35,.9,.9),C(0,29,i*2),steel,metal)
		part(V(34,.14,.2),C(0,28.5,i*2),amber,neon)
	end
	part(V(11,14,.5),C(0,2,5.8),recess)
	part(V(11,1,11),C(0,-4,0),recess)
	for _,k in {-1,1} do
		part(V(.6,14,11),C(k*5.8,2,0),steel)
		for n=0,4 do part(V(.2,.14,10),C(k*5.46,8-n*2,0),ice,neon) end
		for n=0,6 do
			part(V(.6,.12,.3),C(6.3*k,9.08,n*1.3-4)*A(0,.45,0),gold)
		end
	end
	local mast=part(V(2,1,2),C(),gold)
	local head=part(V(6,1.2,5.1),C(),steel,metal)
	local carriage=part(V(6,2.2,6),C(),gold)
	local hinges, jaws, rods, pistons = {}, {}, {}, {}
	for i=1,2 do
		hinges[i]=part(V(1.8,1.9,1.9),C(),plate,metal,true)
		jaws[i]=part(V(.85,3.7,1.4),C(),gold)
		rods[i]=part(V(.52,1,.52),C(),chalk,metal)
		pistons[i]=part(V(.96,1,.96),C(),steel,metal)
	end
	room.Parent=parent
	local function step(s: number): (CFrame,CFrame,number)
		local pod=Film.transfer(s,side)
		local lock=ease((s+2.52)/.36)
		local back=ease((s+.21)/.21)
		local y=pod.Y+16.3+1.65*(1-lock)+2*back
		local high=30.2
		local x=pod.X
		carriage.CFrame=base*C(x,high,0)
		head.CFrame=base*C(x,y,0)
		mast.Size=V(1.6,high-y,1.6)
		mast.CFrame=base*C(x,(high+y)/2,0)
		for i=1,2 do
			local k=if i==1 then -1 else 1
			local hinge=base*C(x+2.8*k,y,0)
			hinges[i].CFrame=hinge*A(0,math.pi/2,0)
			jaws[i].CFrame=hinge*A(0,0,k*(.21+.69*(1-lock+back)))*C(0,-1.65,0)
			rods[i].Size=V(.52,high-y,.52)
			rods[i].CFrame=base*C(x+k*1.75,(high+y)/2,0)
			pistons[i].Size=V(.96,(high-y)*.56,.96)
			pistons[i].CFrame=base*C(x+k*1.75,high-(high-y)*.28,0)
		end
		local view: CFrame
		local lens: number
		if s < -2.65 then
			local u=ease((s+4.75)/2.10)
			view=CFrame.lookAt(V(lane-side*(8-3.2*u),15.3+1.65*u,-17+5.6*u),V(lane,14.7+1.8*u,-5+3.7*u))
			lens=30+3*u
		else
			local u=ease((s+2.65)/2.65)
			view=CFrame.lookAt(V(-side*(1+4*u),21+4*u,-26),V(x*.72,20.9-4.3*u,0))
			lens=21+2*u
		end
		return base*pod,base*view,lens
	end
	local walkA={LeftHip=V(39,0,0),RightHip=V(-14,0,0),LeftKnee=V(-54,0,0),RightShoulder=V(29,0,0),LeftShoulder=V(-19,0,0),Waist=V(-9,0,0)}
	local walkB={RightHip=V(39,0,0),LeftHip=V(-14,0,0),RightKnee=V(-54,0,0),LeftShoulder=V(29,0,0),RightShoulder=V(-19,0,0),Waist=V(-9,0,0)}
	local turn={LeftShoulder=V(24,0,-36),RightShoulder=V(26,0,36),LeftElbow=V(50,0,0),RightElbow=V(45,0,0),Neck=V(0,20*side,0)}
	local sit={LeftHip=V(87,0,0),RightHip=V(87,0,0),LeftKnee=V(-87,0,0),RightKnee=V(-87,0,0),LeftShoulder=V(35,0,-8),RightShoulder=V(35,0,8),LeftElbow=V(55,0,0),RightElbow=V(55,0,0)}
	local function pose(s: number)
		local u=math.clamp((s+4.75)/1.16,0,1)
		local rotate=ease((s+3.7)/.57)
		local settle=ease((s+3.32)/.56)
		local bob=math.abs(math.sin(u*math.pi*5))
		local z=-9.7+6.3*u+1.65*rotate+1.6*settle
		local cf=base*C(lane,12.1+4*u+.17*bob-.46*settle,z)*A(0,math.pi*(1-rotate)*side,0)
		if s < -3.59 then return cf,walkA,walkB,.5-.5*math.cos(u*5*math.pi) end
		if s < -3.32 then return cf,walkB,turn,ease((s+3.59)/.27) end
		return cf,turn,sit,settle
	end
	return {step=step,pose=pose,destroy=function() room:Destroy() end}
end

return Yard
