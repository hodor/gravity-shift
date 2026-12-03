-- Tests that every line material the levels can place has a look in the
-- tunnel script's LOOK table, so drawing a wall never meets a missing entry.
local t = require("test.harness")
local fracture = require("main.fracture")
local levels = require("main.levels")

local source = io.open("main/tunnel.script"):read("*a")
local look = source:match("local LOOK = (%b{})")

local function has_look(name)
	return look:find("\n\t" .. name .. " = {", 1, true) ~= nil
end

t.case("the tunnel script holds a LOOK table", function()
	t.ok(look ~= nil and #look > 100, "LOOK table not found")
end)

t.case("every fracture material has a look, labelled unless it is faint paper", function()
	for name in pairs(fracture.MATERIALS) do
		t.ok(has_look(name), "no look for " .. name)
		if name ~= "paper" then
			local entry = look:match("\n\t" .. name .. " = (%b{})")
			t.ok(entry and entry:find("label = ", 1, true), "no label for " .. name)
		end
	end
end)

t.case("every line in levels 1 to 100 has a look", function()
	local missing = {}
	for n = 1, 100 do
		for tn = 1, levels.tunnel_count(n) do
			for _, name in ipairs((levels.layout(n, tn))) do
				if name ~= "paper" and not has_look(name) then missing[name] = n end
			end
		end
	end
	for name, n in pairs(missing) do t.ok(false, name .. " has no look, first in level " .. n) end
end)

return t.finish()
