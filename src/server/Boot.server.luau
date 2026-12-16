--!strict
-- The only server entry script. Requires every ModuleScript under Services,
-- calls each Init (no yielding) and then each Start. A failing service is
-- reported by name and does not stop the others. Higher `Priority` boots first.
local servicesFolder = script.Parent:WaitForChild("Services")

type Svc = { Init: ((any) -> ())?, Start: ((any) -> ())?, Priority: number? }

local services: { { name: string, mod: Svc } } = {}
for _, d in servicesFolder:GetChildren() do
	if d:IsA("ModuleScript") then
		local ok, mod = pcall(require, d)
		if ok and type(mod) == "table" then
			table.insert(services, { name = d.Name, mod = mod :: Svc })
		elseif not ok then
			warn(`[Boot] require {d.Name} failed: {mod}`)
		end
	end
end
table.sort(services, function(a, b)
	local pa, pb = a.mod.Priority or 0, b.mod.Priority or 0
	if pa ~= pb then
		return pa > pb
	end
	return a.name < b.name
end)
for _, phase in { "Init", "Start" } do
	for _, s in services do
		local fn = (s.mod :: any)[phase]
		if fn then
			local ok, err = pcall(fn, s.mod)
			if not ok then
				warn(`[Boot] {s.name}.{phase} failed: {err}`)
			end
		end
	end
end
print(`[Boot] {#services} services started`)
