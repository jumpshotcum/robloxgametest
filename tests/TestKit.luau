-- Minimal test framework for Lune. No external dependencies.
local TestKit = {}

local results = { passed = 0, failed = 0, failures = {} }
local currentSuite = "?"

function TestKit.suite(name: string)
	currentSuite = name
end

function TestKit.test(name: string, fn: () -> ())
	local ok, err = xpcall(fn, debug.traceback)
	if ok then
		results.passed += 1
		print("  PASS  " .. currentSuite .. " :: " .. name)
	else
		results.failed += 1
		table.insert(results.failures, currentSuite .. " :: " .. name .. "\n" .. tostring(err))
		print("  FAIL  " .. currentSuite .. " :: " .. name)
	end
end

local function fmt(v: any): string
	if type(v) == "string" then
		return string.format("%q", v)
	end
	return tostring(v)
end

function TestKit.eq(actual: any, expected: any, msg: string?)
	if actual ~= expected then
		error((msg or "eq") .. ": expected " .. fmt(expected) .. ", got " .. fmt(actual), 2)
	end
end

function TestKit.truthy(v: any, msg: string?)
	if not v then
		error((msg or "truthy") .. ": got " .. fmt(v), 2)
	end
end

function TestKit.near(actual: number, expected: number, tol: number, msg: string?)
	if math.abs(actual - expected) > tol then
		error((msg or "near") .. ": expected " .. expected .. " +/- " .. tol .. ", got " .. actual, 2)
	end
end

function TestKit.results()
	return results
end

return TestKit
