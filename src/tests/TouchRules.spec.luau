--!strict
return function(Shared: any)
	local Rules = require(Shared.Rules.TouchRules) :: any
	local PHONE = Vector2.new(667, 375)
	return {
		["the usual buttons fit a small phone without touching"] = function(t)
			local usual = Rules.usual(Vector2.new(607, 320), 70)
			for name, a in usual do
				t.eq(Rules.inside(a.center, a.size, PHONE), a.center, name .. " is on the screen")
				for other, b in usual do
					local d = a.center - b.center
					t.ok(name == other or math.max(math.abs(d.X), math.abs(d.Y)) >= (a.size + b.size) / 2, `{name} and {other} overlap`)
				end
			end
		end,
		["a later button finds room in your own layout"] = function(t)
			local mine = { { center = Vector2.new(445, 290), size = 116 }, { center = Vector2.new(471, 190), size = 80 }, { center = Vector2.new(471, 95), size = 80 }, { center = Vector2.new(593, 105), size = 80 }, { center = Vector2.new(593, 201), size = 80 }, { center = Vector2.new(593, 306), size = 90 } }
			local panels = { Rect.new(485, 62, 652, 118), Rect.new(290, 145, 376, 231) }
			for _, want in { Vector2.new(452, 179), Vector2.new(452, 111), Vector2.new(520, 43) } do
				local at = Rules.free(want, 56, mine, panels, PHONE)
				t.eq(Rules.inside(at, 56, PHONE), at)
				for _, b in mine do
					t.ok((b.center - at).Magnitude >= (b.size + 56) / 2, "covers another button")
				end
				for _, p in panels do
					t.ok(at.X + 28 <= p.Min.X or at.X - 28 >= p.Max.X or at.Y + 28 <= p.Min.Y or at.Y - 28 >= p.Max.Y, "covers a panel")
				end
				table.insert(mine, { center = at, size = 56 })
			end
			t.eq(Rules.free(Vector2.new(200, 200), 56, mine, panels, PHONE), Vector2.new(200, 200), "nothing in the way: it stays")
		end,
		["a button dragged off the edge stays whole"] = function(t)
			t.eq(Rules.inside(Vector2.new(-50, 900), 80, PHONE), Vector2.new(40, 335))
			t.eq(Rules.inside(Vector2.new(300, 200), 80, PHONE), Vector2.new(300, 200))
		end,
		["buttons get bigger and smaller in even steps, within limits"] = function(t)
			t.near(Rules.resize(1, 1), 1.1, 1e-9)
			t.near(Rules.resize(1, -1), 0.9, 1e-9)
			local n = 1
			for _ = 1, 40 do n = Rules.resize(n, 1) end
			t.eq(n, Rules.MOST)
			for _ = 1, 40 do n = Rules.resize(n, -1) end
			t.eq(n, Rules.LEAST)
			local saved = Rules.clean({ Fire = { 0.2, 0.5, Rules.MOST }, Calls = { 0.1, 0.2, Rules.LEAST }, Fade = { 0.4 } })
			t.eq(saved.Fire[3], Rules.MOST)
			t.eq(saved.Calls[3], Rules.LEAST)
			t.eq(saved.Fade[1], 0.4)
		end,
		["a wide block stays whole too"] = function(t)
			t.eq(Rules.inside(Vector2.new(0, 0), Vector2.new(180, 86), PHONE), Vector2.new(90, 43))
		end,
		["only known buttons with real places are saved"] = function(t)
			local ok = Rules.clean({ Fire = { 0.2, 0.5 }, Money = { 1, 1 }, Jump = { 1, 0, 1.5, 7 } })
			t.eq(ok.Fire[1], 0.2)
			t.eq(ok.Money, nil)
			t.eq(#ok.Jump, 3, "nothing extra rides along")
			t.eq(ok.Fire[3], 1, "a save from before there were sizes: the usual one")
			t.eq(next(Rules.clean({})), nil, "empty: back to the usual places")
			for i, bad in { 5, { Fire = 3 }, { Fire = { 0 / 0, 0.5 } }, { Fire = { 1.4, 0.5 } }, { Fire = { "a", 0 } }, { Fire = {} }, { Fire = { 0.5, 0.5, 9 } }, { Fire = { 0.5, 0.5, 0 / 0 } }, { Fade = { 1 } }, { Fade = 0.5 } } :: { any } do
				t.eq(Rules.clean(bad), nil, `bad input {i}`)
			end
		end,
	}
end
