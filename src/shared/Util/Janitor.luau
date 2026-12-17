--!strict
-- Collects things that must be cleaned up together (connections, instances, callbacks) and
-- releases them in reverse order with one Cleanup call. Use one Janitor per player session,
-- per controller, or per spawned object.

local Signal = require(script.Parent.Signal)

export type Cleanable = RBXScriptConnection | Instance | Signal.Connection | () -> ()

export type Janitor = {
	Add: (self: Janitor, item: Cleanable) -> (),
	Cleanup: (self: Janitor) -> (),
	Destroy: (self: Janitor) -> (),
}

local function release(item: Cleanable)
	if typeof(item) == "RBXScriptConnection" then
		(item :: RBXScriptConnection):Disconnect()
	elseif typeof(item) == "Instance" then
		item:Destroy()
	elseif type(item) == "function" then
		item()
	else
		local connection = item :: Signal.Connection
		connection:Disconnect()
	end
end

local Janitor = {}

function Janitor.new(): Janitor
	local items: { Cleanable } = {}
	local cleaning = false

	local janitor: Janitor
	janitor = {
		Add = function(_self: Janitor, item: Cleanable)
			table.insert(items, item)
		end,
		Cleanup = function(_self: Janitor)
			if cleaning then
				return
			end
			cleaning = true
			-- Reverse order: things added later usually depend on things added earlier.
			for index = #items, 1, -1 do
				local item = items[index]
				items[index] = nil
				local ok, err = pcall(release, item)
				if not ok then
					warn(`[Janitor] cleanup step failed: {err}`)
				end
			end
			cleaning = false
		end,

		Destroy = function(self: Janitor)
			self:Cleanup()
		end,
	}
	return janitor
end

return Janitor
