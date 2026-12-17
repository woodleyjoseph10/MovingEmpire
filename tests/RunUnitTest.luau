--!strict
-- Discovers and runs unit test cases under ServerStorage.UnitTest.Cases (this folder, synced
-- from tests/ by Rojo; ServerStorage never replicates to clients).
-- Each case module returns: function(t) ... end, using t.test(name, fn) and t.expect.
-- Usage (server, during Play): require(ServerStorage.UnitTest.RunUnitTest)(filter, timeout)

-- Case modules are discovered at runtime, so their types are unknown until checked.
local requireModule = require :: (ModuleScript) -> unknown

local function fmt(v: unknown): string
	if type(v) == "string" then
		return string.format("%q", v)
	end
	return tostring(v)
end

export type Expect = {
	equal: (actual: unknown, expected: unknown) -> (),
	truthy: (value: unknown) -> (),
	falsy: (value: unknown) -> (),
	throws: (fn: () -> ()) -> unknown,
	deepEqual: (actual: unknown, expected: unknown) -> (),
}

export type TestContext = {
	expect: Expect,
	test: (name: string, fn: () -> ()) -> (),
}

local function deepEq(a: unknown, b: unknown): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	local ta = a :: { [unknown]: unknown }
	local tb = b :: { [unknown]: unknown }
	for k, v in ta do
		if not deepEq(v, tb[k]) then
			return false
		end
	end
	for k in tb do
		if ta[k] == nil then
			return false
		end
	end
	return true
end

local expect: Expect = {
	equal = function(actual: unknown, expected: unknown)
		if actual ~= expected then
			error(string.format("expected %s, got %s", fmt(expected), fmt(actual)), 2)
		end
	end,
	truthy = function(value: unknown)
		if not value then
			error(string.format("expected truthy, got %s", fmt(value)), 2)
		end
	end,
	falsy = function(value: unknown)
		if value then
			error(string.format("expected falsy, got %s", fmt(value)), 2)
		end
	end,
	throws = function(fn: () -> ()): unknown
		local ok, err = pcall(fn)
		if ok then
			error("expected the function to throw, but it returned normally", 2)
		end
		return err
	end,
	deepEqual = function(actual: unknown, expected: unknown)
		if not deepEq(actual, expected) then
			error("tables are not deeply equal", 2)
		end
	end,
}

type Status = "pass" | "fail" | "timeout"

local function runOne(fn: () -> (), timeout: number): (Status, number, string?)
	local done, ok, err = false, false, nil :: unknown
	local cpuStart = os.clock()
	task.spawn(function()
		ok, err = pcall(fn)
		done = true
	end)
	local waited = 0
	while not done and waited < timeout do
		waited += task.wait()
	end
	local elapsed = if waited > 0 then waited else os.clock() - cpuStart
	if not done then
		return "timeout", elapsed, string.format("exceeded %.1fs", timeout)
	elseif ok then
		return "pass", elapsed, nil
	else
		return "fail", elapsed, tostring(err)
	end
end

export type Totals = { run: number, passed: number, failed: number }

return function(filter: string?, timeout: number?): Totals
	local limit = timeout or 5
	local totals: Totals = { run = 0, passed = 0, failed = 0 }
	local sessionStart = os.clock()

	for _, module in script.Parent.Cases:GetDescendants() do
		if module:IsA("ModuleScript") and (filter == nil or string.find(module.Name, filter, 1, true)) then
			local okRequire, caseFn = pcall(requireModule, module)
			if not okRequire or type(caseFn) ~= "function" then
				totals.run += 1
				totals.failed += 1
				warn(string.format("[FAIL] %s | case did not return a function: %s", module.Name, tostring(caseFn)))
			else
				local context: TestContext = {
					expect = expect,
					test = function(name: string, fn: () -> ())
						totals.run += 1
						local status, elapsed, message = runOne(fn, limit)
						if status == "pass" then
							totals.passed += 1
							print(string.format("[PASS] %s > %s (%.3fs)", module.Name, name, elapsed))
						else
							totals.failed += 1
							warn(
								string.format(
									"[%s] %s > %s (%.3fs) | %s",
									string.upper(status),
									module.Name,
									name,
									elapsed,
									message or ""
								)
							)
						end
					end,
				}
				local okRun, runErr = pcall(caseFn :: (TestContext) -> (), context)
				if not okRun then
					totals.run += 1
					totals.failed += 1
					warn(string.format("[FAIL] %s | error while building cases: %s", module.Name, tostring(runErr)))
				end
			end
		end
	end

	print(
		string.format(
			"[SUMMARY] %d run, %d passed, %d failed, %.3fs",
			totals.run,
			totals.passed,
			totals.failed,
			os.clock() - sessionStart
		)
	)
	return totals
end
