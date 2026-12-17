--!strict
-- Minimal typed signal for module-to-module events on one side of the network boundary.
-- Listeners run in their own thread (task.spawn), so a yielding or erroring listener cannot
-- block or break the code that fired the signal.

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, listener: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, listener: (T...) -> ()) -> Connection,
	Fire: (self: Signal<T...>, T...) -> (),
	DisconnectAll: (self: Signal<T...>) -> (),
}

type Listener<T...> = {
	fn: (T...) -> (),
	connection: Connection,
}

local Signal = {}

function Signal.new<T...>(): Signal<T...>
	local listeners: { Listener<T...> } = {}

	local function remove(connection: Connection)
		for index, listener in listeners do
			if listener.connection == connection then
				table.remove(listeners, index)
				return
			end
		end
	end

	local function makeConnection(): Connection
		local connection: Connection
		connection = {
			Connected = true,
			Disconnect = function(_self: Connection)
				if connection.Connected then
					connection.Connected = false
					remove(connection)
				end
			end,
		}
		return connection
	end

	local signal: Signal<T...>
	signal = {
		Connect = function(_self: Signal<T...>, fn: (T...) -> ()): Connection
			local connection = makeConnection()
			table.insert(listeners, { fn = fn, connection = connection })
			return connection
		end,

		Once = function(_self: Signal<T...>, fn: (T...) -> ()): Connection
			local connection = makeConnection()
			table.insert(listeners, {
				fn = function(...: T...)
					connection:Disconnect()
					fn(...)
				end,
				connection = connection,
			})
			return connection
		end,

		Fire = function(_self: Signal<T...>, ...: T...)
			-- Snapshot so listeners that connect or disconnect during Fire do not skip others.
			local snapshot = table.clone(listeners)
			for _, listener in snapshot do
				if listener.connection.Connected then
					task.spawn(listener.fn, ...)
				end
			end
		end,

		DisconnectAll = function(_self: Signal<T...>)
			for _, listener in listeners do
				listener.connection.Connected = false
			end
			table.clear(listeners)
		end,
	}
	return signal
end

return Signal
