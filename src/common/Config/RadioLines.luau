--!strict
-- What is said over the radio, and by whom. The server names a line next to the words on screen: Net.fireAll("UINotice", words, line, lane).
-- Outpost/Radio speaks it with Roblox's own text to speech, so nothing is uploaded. Roblox makes only 1 + 6 per player of them a
-- minute, so a line is made once, in this order: what you hear first and need most comes first.
export type Line = { name: string, who: string, text: string, urgent: boolean? } -- urgent: cuts off whoever is talking

local RadioLines = {}

-- voice: Roblox's own list (3 and 5 US men, 4 a US woman). speed and pitch (semitones) of the speech.
RadioLines.WHO = {
	Command = { title = "FLEET COMMANDER", voice = "3", speed = 1.08, pitch = -3 },
	Watch = { title = "LONG WATCH", voice = "4", speed = 1.2, pitch = 0 },
	Pilot = { title = "PILOT", voice = "5", speed = 1.25, pitch = 0 },
}

RadioLines.LINES = {
	{ name = "Hold", who = "Command", text = "Boots on the ground. Hold that beachhead. Your ride home is three minutes out." },
	{ name = "Dropship", who = "Watch", text = "Enemy dropship inbound." },
	{ name = "the Beach", who = "Watch", text = "The Beach!" },
	{ name = "the Crash", who = "Watch", text = "The Crash!" },
	{ name = "the Gully", who = "Watch", text = "The Gully!" },
	{ name = "Extract", who = "Command", text = "Soldier, this is your commander. Your ship is ready. Call it in, and get to extraction. That's an order!", urgent = true },
	{ name = "Strike", who = "Pilot", text = "Strike incoming! Clear the line!", urgent = true },
	{ name = "Follow", who = "Command", text = "Your ship is on its way down. Head for the blue smoke. Move, move!", urgent = true },
	{ name = "Hurt", who = "Watch", text = "Your vitals are dropping. Get to cover!", urgent = true },
	{ name = "Landed", who = "Pilot", text = "I'm on the ground. Get aboard, now!", urgent = true },
	{ name = "the Cliffs", who = "Watch", text = "The Cliffs!" },
	{ name = "the Shore", who = "Watch", text = "The Shore!" },
	{ name = "Tank", who = "Watch", text = "Warning. Enemy armor on the road.", urgent = true },
	{ name = "Gunship", who = "Watch", text = "Warning! Gunship inbound. Find cover!", urgent = true },
	{ name = "Threat", who = "Watch", text = "They're sending more. Threat level rising." },
	{ name = "ShipDown", who = "Watch", text = "Dropship down. Good shooting." },
	{ name = "TankDown", who = "Command", text = "Armor destroyed. Outstanding." },
	{ name = "Guardian", who = "Pilot", text = "Guardian inbound. Keep your head down." },
	{ name = "Waiting", who = "Command", text = "Command to squad. Your ship is still waiting. Don't die for a few more points. Get out of there." },
	{ name = "GuardianDown", who = "Watch", text = "We've lost the Guardian." },
	{ name = "Left", who = "Pilot", text = "I can't stay. I'm coming back for you. Hold on!" },
	{ name = "ManDown", who = "Watch", text = "Soldier down! Get to them!", urgent = true },
	{ name = "Crawler", who = "Watch", text = "Warning! Something big is walking in. Three legs. Shoot what glows!", urgent = true },
	{ name = "CrawlerDown", who = "Command", text = "The crawler is down! Best thing I've seen all day, soldier." },
	{ name = "Gold", who = "Watch", text = "Golden trooper on the move. Don't let it get away!" },
	{ name = "Called off", who = "Pilot", text = "No targets. Strike called off." },
} :: { Line }

local byName: { [string]: Line } = {}
for _, line in RadioLines.LINES do
	byName[line.name] = line
end

function RadioLines.get(name: string?): Line?
	return if name then byName[name] else nil
end

return RadioLines
