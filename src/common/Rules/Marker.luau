--!strict
-- Where a marker for something in the world sits on the screen, and how big the HUD is drawn on it. Pure.
local Marker = {}

-- point: Camera:WorldToViewportPoint (z < 0 = behind you). It stays `margin` pixels inside the screen, so something behind or
-- beside you still shows on the edge to turn towards.
function Marker.place(point: Vector3, screen: Vector2, margin: Vector2): Vector2
	local mid = screen / 2
	local off = Vector2.new(point.X, point.Y) - mid
	if point.Z < 0 then
		off = -off -- behind you the projection is mirrored
	end
	local room = mid - margin
	local over = math.max(math.abs(off.X) / room.X, math.abs(off.Y) / room.Y)
	if point.Z < 0 and over < 1 then
		over = if over > 0 then over else 1 -- straight behind: out to the edge as well
		if off.Magnitude == 0 then
			off = Vector2.new(0, room.Y)
		end
	elseif over <= 1 then
		return mid + off
	end
	return mid + off / over
end

-- The HUD's plates are drawn for a screen of about 1500 x 850: smaller on a phone, larger on a big monitor.
function Marker.scale(screen: Vector2): number
	return math.clamp(math.min(screen.X / 1500, screen.Y / 850), 0.8, 1.6)
end

-- A sign on a thing in the world: a small phone has less room for it between the buttons.
function Marker.sign(screen: Vector2): number
	return if screen.Y < 500 then 0.68 else Marker.scale(screen)
end

-- On the motion tracker: where something `to` studs away (world) sits on a disc of radius 1 with ahead at the top.
-- Second result: it is really that near. Otherwise it is on the rim, pointing the way.
function Marker.track(look: Vector3, to: Vector3, range: number): (Vector2, boolean)
	local ahead = Vector2.new(look.X, look.Z)
	ahead = if ahead.Magnitude > 1e-3 then ahead.Unit else Vector2.new(0, -1)
	local flat = Vector2.new(to.X, to.Z) / range
	local at = Vector2.new(flat.X * -ahead.Y + flat.Y * ahead.X, -(flat.X * ahead.X + flat.Y * ahead.Y))
	return if at.Magnitude > 1 then at.Unit else at, at.Magnitude <= 1
end

-- Piece i of n of a gauge that follows the curve of the visor: its middle, from the top centre, and its tilt in degrees.
function Marker.arc(i: number, n: number, width: number, sag: number): (Vector2, number)
	local t = (2 * i - 1) / n - 1
	return Vector2.new(width / 2 * t, sag * t * t), math.deg(math.atan(4 * sag * t / width))
end

return Marker
