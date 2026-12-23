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
		end,
	}
end
