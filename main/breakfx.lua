-- How each material breaks, and how big a moment a break is.
--
-- M.play spawns a material's own break into an fx system (main/fx.lua):
-- paper flutters, glass shatters into fast shards, wood splinters, brick and
-- stone fall as heavy chunks in a cloud of dust, steel and titanium throw hot
-- sparks, obsidian splits into dark glassy shards, diamond bursts into
-- prismatic sparkles, a gravity core implodes and a spring flies apart in
-- bouncy coils. Each fantasy tier of main/fracture.lua breaks in the style of
-- the material it resembles, in its own colours (M.FANTASY). Chunks bounce
-- off the floor line when one is given.
--
-- M.impact decides the screen's response from what broke in one frame, given
-- the ranks (main/fracture.lua MATERIALS[name].rank) of the walls broken:
-- paper alone only shakes a little; walls shake harder and stop the world
-- for a moment; steel's rank and above, or a block of walls, get a focus: the
-- camera holds on the break and the world waits for 1 to 2 seconds while
-- the pieces fly in slow motion, then full speed comes back. Stone's rank
-- and above, and every block of 3 or more walls, add fireworks.
local fx = require("main.fx")
local fracture = require("main.fracture")

local M = {}

local function col(r, g, b, a) return { x = r, y = g, z = b, w = a or 1 } end

M.COLORS = {
	white = col(1, 1, 1), paper = col(0.95, 0.93, 0.85), dust = col(0.7, 0.68, 0.62, 0.6),
	glass = col(0.75, 1, 1), wood = col(0.85, 0.5, 0.2), sawdust = col(0.95, 0.75, 0.45),
	brick = col(0.75, 0.3, 0.2), hot = col(1, 0.7, 0.2), hotter = col(1, 0.95, 0.6),
	steel = col(0.75, 0.88, 1), concrete = col(0.68, 0.68, 0.66), stone = col(0.6, 0.58, 0.55),
	titanium = col(0.85, 0.9, 1), obsidian = col(0.3, 0.2, 0.4), glint = col(0.85, 0.55, 1),
	diamond = col(0.55, 1, 0.95), core = col(0.8, 0.45, 1), spring = col(0.3, 1, 0.75),
	card = col(0.95, 0.68, 0.3),
}
M.RAINBOW = {
	col(1, 0.3, 0.3), col(1, 0.8, 0.2), col(0.4, 1, 0.5), col(0.3, 0.8, 1), col(0.8, 0.45, 1),
}

-- Per fantasy tier: the existing break it follows (as), its body colour (c),
-- its accent colour (a), and for metal breaks the colours of the hot sparks.
M.FANTASY = {
	mythril = { as = "titanium", c = col(0.8, 0.9, 1), a = col(1, 1, 1), hot = col(0.7, 0.85, 1), hotter = col(0.95, 1, 1) },
	orichalcum = { as = "titanium", c = col(0.95, 0.5, 0.3), a = col(1, 0.8, 0.4), hot = col(1, 0.6, 0.25), hotter = col(1, 0.9, 0.5) },
	adamantine = { as = "obsidian", c = col(0.18, 0.16, 0.22), a = col(0.7, 0.45, 1) },
	kryptonite = { as = "glass", c = col(0.35, 1, 0.4), a = col(0.8, 1, 0.7) },
	dragonscale = { as = "stone", c = col(0.3, 0.65, 0.35), a = col(1, 0.55, 0.25) },
	beskar = { as = "steel", c = col(0.35, 0.37, 0.4), a = col(0.7, 0.72, 0.75), hot = col(0.8, 0.8, 0.85), hotter = col(1, 1, 1) },
	skyiron = { as = "steel", c = col(0.62, 0.64, 0.68), a = col(1, 1, 1) },
	aether = { as = "diamond", c = col(0.5, 0.9, 1), a = col(0.8, 0.6, 1), sparkle = { col(0.4, 1, 1), col(0.8, 0.55, 1) } },
	vibranium = { as = "brick", c = col(0.4, 0.35, 0.9), a = col(0.55, 0.45, 0.8) },
	worldtree = { as = "wood", c = col(0.6, 0.45, 0.2), a = col(0.45, 0.9, 0.4) },
	alchemical = { as = "titanium", c = col(1, 0.8, 0.25), a = col(1, 1, 1), hot = col(1, 0.85, 0.3), hotter = col(1, 1, 0.8) },
	adamantium = { as = "steel", c = col(0.7, 0.72, 0.75), a = col(1, 0.6, 0.2), hot = col(1, 0.55, 0.15), hotter = col(1, 0.85, 0.5) },
}

