--!strict
-- The craft that takes players home (FerryRules): called by one of them, it comes, waits, lifts off and is gone. PhaseService decides who
-- may board and pays them out; this keeps the clock, the seats and the prompts on its sides.
-- Clients draw it, and the film for whoever is on it (Outpost/Ferry.client), from a model in Workspace.FriendlyAir named Ferry: Spot (where),
-- Born (server time it was called; moves on with every pause), Leaves (seconds after that, once it is known), and for each taken seat
-- Seat1 to Seat4 (UserId) with Seat1At and so on (when, in the same seconds).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Rules = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("FerryRules"))

local Ferry = {}
Ferry.onBoard = nil :: ((player: Player) -> ())? -- somebody wants a seat
Ferry.onLeave = nil :: (() -> ())? -- it lifts off now
Ferry.onHome = nil :: ((player: Player) -> ())? -- this one's film is over

type Craft = { model: Model, spot: Vector3, t: number, born: number, leaves: number?, up: boolean, seats: { [number]: Player }, taken: number, doors: { BasePart } }
local craft: Craft? = nil

function Ferry.call(spot: Vector3)
	Ferry.clear()
	local model, now = Instance.new("Model"), Workspace:GetServerTimeNow()
	model.Name = "Ferry"
	model:SetAttribute("Spot", spot)
	model:SetAttribute("Born", now)
	craft = { model = model, spot = spot, t = 0, born = now, leaves = nil, up = false, seats = {}, taken = 0, doors = {} }
	model.Parent = Workspace:WaitForChild("FriendlyAir")
end

-- Seconds until you can board, and until it leaves (nil: it waits its full time). Both nil: there is none.
function Ferry.times(): (number?, number?)
	local c = craft
	if not c then
		return nil, nil
	end
	return math.max(0, Rules.COMES - c.t), math.max(0, (c.leaves or Rules.COMES + Rules.STAYS) - c.t)
end

function Ferry.near(at: Vector3): boolean
	local c = craft
	if not c then
		return false
	end
	local d = at - c.spot
	return Vector2.new(d.X, d.Z).Magnitude <= Rules.NEAR and math.abs(d.Y) < 14
end

-- It lifts off this many seconds from now, or sooner if it was going to.
function Ferry.leaveIn(seconds: number)
	local c = craft
	if c and not c.up then
		c.leaves = math.min(c.leaves or math.huge, c.t + seconds)
		c.model:SetAttribute("Leaves", c.leaves)
	end
end

-- A seat for this player. False: not landed, gone, or full. lifted: carried on, so already sitting; else it waits until he does.
-- A seat is given out once: whoever skips his film leaves his picture on it, for the others' films.
function Ferry.seat(player: Player, lifted: boolean?): boolean
	local c = craft
	if not c or c.up or c.t < Rules.COMES or c.taken >= Rules.SEATS then
		return false
	end
	c.taken += 1
	c.seats[c.taken] = player
	if c.leaves and not lifted then
		c.leaves = math.max(c.leaves, c.t + Rules.CLIMB)
		c.model:SetAttribute("Leaves", c.leaves)
	end
	c.model:SetAttribute(`Seat{c.taken}At`, if lifted then c.t - Rules.SAT else c.t)
	c.model:SetAttribute("Seat" .. c.taken, player.UserId) -- last: the clients wait for this one
	return true
end

function Ferry.riders(): { Player }
	local list = {}
	for _, player in if craft then craft.seats else {} do
		table.insert(list, player)
	end
	return list
end

-- This one is home, or has left the game.
function Ferry.done(player: Player)
	for i, other in if craft then craft.seats else {} do
		if other == player then
			(craft :: Craft).seats[i] = nil
		end
	end
end

local function doors(c: Craft)
	local ground = Rules.ground(c.spot)
	for _, s in { 1, -1 } do
		local door, prompt = Instance.new("Part"), Instance.new("ProximityPrompt")
		door.Name, door.Anchored, door.CanCollide, door.CanQuery, door.CanTouch, door.Transparency, door.Size = "Door", true, false, false, false, 1, Vector3.one
		door.CFrame = ground * CFrame.new(s * 7.5, Rules.HOVER + 2.4, -3.4)
		prompt.Name, prompt.ActionText, prompt.ObjectText, prompt.HoldDuration = "Board", "Climb aboard", "Ride home", 0.2
		prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Parent = Rules.REACH, false, door
		prompt.Triggered:Connect(function(player)
			if Ferry.onBoard then
				Ferry.onBoard(player)
			end
		end)
		door.Parent = c.model
		table.insert(c.doors, door)
	end
end

-- dt: unpaused seconds. Returns true once it has lifted off and everybody on it is home.
function Ferry.tick(dt: number): boolean
	local c = craft
	if not c then
		return false
	end
	c.t += dt
	local born = Workspace:GetServerTimeNow() - c.t
	if math.abs(born - c.born) > 0.05 then -- there was a pause
		c.born = born
		c.model:SetAttribute("Born", born)
	end
	if c.t >= Rules.COMES and #c.doors == 0 then
		doors(c)
	elseif not c.leaves and c.t >= Rules.COMES + Rules.STAYS then
		Ferry.leaveIn(0)
	end
	local leaves = c.leaves
	if not leaves or c.t < leaves then
		return false
	end
	if not c.up then
		if Ferry.onLeave then
			Ferry.onLeave() -- first: it may still seat somebody
		end
		c.up = true
		for _, door in c.doors do
			door:Destroy()
		end
	end
	if c.t >= leaves + Rules.FILM and Ferry.onHome then
		for _, player in Ferry.riders() do
			Ferry.onHome(player)
		end
	end
	if c.t < leaves + Rules.FILM and (#Ferry.riders() > 0 or c.t < leaves + Rules.T.space) then -- empty, it still flies out of sight
		return false
	end
	Ferry.clear()
	return true
end

function Ferry.clear()
	local c = craft
	craft = nil
	if c then
		c.model:Destroy()
	end
end

Players.PlayerRemoving:Connect(Ferry.done)

return Ferry
