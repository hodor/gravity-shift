-- Prints, for every wall of every level, how it stands against the ball the
-- level is sized for (levels.expected_ball: the plain 22 cm rubber ball for
-- the designed levels), under the starting gravity, with no items, in the
-- tunnel's air. Pumping takes the ball close to its top speed, and each hit
-- that reaches growth.WEAR_MIN of a wall's strength and fails to break it
-- wears it down, so a wall breaks after some number of hits. A wall within
-- reach (top speed at least 1.5 x its strength) needs no wear; one whose
-- strength is more than top speed / WEAR_MIN never wears. Run from the project
-- root:
--   lua tools/check_levels.lua
package.path = "./?.lua;" .. package.path
local growth = require("main.growth")
local levels = require("main.levels")

local M = {}

-- The most hits on one wall the plain ball may need.
M.MAX_HITS = 40

-- Hits a wall of `strength` needs before it falls within reach of a ball
-- whose top speed is `top`, wearing `wear` per hit.
function M.hits(strength, top, wear)
	local reach = top / 1.5
	if strength <= reach then return 0 end
	if not (wear and wear > 0) or strength > top / growth.WEAR_MIN then return math.huge end
	return math.ceil(math.log(reach / strength) / math.log(1 - wear))
end

-- Calls visit(level, tunnel, line, type, hits, strength, top) for every wall
-- of levels 1 to `count` (the designed levels when not given).
function M.walk(visit, count)
	for n = 1, count or #levels.LEVELS do
		for tn = 1, levels.tunnel_count(n) do
			local layout, thickness = levels.layout(n, tn)
			local ball = levels.expected_ball(n)
			local s = growth.new({ layout = layout, thickness = thickness, medium = levels.medium(n, tn), ball = ball.name, radius = ball.radius })
			s.ball.density, s.ball.stacks = ball.density, ball.stacks
			local top = growth.top_speed(s)
			for i, name in ipairs(layout) do
				local lt = growth.TYPE_BY_NAME[name]
				if growth.is_wall(lt) then
					local strength = growth.strength(s, i)
					visit(n, tn, i, name, M.hits(strength, top, lt.wear), strength, top)
				end
			end
		end
	end
end

if arg then
	M.walk(function(n, tn, i, name, hits, strength, top)
		print(string.format("L%d T%d line %5d %-9s strength %7.0f top %6.0f hits %3s%s", n, tn, i, name, strength, top,
			tostring(hits), hits > M.MAX_HITS and "  <<<" or ""))
	end)
end

return M
