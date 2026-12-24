--!strict
-- The lit edge of your helmet. Visor.client moves it with your head; the instruments lag behind the other way.
local Helmet = {}
local ICE = Color3.fromRGB(123,214,255)
local INK = Color3.fromRGB(5,16,29)
local V = Vector2.new

function Helmet.block(parent: Instance, name: string, center: Vector2, size: Vector2, color: Color3, clear: number, angle: number?): Frame
	local f = Instance.new("Frame")
	f.Name, f.AnchorPoint = name, V(0.5,0.5)
	f.Size, f.Position = UDim2.fromOffset(size.X,size.Y), UDim2.fromOffset(center.X,center.Y)
	f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel = color,clear,0
	f.Rotation, f.Parent = angle or 0,parent
	return f
end

function Helmet.line(parent: Instance, a: Vector2, b: Vector2, width: number, color: Color3, clear: number): Frame
	local d = b-a
	return Helmet.block(parent,"Trace",(a+b)/2,V(d.Magnitude+0.7,width),color,clear,math.deg(math.atan2(d.Y,d.X)))
end

function Helmet.mount(gui: ScreenGui): Frame
	local shell = Instance.new("Frame")
	shell.Name, shell.Size, shell.BackgroundTransparency = "Seal", UDim2.fromScale(1,1),1
	shell.Visible, shell.Parent = false,gui
	local function draw()
		local w,h = shell.AbsoluteSize.X,shell.AbsoluteSize.Y
		if w<1 or h<1 then return end
		shell:ClearAllChildren()
		local s = math.clamp(h/810,0.65,1.65)
		for _,bottom in {false,true} do
			local shade = Helmet.block(shell,"Liner",V(w/2,if bottom then h*0.922 else h*0.078),V(w,h*0.156),INK,0)
			local g = Instance.new("UIGradient")
			g.Rotation = if bottom then -90 else 90
			g.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0,0.04),NumberSequenceKeypoint.new(0.46,0.57),NumberSequenceKeypoint.new(1,1)})
			g.Parent = shade
			for _,side in {-1,1} do
				local function pt(x: number,y: number): Vector2
					return V(w*(0.5+side*x),if bottom then h-y else y)
				end
				local vertices = if bottom then {pt(0,37*s),pt(0.10,37*s),pt(0.13,13*s),pt(0.31,20*s),pt(0.35,40*s),pt(0.475,40*s),pt(0.51,85*s)}
					else {pt(0,60*s),pt(0.18,60*s),pt(0.205,36*s),pt(0.36,39*s),pt(0.39,62*s),pt(0.51,79*s)}
				for i=2,#vertices do
					local a,b = vertices[i-1],vertices[i]
					Helmet.line(shell,a,b,10*s,INK,0.39)
					Helmet.line(shell,a,b,5*s,Color3.fromRGB(64,162,226),0.73)
					Helmet.line(shell,a,b,math.max(1,1.55*s),ICE,0.19)
				end
				local ridge = if bottom then 30 else 27
				Helmet.line(shell,pt(0.37,ridge*s),pt(0.46,ridge*s),1.4*s,ICE,0.59)
				Helmet.line(shell,pt(0.46,ridge*s),pt(0.51,(ridge+45)*s),1.4*s,ICE,0.59)
				local rim = if bottom then 12 else 15
				Helmet.line(shell,pt(0.14,rim*s),pt(0.16,-3*s),s,ICE,0.5)
				Helmet.line(shell,pt(0.14,rim*s),pt(0.065,rim*s),s,ICE,0.61)
				for i=0,4 do
					Helmet.block(shell,"Notch",pt(0.055-i*0.005,rim*s),V(2*s,5*s),ICE,0.39,side*26)
				end
			end
		end
	end
	shell:GetPropertyChangedSignal("AbsoluteSize"):Connect(draw)
	draw()
	return shell
end
return Helmet