M.FOCUS_MIN, M.FOCUS_MAX = 1.75, 3.5 -- seconds a focus on a big break lasts
M.FOCUS_FX_SCALE = 0.4 -- speed of the flying pieces during a focus

-- Sets the floor and bounce on every particle added since index `from`.
local function grounded(f, from, floor, bounce, g)
	for k = from + 1, #f.list do
		local p = f.list[k]
		p.floor, p.bounce = floor, bounce
		if g then p.g = g end
	end
end

-- Reshapes the chunks added since `from` into long thin splinters.
local function splinters(f, from)
	for k = from + 1, #f.list do
		local p = f.list[k]
		if p.kind == "chunk" then
			p.w, p.h = p.w * 1.8, math.max(1.5, p.h * 0.3)
			p.spin = p.spin * 2
		end
	end
end

-- Spawns the break of `name`, a wall from x1 to x2 with `rows` pixel rows at
-- screen height y, moving up the screen at `rise` pixels per second. floor
-- is the floor's screen height, or nil when it is off screen. A name with no
-- break raises an error naming it.
function M.play(f, name, x1, x2, y, rows, rise, floor)
	local C, mid = M.COLORS, (x1 + x2) / 2
	local n0 = #f.list
	rise = rise or 0
	local look = M.FANTASY[name]
	local function tint(key, default) return look and look[key] or default end
	if look then name = look.as end
	if name == "paper" then
		fx.sparks(f, mid, y, 3, C.paper, 60, 220, math.pi / 2, 1.3, 0.7, 0.25)
	elseif name == "card" then
		fx.shatter(f, x1, x2, y, rows, C.card, C.paper, rise)
		grounded(f, n0, floor, 0.3, 0.5)
		fx.sparks(f, mid, y, 8, C.paper, 80, 260, math.pi / 2, 1.2, 0.6, 0.4)
	elseif name == "glass" then
		local c, a = tint("c", C.glass), tint("a", C.white)
		fx.shatter(f, x1, x2, y, rows, c, a, rise)
		for k = n0 + 1, #f.list do f.list[k].w = f.list[k].w * 0.5 end
		grounded(f, n0, floor, 0.6)
		fx.sparks(f, mid, y, 40, a, 300, 900, nil, nil, 0.45, 1)
		fx.ring(f, mid, y, 6, 90, c, 0.25, 1)
	elseif name == "crate" then
		-- The box bursts open: splinters and a ring of gold.
		local n0 = #f.list
		fx.shatter(f, x1, x2, y, rows, C.wood, C.sawdust, rise)
		splinters(f, n0)
		fx.ring(f, (x1 + x2) / 2, y, 6, 110, col(1, 0.85, 0.35), 0.35, 2)
		fx.sparks(f, (x1 + x2) / 2, y, 18, col(1, 0.85, 0.35), 120, 420, nil, nil, 0.6, 0.2)
	elseif name == "wood" then
		local c, a = tint("c", C.wood), tint("a", C.sawdust)
		fx.shatter(f, x1, x2, y, rows, c, a, rise)
		splinters(f, n0)
		grounded(f, n0, floor, 0.35)
		fx.sparks(f, mid, y, 25, a, 40, 200, nil, nil, 1.0, 0.3)
	elseif name == "brick" or name == "concrete" or name == "stone" then
		local c, dust = tint("c", C[name]), tint("a", C.dust)
		fx.shatter(f, x1, x2, y, rows, c, dust, rise * 0.5)
		fx.shatter(f, x1 + 10, x2 - 10, y, rows, c, nil, rise * 0.5)
		grounded(f, n0, floor, 0.25, 1.6)
		fx.sparks(f, mid, y, name == "brick" and 30 or 50, dust, 20, 160, nil, nil, 1.6, -0.05)
	elseif name == "steel" or name == "titanium" then
		local c, a = tint("c", C[name]), tint("a", C.white)
		fx.shatter(f, x1, x2, y, rows, c, a, rise)
		grounded(f, n0, floor, 0.5, 1.2)
		fx.sparks(f, mid, y, name == "steel" and 60 or 80, tint("hot", C.hot), 300, 1000, nil, nil, 0.8, 1)
		fx.sparks(f, mid, y, 20, tint("hotter", C.hotter), 500, 1200, nil, nil, 0.4, 1)
		fx.ring(f, mid, y, 8, 140, c, 0.35, 2)
	elseif name == "obsidian" then
		local c, a = tint("c", C.obsidian), tint("a", C.glint)
		fx.shatter(f, x1, x2, y, rows, c, a, rise)
		for k = n0 + 1, #f.list do f.list[k].w = f.list[k].w * 0.6 end
		grounded(f, n0, floor, 0.45, 1.3)
		fx.sparks(f, mid, y, 50, a, 200, 800, nil, nil, 0.7, 0.6)
		fx.ring(f, mid, y, 10, 160, a, 0.4, 3)
	elseif name == "diamond" then
		local c, a = tint("c", C.diamond), tint("a", C.white)
		fx.shatter(f, x1, x2, y, rows, c, a, rise)
		grounded(f, n0, floor, 0.7)
		for _, s in ipairs(tint("sparkle", M.RAINBOW)) do fx.sparks(f, mid, y, 20, s, 200, 900, nil, nil, 1.0, 0.4) end
		fx.ring(f, mid, y, 10, 220, a, 0.5, 3)
		fx.ring(f, mid, y, 4, 140, c, 0.4, 2)
	elseif name == "core" then
		fx.ring(f, mid, y, 200, 6, C.core, 0.35, 3)
		fx.ring(f, mid, y, 6, 260, C.core, 0.6, 2)
		fx.sparks(f, mid, y, 50, C.core, 200, 700, nil, nil, 0.7, 0.2)
	elseif name == "iron_ore" or name == "tungsten_ore" then
		-- Ore cracks open and its metal pours onto the ball.
		local c = name == "iron_ore" and C.steel or C.titanium
		fx.shatter(f, x1, x2, y, rows, C.stone, c, rise * 0.5)
		grounded(f, n0, floor, 0.3, 1.4)
		fx.ring(f, mid, y, 120, 6, c, 0.4, 3)
		fx.sparks(f, mid, y, 40, c, 100, 500, nil, nil, 0.6, 0.3)
	elseif name == "spring" then
		fx.shatter(f, x1, x2, y, rows, C.spring, C.white, rise)
		grounded(f, n0, floor, 0.85)
		fx.ring(f, mid, y, 6, 120, C.spring, 0.35, 2)
	else
		error("breakfx.play: no break for material " .. tostring(name), 2)
	end
