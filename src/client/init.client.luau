--!strict
-- The only client LocalScript. Loads every module in Controllers/ in two phases: init() for
-- synchronous wiring (connect remotes and signals) for all controllers, then start().

-- Modules are discovered at runtime, so the checker cannot see their types; each is
-- checked against Controller by shape when it runs.
local requireModule = require :: (ModuleScript) -> unknown

type Controller = {
	init: (() -> ())?,
	start: (() -> ())?,
}

local modules: { ModuleScript } = {}
for _, child in script.Controllers:GetChildren() do
	if child:IsA("ModuleScript") then
		table.insert(modules, child)
	end
end
table.sort(modules, function(a: ModuleScript, b: ModuleScript): boolean
	return a.Name < b.Name
end)

local controllers: { { name: string, controller: Controller } } = {}
for _, module in modules do
	local controller = requireModule(module) :: Controller
	table.insert(controllers, { name = module.Name, controller = controller })
end

for _, entry in controllers do
	local init = entry.controller.init
	if init then
		local ok, err = pcall(init)
		if not ok then
			error(`[Client] {entry.name}.init failed: {err}`)
		end
	end
end

for _, entry in controllers do
	local start = entry.controller.start
	if start then
		task.spawn(function()
			local ok, err = pcall(start)
			if not ok then
				warn(`[Client] {entry.name}.start failed: {err}`)
			end
		end)
	end
end
