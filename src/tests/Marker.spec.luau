--!strict
return function(Shared: any)
	local Marker = require(Shared.Rules.Marker) :: any
	local screen, margin = Vector2.new(667, 375), Vector2.new(70, 60)
	return {
		["a point in view keeps its place"] = function(t)
			t.near((Marker.place(Vector3.new(300, 200, 10), screen, margin) - Vector2.new(300, 200)).Magnitude, 0, 1e-3)
		end,
		["a point off to the right sits on the right edge"] = function(t)
			local at = Marker.place(Vector3.new(3000, 187.5, 10), screen, margin)
			t.near(at.X, 667 - 70, 1e-3)
			t.near(at.Y, 187.5, 1e-3)
		end,
		["behind you it is on the edge, on the side to turn to"] = function(t)
			t.near(Marker.place(Vector3.new(300, 187.5, -10), screen, margin).X, 667 - 70, 1e-3)
			t.near(Marker.place(Vector3.new(333.5, 187.5, -10), screen, margin).Y, 375 - 60, 1e-3)
		end,
		["the HUD shrinks on a phone and grows on a big monitor, within limits"] = function(t)
			t.near(Marker.scale(screen), 0.8, 1e-6)
			t.near(Marker.scale(Vector2.new(1500, 850)), 1, 1e-6)
			t.near(Marker.scale(Vector2.new(3840, 2160)), 1.6, 1e-6)
			t.near(Marker.sign(Vector2.new(667, 375)), 0.68, 1e-6)
			t.near(Marker.sign(Vector2.new(1500, 850)), 1, 1e-6)
		end,
		["the motion tracker turns with you"] = function(t)
			local north, east = Vector3.new(0, 0, -1), Vector3.new(1, 0, 0)
			local at, near = Marker.track(north, Vector3.new(0, 5, -40), 80)
			t.near((at - Vector2.new(0, -0.5)).Magnitude, 0, 1e-6, "ahead is up")
			t.eq(near, true)
			t.near((Marker.track(north, Vector3.new(40, 0, 0), 80) - Vector2.new(0.5, 0)).Magnitude, 0, 1e-6, "right is right")
			t.near((Marker.track(east, Vector3.new(40, 0, 0), 80) - Vector2.new(0, -0.5)).Magnitude, 0, 1e-6, "turned to face it")
			t.near((Marker.track(east, Vector3.new(0, 0, -40), 80) - Vector2.new(-0.5, 0)).Magnitude, 0, 1e-6)
			local far, inside = Marker.track(north, Vector3.new(0, 0, 900), 80)
			t.near((far - Vector2.new(0, 1)).Magnitude, 0, 1e-6, "far behind: on the rim")
			t.eq(inside, false)
			local straightUp = Marker.track(Vector3.yAxis, Vector3.new(1, 0, 1), 80)
			t.ok(straightUp == straightUp, "looking straight up is not NaN")
		end,
		["a visor gauge is level in the middle and droops evenly at both ends"] = function(t)
			local a, ta = Marker.arc(1, 21, 400, 14)
			local b, tb = Marker.arc(21, 21, 400, 14)
			local mid, tm = Marker.arc(11, 21, 400, 14)
			t.near(a.X, -b.X, 1e-4)
			t.near(a.Y, b.Y, 1e-4)
			t.near(ta, -tb, 1e-4)
			t.ok(tb > 0 and tb < 12, "clockwise on the right, gentle")
			t.near(mid.Magnitude, 0, 1e-4)
			t.near(tm, 0, 1e-4)
		end,
	}
end