end

local STEEL_RANK = fracture.MATERIALS.steel.rank
local STONE_RANK = fracture.MATERIALS.stone.rank

-- The screen's response to one frame of breaks. ranks is a list of the
-- fracture ranks of the walls broken (anything stronger than paper), paper
-- the number of paper lines broken. Returns shake (screen trauma to add, 0 to
-- 1), hitstop and focus (seconds), and fireworks (rockets to launch).
function M.impact(ranks, paper)
	local n, strongest = #ranks, 0
	for _, rank in ipairs(ranks) do strongest = math.max(strongest, rank) end
	local out = { shake = 0, hitstop = 0, focus = 0, fireworks = 0 }
	if n == 0 then
		if (paper or 0) > 0 then
			out.shake = math.min(0.06, 0.015 + 0.006 * math.log(paper) / math.log(2))
		end
		return out
	end
	out.shake = math.min(1, 0.2 + 0.035 * strongest + 0.06 * (n - 1))
	-- Only a wall of steel's strength or more slows time; lighter walls, any
	-- number of them, break at full speed with a short hit stop.
	if strongest < STEEL_RANK then
		out.hitstop = 0.035
		if n >= 3 then out.fireworks = math.min(6, n + math.floor(strongest / 6)) end
		return out
	end
	out.hitstop = 0
	out.focus = math.min(M.FOCUS_MAX, M.FOCUS_MIN + 0.12 * (n - 1) + 0.03 * strongest)
	if strongest >= STONE_RANK or n >= 3 then out.fireworks = math.min(6, n + math.floor(strongest / 6)) end
	return out
end

return M
