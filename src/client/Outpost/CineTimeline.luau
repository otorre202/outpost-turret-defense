--!strict
-- Runs one cutscene: ready, playing, then done, never back. Markers fire once each, in order, at their story second.
-- Everything the scene makes is handed to own(), and finish() clears it up exactly once, whoever calls it: the end of
-- the story, a skip, the server landing you early, a newer scene, or an error.
local CineTimeline = {}

export type State = "ready" | "playing" | "done"
export type Timeline = {
	state: State,
	at: (s: number, run: () -> (), keepIfLate: boolean?) -> (),
	own: (thing: Instance | RBXScriptConnection | () -> ()) -> (),
	step: (s: number) -> (),
	finish: () -> boolean, -- false: it was already done
}
type Marker = { s: number, run: () -> (), keep: boolean, order: number }

-- A one-off this many story seconds old is dropped, not played: joining late must not set off every sound at once.
local STALE = 0.6

function CineTimeline.new(name: string): Timeline
	local markers: { Marker } = {}
	local owned: { any } = {}
	local sorted, nextOne = false, 1
	local self = { state = "ready" } :: Timeline
	local function try(run: () -> ())
		local ok, err = pcall(run)
		if not ok then
			warn(`[{name}] {err}`)
		end
	end
	-- keepIfLate: it changes how the world looks, so it has to happen however late we are.
	function self.at(s, run, keepIfLate)
		if s < math.huge then
			table.insert(markers, { s = s, run = run, keep = keepIfLate == true, order = #markers })
			sorted = false
		end
	end
	function self.own(thing)
		if self.state == "done" then -- built after the scene ended: never leave it in the world
			if typeof(thing) == "function" then try(thing) elseif typeof(thing) == "Instance" then thing:Destroy() else (thing :: any):Disconnect() end
			return
		end
		table.insert(owned, thing)
	end
	function self.step(s)
		if self.state == "done" then
			return
		end
		self.state = "playing"
		if not sorted then
			table.sort(markers, function(a, b)
				return if a.s == b.s then a.order < b.order else a.s < b.s
			end)
			sorted = true
		end
		while self.state == "playing" and markers[nextOne] and markers[nextOne].s <= s do
			local m = markers[nextOne]
			nextOne += 1
			if m.keep or s - m.s < STALE then
				try(m.run)
			end
		end
	end
	function self.finish()
		if self.state == "done" then
			return false
		end
		self.state = "done"
		for i = #owned, 1, -1 do -- last made, first cleared
			local thing = owned[i]
			if typeof(thing) == "function" then
				try(thing)
			elseif typeof(thing) == "Instance" then
				thing:Destroy()
			else
				thing:Disconnect()
			end
		end
		table.clear(owned)
		return true
	end
	return self
end

return CineTimeline
