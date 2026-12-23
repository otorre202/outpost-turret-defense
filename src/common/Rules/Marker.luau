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

return Marker
