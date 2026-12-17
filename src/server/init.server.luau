--!strict
-- The only server Script. Creates remotes, then loads every module in Systems/ in two phases:
--   init()  - synchronous wiring (connect signals, register remote handlers); runs for every
--             system before any start().
--   start() - begin work (player listeners, loops); each runs in its own thread.

local ServerNet = require(script.Net.ServerNet)

-- Modules are discovered at runtime, so the checker cannot see their types; each is
-- checked against System by shape when it runs.
local requireModule = require :: (ModuleScript) -> unknown

type System = {
	init: (() -> ())?,
	start: (() -> ())?,
}

ServerNet.setup()

local modules: { ModuleScript } = {}
for _, child in script.Systems:GetChildren() do
	if child:IsA("ModuleScript") then
		table.insert(modules, child)
	end
end
table.sort(modules, function(a: ModuleScript, b: ModuleScript): boolean
	return a.Name < b.Name
end)

local systems: { { name: string, system: System } } = {}
for _, module in modules do
	local system = requireModule(module) :: System
	table.insert(systems, { name = module.Name, system = system })
end

for _, entry in systems do
	local init = entry.system.init
	if init then
		local ok, err = pcall(init)
		if not ok then
			error(`[Server] {entry.name}.init failed: {err}`)
		end
	end
end

ServerNet.verifyHandlers()
require(script.Debug.DebugHooks).install()

for _, entry in systems do
	local start = entry.system.start
	if start then
		task.spawn(function()
			local ok, err = pcall(start)
			if not ok then
				warn(`[Server] {entry.name}.start failed: {err}`)
			end
		end)
	end
end

print(`[Server] started {#systems} systems`)
