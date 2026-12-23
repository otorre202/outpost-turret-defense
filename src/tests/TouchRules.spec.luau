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
		["a button dragged off the edge stays whole"] = function(t)
			t.eq(Rules.inside(Vector2.new(-50, 900), 80, PHONE), Vector2.new(40, 335))
			t.eq(Rules.inside(Vector2.new(300, 200), 80, PHONE), Vector2.new(300, 200))
		end,
		["only known buttons with real places are saved"] = function(t)
			local ok = Rules.clean({ Fire = { 0.2, 0.5 }, Money = { 1, 1 }, Jump = { 1, 0, 7 } })
			t.eq(ok.Fire[1], 0.2)
			t.eq(ok.Money, nil)
			t.eq(#ok.Jump, 2, "nothing extra rides along")
			t.eq(next(Rules.clean({})), nil, "empty: back to the usual places")
			for i, bad in { 5, { Fire = 3 }, { Fire = { 0 / 0, 0.5 } }, { Fire = { 1.4, 0.5 } }, { Fire = { "a", 0 } }, { Fire = {} } } :: { any } do
				t.eq(Rules.clean(bad), nil, `bad input {i}`)
			end
		end,
	}
end
