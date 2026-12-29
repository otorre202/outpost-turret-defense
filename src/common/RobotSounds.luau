--!strict
-- What a trooper sounds like when it is hit and when it dies (RobotSpawner plays them, each client loads them ahead: Outpost/GunSound).
-- Pro Sound Effects (Creator Store). A hit rings on its hollow plates; a death is a small blast and the metal it tears, each picked apart.
local Takes = require(script.Parent:WaitForChild("Takes"))

local RobotSounds = {}
RobotSounds.STRUCK = Takes.new({ -- Robot Impact Hollow Metal Hits 3 and 4, Metal Impacts Hard Clanking Hits 4, 11 and 12, Metal Plate Impact Manhole Hit 2
	{ id = 9118269934, loud = 0.483 }, { id = 9118270242, loud = 0.291 }, { id = 9116710756, from = 0.43, loud = 0.205 },
	{ id = 9116711279, from = 0.07, loud = 0.184 }, { id = 9116711303, loud = 0.236 }, { id = 9116751108, loud = 0.215 },
})
RobotSounds.BURST = Takes.new({ -- Mortar Explosion 3, 5 and 4, Whoosh Explosion 1
	{ id = 9116973611, from = 0.03, loud = 0.226 }, { id = 9116973607, loud = 0.192 }, { id = 9116973593, loud = 0.199 }, { id = 9120705982, from = 0.03, loud = 0.349 },
})
RobotSounds.TORN = Takes.new({ -- Robot Impact Miscellaneous Metal Clangs, Metal Impact Heavy Clunking Hits 4 and 1, Hard Metal Clanking Impacts 11
	{ id = 9125819216, loud = 0.439 }, { id = 9116673944, loud = 0.568 }, { id = 9116673678, loud = 0.7 }, { id = 9114776906, from = 1.76, loud = 0.271 },
})

return RobotSounds
