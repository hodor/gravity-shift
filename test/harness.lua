-- Minimal test harness for headless Lua 5.1 runs: cases, assertions and a summary.
local M = {}

local passed, failed = 0, 0

local function fmt(x)
	if type(x) == "number" then return string.format("%.17g", x) end
	return tostring(x)
end

function M.case(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL " .. name .. "\n     " .. tostring(err))
	end
end

function M.ok(cond, msg)
	if not cond then error(msg or "expected true", 2) end
end

function M.eq(actual, expected, msg)
	if actual ~= expected then
		error((msg and (msg .. ": ") or "") .. "expected " .. fmt(expected) .. ", got " .. fmt(actual), 2)
	end
end

function M.finish()
	print(string.format("%d passed, %d failed", passed, failed))
	return failed == 0
end

return M
