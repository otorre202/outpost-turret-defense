--!strict
return {
	["adds integers"] = function(t)
		t.eq(1 + 1, 2)
	end,
	["compares floats with tolerance"] = function(t)
		t.near(0.1 + 0.2, 0.3, 1e-9)
	end,
}
