--!strict
-- Pure-logic test runner. Every ModuleScript under the tests folder whose name
-- ends in ".spec" returns either a table of cases or a function(Shared) that
-- returns one. Each case is function(t) using t.eq / t.ok / t.near.
-- Modules are cloned before require so edits are picked up despite the
-- command runner's module cache (BUG-015). The last line is "PASS n" or "FAIL k/n".
local TestRunner = {}

local function fmt(v: any): string
	return typeof(v) == "string" and `"{v}"` or tostring(v)
end

local function makeT()
	local t = {}
	function t.eq(actual: any, expected: any, msg: string?)
		if actual ~= expected then
			error(`{msg or "eq"}: expected {fmt(expected)}, got {fmt(actual)}`, 2)
		end
	end
	function t.ok(value: any, msg: string?)
		if not value then
			error(`{msg or "ok"}: expected truthy, got {fmt(value)}`, 2)
		end
	end
	function t.near(actual: number, expected: number, tol: number?, msg: string?)
		local tolerance = tol or 1e-6
		if typeof(actual) ~= "number" or math.abs(actual - expected) > tolerance then
			error(`{msg or "near"}: expected {expected} ± {tolerance}, got {fmt(actual)}`, 2)
		end
	end
	return t
end

function TestRunner.runAll(folder: Instance?, shared: Instance?): string
	-- A cloned runner has no parent, so fall back to ServerStorage.Tests.
	local testsFolder = (folder or script.Parent or game:GetService("ServerStorage"):FindFirstChild("Tests")) :: Instance
	local source = shared or game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
	-- A fresh clone per run, so shared modules are never served from cache.
	local sharedFolder = source and source:Clone()
	local lines, total, failed = {}, 0, 0

	local specs = {}
	for _, d in testsFolder:GetDescendants() do
		if d:IsA("ModuleScript") and d.Name:sub(-5) == ".spec" then
			table.insert(specs, d)
		end
	end
	table.sort(specs, function(a, b)
		return a:GetFullName() < b:GetFullName()
	end)

	for _, spec in specs do
		local copy = spec:Clone()
		copy.Parent = spec.Parent
		local ok, cases = pcall(require, copy)
		copy:Destroy()
		if ok and type(cases) == "function" then
			ok, cases = pcall(cases, sharedFolder)
		end
		if not ok or type(cases) ~= "table" then
			total += 1
			failed += 1
			table.insert(lines, `✗ {spec.Name} (load): {cases}`)
			continue
		end
		local names = {}
		for name in cases do
			table.insert(names, name)
		end
		table.sort(names)
		for _, name in names do
			total += 1
			local passed, err = pcall(cases[name], makeT())
			if not passed then
				failed += 1
				table.insert(lines, `✗ {spec.Name} › {name}: {err}`)
			end
		end
	end

	if sharedFolder then
		sharedFolder:Destroy()
	end
	table.insert(lines, if failed == 0 then `PASS {total}` else `FAIL {failed}/{total}`)
	return table.concat(lines, "\n")
end

return TestRunner
