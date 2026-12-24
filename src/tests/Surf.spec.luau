--!strict
return function(Shared: any)
	local S = require(Shared.Rules.Surf) :: any
	local LINE = require(Shared.Config.Shoreline) :: any
	return {
		["a wave comes in, runs up the sand and goes back, everywhere on the shore"] = function(t)
			for along = 0, 700, 90 do
				local low, high, furthest = math.huge, -math.huge, -math.huge
				for i = 0, 300 do
					local w = S.wave(100 + i * S.EVERY / 100, along)
					low, high, furthest = math.min(low, w.edge), math.max(high, w.edge), math.max(furthest, w.crest)
					t.ok(w.edge <= 14, `off the traced sand: {w.edge}`)
				end
				t.ok(low > 0 and low < 1 and high > 3, `{along}: from {low} to {high}`)
				t.ok(furthest > -2, "it reaches the sand")
			end
		end,
		["nothing jumps from one frame to the next"] = function(t)
			for _, along in { 0, 210, 555 } do
				local last = S.wave(50, along)
				for i = 1, 1800 do
					local w = S.wave(50 + i / 60, along)
					t.ok(math.abs(w.edge - last.edge) < 0.6, `edge at {i}: {w.edge - last.edge}`)
					for _, d in { -20, -8, -2 } do
						t.ok(math.abs(S.sea(w, d) - S.sea(last, d)) < 0.25, `sea at {d}, {i}`)
					end
					last = w
				end
			end
		end,
		["neighbours along the shore stay together"] = function(t)
			for along = 0, 720, 8 do
				t.ok(math.abs(S.wave(33, along).edge - S.wave(33, along + 8).edge) < 5, `{along}`)
			end
		end,
		["the traced line is one unbroken shore with sand to run up"] = function(t)
			for i, v in LINE do
				t.eq(#v, 14)
				t.near(v[3] * v[3] + v[4] * v[4], 1, 0.03)
				local before = LINE[i - 1]
				if before then
					t.near(math.sqrt((v[1] - before[1]) ^ 2 + (v[2] - before[2]) ^ 2), 8, 2)
				end
				t.near(S.sand(v, 0), 0.05, 0.1)
				t.near(S.sand(v, 14), v[14], 0.01)
			end
		end,
	}
end
