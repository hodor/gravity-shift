-- Level layouts: each level is a series of tunnels, each tunnel a series of
-- beats. A beat is { type, count, note, thickness, zone = kind }: a run of
-- `count` lines of one type, each a slab of `thickness` metres (the material's
-- own thickness when none is given).
--
-- Walls are physical objects: a ceiling board, a plank, a brick wall, a steel
-- plate, a block of stone metres thick. Whether the ball breaks one is the
-- break law of main/fracture.lua and main/growth.lua and nothing else. A wall
-- is as strong at line 10 as at line 10000.
--
-- A tunnel is a sequence of stages, each one a few metres to a few tens of
-- metres long. A stage opens with a chain of lighter walls the ball smashes
-- in one flight and ends in a stopping wall: one the ball arrives at, held
-- up from the break before it, with less speed than it needs. The speed
-- the ball arrives with is predicted by tools/design.lua from growth.lua's
-- own step: it grows with every metre of empty air, shrinks with every wall
-- it breaks, and starts each stage from what the pumped break of the stopping
-- wall before left it. Every wall is then sized from that prediction, so no
-- stretch of a tunnel lets the ball run free, however long the tunnel.
--
-- A stopping wall is a thick slab. It holds the energy the held-up ball
-- arrives with, and its material turns from wall to wall through wood, brick,
-- stone and concrete (steel and titanium from level METAL_FROM, fantasy
-- materials from FANTASY_FROM): each one at the thickness that holds the
-- energy, never thinner than the level's minimum (M.min_thickness) unless a
-- slab of that material at the minimum is more than the ball can pump through
-- (M.slab_cap), when it is the thickest slab the ball can (M.slab_options).
--
-- Consecutive beats with the same `zone` form one band of another medium
-- (water, oil, honey, helium) that holds the beats' walls and a crate; the
-- band ends in the tunnel's last stopping wall.
--
-- Every level, designed or generated, is built by M.tunnel from the energy of
-- the tunnel's strongest wall and the ball the level is sized for. Levels 1
-- and 2 are sized for the plain rubber ball; level 1 opens in a house. Every
-- level past them is sized for the weakest ball of the iron and tungsten
-- ladder that reaches the level's walls, iron from level 3 on
-- (M.expected_ball).
local fracture = require("main.fracture")
local growth = require("main.growth")
local design = require("tools.design")

local M = {}

-- Paper runs of at least JITTER_MIN lines get up to JITTER of their length
-- shorter from run to run, so no two runs are the same. A shorter run only
-- lowers the speed the ball arrives with, so every stopping wall still stops
-- it and every chain wall is sized to break at the lowest speed jitter leaves.
-- Walls, crates and zones never move or change.
M.JITTER = 0.15
M.JITTER_MIN = 8

-- The mediums a tunnel can hold besides its air: real density (kg/m^3,
-- sets buoyancy and drag), and the length (lines, metres) of the band a
-- tunnel holds: a pool of water 4 m deep, a tank of oil 3 m, honey 6 m. A
-- ball pumped through one at its real density takes about a minute, so the
-- bands are no deeper. A zone longer than its `lines` is thinned to the drag
-- of that many lines. Helium is a gas lighter than air: the ball flies
-- through it with less drag than in air, over a band `lines` long.
M.MEDIA = {
	water = { real = 1000, lines = 4 },
	oil = { real = 900, lines = 3 },
	honey = { real = 1420, lines = 6 },
	helium = { real = 0.18, drag = 0.15, lines = 12 },
}

local function beat(kind, count, thickness, zone)
	return { kind, count, "", thickness, zone = zone }
end

M.LAST_DESIGNED = 4
M.LAST_PLAIN = 2 -- the last level sized for the plain rubber ball

-- ----------------------------------------------------------------------
-- Balls and their energy at their top speed.

-- Top-speed kinetic energy (J) of a ball of `density` (kg/m^3) and `radius`
-- (m) falling through a medium of density `medium` at gravity `g`.
local function top_energy(medium, density, radius, g)
	local k = 3 * medium * growth.SPHERE_CD / (8 * density * radius)
	local mass = density * 4 / 3 * math.pi * radius ^ 3
	return 0.5 * mass * g / k
end

M.PLAIN_BALL = { name = "rubber", stacks = 1, density = growth.BALLS.rubber.density, radius = growth.BASE_RADIUS }

-- One stack of diamond: the lightest ball after rubber the challenges give.
M.LIGHT_BALL = {
	name = "diamond", stacks = 1, density = growth.BALLS.diamond.density, radius = growth.BASE_RADIUS,
}

-- Iron and tungsten at 1 to MAX_STACKS stacks, weakest first.
local LADDER = {}
for _, name in ipairs({ "iron", "tungsten" }) do
	for stacks = 1, growth.MAX_STACKS do
		local base = growth.BALLS[name].density
		LADDER[#LADDER + 1] = {
			name = name, stacks = stacks, radius = growth.BASE_RADIUS,
			density = base * (1 + growth.STACK_GAIN * (stacks - 1)),
		}
	end
end

-- Top-speed energy (J) of `ball` in sea-level air at starting gravity.
function M.air_energy(ball)
	return top_energy(growth.AIR, ball.density, ball.radius, growth.DEFAULT_GRAVITY)
end

-- Walls of a generated level are sized so the expected ball reaches
-- REACH times the energy of the level's strongest wall in air.
M.REACH = 2.25

-- ----------------------------------------------------------------------
-- The energy of each level's strongest wall.

-- The strongest wall of each tunnel of the designed levels, in joules, sized
-- for the level's expected ball.
M.DESIGNED_TOP = {
	{ 1.2e4, 1.0e4, 1.4e4 },
	{ 1.4e4, 1.2e4, 1.6e4 },
	{ 1.5e4, 1.4e4, 1.7e4 },
	{ 1.6e4, 1.5e4, 1.8e4 },
}

M.FANTASY_FROM = 40 -- fantasy materials appear from this level on
M.E_FIRST = 2.6e5   -- J, the strongest wall at the first generated level
M.E_FANTASY = 8.2e6 -- J, the strongest wall at level FANTASY_FROM
M.E_HUNDRED = 2.4e7  -- J, the strongest wall at level 100
M.TUNNEL_SHARE = { 0.3, 0.55, 1.0 } -- the strongest wall of each tunnel, as a share of the level's
M.MAX_THICKNESS = 100 -- m, the thickest slab a wall is made of
M.MAX_CACHED = 8      -- generated levels kept in memory at once

M.LAST_SCALED = 150 -- the level after which the strongest wall stops rising

-- Energy (J) of the strongest wall of generated level n, rising by a fixed
-- ratio from level to level: from E_FIRST at the first generated level to
-- E_FANTASY at FANTASY_FROM, then to E_HUNDRED at level 100 and on at that
-- rate up to LAST_SCALED, where it stays: a level past it is as hard as that
-- one and takes as long to build.
function M.scale(n)
	n = math.min(n, M.LAST_SCALED)
	local first = M.LAST_DESIGNED + 1
	if n <= M.FANTASY_FROM then
		local k = (n - first) / (M.FANTASY_FROM - first)
		return M.E_FIRST * (M.E_FANTASY / M.E_FIRST) ^ k
	end
	return M.E_FANTASY * (M.E_HUNDRED / M.E_FANTASY) ^ ((n - M.FANTASY_FROM) / (100 - M.FANTASY_FROM))
end

-- The ball a level is sized for: the plain rubber ball up to LAST_PLAIN,
-- iron at one stack for the rest of the designed levels, then the weakest ball
-- of the ladder whose air energy is REACH times the level's strongest wall
-- (the strongest ball when none is). A level below the floor is sized as the
-- level it is built as.
function M.expected_ball(n)
	if n < 0 then n = -M.level_number(n) + M.BELOW_FROM - 1 end -- the level it is built as
	if n <= M.LAST_PLAIN then return M.PLAIN_BALL end
	if n <= M.LAST_DESIGNED then return LADDER[1] end
	local need = M.REACH * M.scale(n)
	for _, ball in ipairs(LADDER) do
		if M.air_energy(ball) >= need then return ball end
	end
	return LADDER[#LADDER]
end

-- Energy (J) of the strongest wall of tunnel tn of level n.
local function tunnel_top(n, tn)
	if n <= M.LAST_DESIGNED then return M.DESIGNED_TOP[n][tn] end
	return M.scale(n) * M.TUNNEL_SHARE[tn]
end

-- Energy (J) a ball reaches in a zone of `kind` `len` lines long, whichever
-- is smaller of its top energy in the zone's medium and in air.
local function zone_energy(kind, len, ball)
	local def = M.MEDIA[kind]
	local medium = def.drag or def.real * math.min(1, def.lines / len)
	local g = growth.DEFAULT_GRAVITY
	if def.real >= growth.LIQUID then
		-- A liquid lifts the ball against gravity until its pushes have worn
		-- the lift down: the pull the ball has left after two of them.
		local lift = growth.LIFT * growth.LIFT_WEAR ^ 2
		g = g * math.max(growth.MIN_PULL, math.abs(1 - lift * def.real / ball.density))
	end
	local here = top_energy(medium, ball.density, ball.radius, g)
	return math.min(here, M.air_energy(ball))
end

-- ----------------------------------------------------------------------
-- Wall pools. A row is { material, thinnest, thickest } in metres: the slabs
-- of that material anyone builds. A pool serves one role in a tunnel.

-- Sheets the ball smashes through in a chain: cardboard, glass panes, boards.
local SHEET = {
	{ "card", 0.002, 0.03 }, { "glass", 0.003, 0.03 }, { "wood", 0.01, 0.04 },
}
-- The walls of the first four levels, which a plain 6 kg rubber ball brings
-- tens of kilojoules to at most: boards, glass, brick and thin slabs of
-- concrete and stone, every one of a thickness a real object has.
local SOFT = {
	{ "wood", 0.005, 0.3 }, { "glass", 0.005, 0.05 }, { "card", 0.01, 0.05 }, { "brick", 0.05, 0.12 },
	{ "concrete", 0.02, 0.03 }, { "stone", 0.02, 0.025 },
}
-- Planks, tiles, plates and slabs a ball breaks in a chain.
local PLANK = {
	{ "wood", 0.01, 0.6 }, { "glass", 0.005, 0.08 }, { "brick", 0.05, 0.5 }, { "steel", 0.02, 0.5 },
	{ "concrete", 0.02, 0.8 }, { "titanium", 0.02, 0.5 }, { "stone", 0.02, 1 },
}
-- Blocks, walls and plates up to metres thick.
local BLOCK = {
	{ "steel", 0.02, 3 }, { "concrete", 0.02, 4 }, { "titanium", 0.02, 3 }, { "stone", 0.02, 4 },
	{ "obsidian", 0.05, 4 }, { "diamond", 0.02, 3 }, { "brick", 0.1, 6 }, { "wood", 0.05, 3 },
}
local FANTASY = {}
local FANTASY_NAMES = {}
do
	for name, mat in pairs(fracture.MATERIALS) do
		if mat.fantasy then FANTASY_NAMES[#FANTASY_NAMES + 1] = name end
	end
	table.sort(FANTASY_NAMES, function(a, b) return fracture.MATERIALS[a].rank < fracture.MATERIALS[b].rank end)
	for _, name in ipairs(FANTASY_NAMES) do
		FANTASY[#FANTASY + 1] = { name, 0.005, 3 }
	end
end

local energy_memo = {}

-- Joules a slab of `name` at `th` metres takes from `ball`; the walls of the
-- pools are asked about again at every pick, so the answers are kept.
local function wall_energy(name, th, ball)
	local key = name .. "|" .. th .. "|" .. ball.name .. "|" .. (ball.stacks or 1) .. "|" .. ball.radius
	local e = energy_memo[key]
	if not e then
		e = design.wall_energy(name, th, ball)
		energy_memo[key] = e
	end
	return e
end

-- Thickness (m) at which a slab of `name` takes `energy` joules from `ball`,
-- at most MAX_THICKNESS.
local function thickness_for(name, energy, ball)
	return design.thickness_for(name, energy, ball, M.MAX_THICKNESS)
end

-- The materials a stopping wall turns through, in turn, each with the
-- thickest slab (m) of it anyone builds.
local TURN_COMMON = { { "wood", 30 }, { "brick", 12 }, { "stone", 3 }, { "concrete", 3 } }
local TURN_METAL = { { "steel", 3 }, { "titanium", 3 } }
M.METAL_FROM = 10 -- steel and titanium join the turn from this level on

-- Share of the expected ball's top speed energy in air that the strongest
-- stopping wall asks of it: a wall that costs the ball more is not pumped
-- through in a reasonable time.
M.SLAB_REACH = 0.35
M.THINNEST_SLAB = 0.02 -- m, the thinnest slab of a material that is not a fantasy one

-- The thinnest stopping wall of level n (m): 0.3 m in level 1, 0.5 m by level
-- 4, 1 m by level 10 and 12 m by level 100, growing by a fixed ratio between
-- those and on at the last ratio up to LAST_SCALED, never past MAX_THICKNESS.
local MIN_KNOTS = { { 1, 0.3 }, { 4, 0.5 }, { 10, 1 }, { 100, 12 } }
function M.min_thickness(n)
	n = math.min(M.level_number(n), M.LAST_SCALED)
	local lo, hi = MIN_KNOTS[#MIN_KNOTS - 1], MIN_KNOTS[#MIN_KNOTS]
	for i = 2, #MIN_KNOTS do
		if n <= MIN_KNOTS[i][1] then
			lo, hi = MIN_KNOTS[i - 1], MIN_KNOTS[i]
			break
		end
	end
	local k = (n - lo[1]) / (hi[1] - lo[1])
	return math.min(M.MAX_THICKNESS, lo[2] * (hi[2] / lo[2]) ^ k)
end

-- The most energy (J) a stopping wall of level n takes from `ball`: SLAB_REACH
-- of the ball's top energy in air (past the designed levels, of the level's
-- strongest wall when that is more), and at least what a wood slab of the
-- level's minimum thickness takes. The strongest ball of the ladder tops out;
-- the level's strongest wall keeps rising past it.
function M.slab_cap(n, ball)
	local wood_floor = wall_energy("wood", M.min_thickness(n), ball)
	local reach = M.air_energy(ball)
	if n > M.LAST_DESIGNED then reach = math.max(reach, M.scale(n)) end
	return math.max(M.SLAB_REACH * reach, wood_floor)
end

local cap_memo = {}

-- Thickness (m) at which a slab of `name` takes `cap` joules from `ball`, at
-- most `most` metres.
local function cap_thickness(name, cap, ball, most)
	local key = name .. "|" .. cap .. "|" .. ball.name .. "|" .. (ball.stacks or 1) .. "|" .. ball.radius .. "|" .. most
	local t = cap_memo[key]
	if not t then
		t = thickness_for(name, cap, ball, most)
		cap_memo[key] = t
	end
	return t
end

-- The materials a stopping wall of level n turns through, as { name, thickest }.
local function turn_materials(n)
	local out = {}
	for _, row in ipairs(TURN_COMMON) do out[#out + 1] = row end
	if n >= M.METAL_FROM then
		for _, row in ipairs(TURN_METAL) do out[#out + 1] = row end
	end
	if n >= M.FANTASY_FROM then
		for _, name in ipairs(FANTASY_NAMES) do out[#out + 1] = { name, M.MAX_THICKNESS } end
	end
	return out
end

-- The slabs that can stop the held ball in level n, one per material of the
-- turn: { name, thickness } holding `energy` joules from `ball` and taking
-- no more than M.slab_cap. A slab is the thickness that holds the energy, at
-- least the level's minimum thickness (times `scale`): a material whose slab
-- at that thickness costs more than the cap is left out, so a stopping wall
-- is never a thin sheet of a strong material. The list is empty when no
-- material fits.
function M.slab_options(n, energy, ball, scale)
	local cap = M.slab_cap(n, ball)
	local floor_t = M.min_thickness(n) * (scale or 1)
	local out = {}
	for _, row in ipairs(turn_materials(n)) do
		local name, most = row[1], row[2]
		if wall_energy(name, most, ball) >= energy then
			local need = thickness_for(name, energy, ball, most)
			local top = cap_thickness(name, cap, ball, most)
			local least = floor_t
			if not fracture.MATERIALS[name].fantasy then least = math.max(least, M.THINNEST_SLAB) end
			local t = math.min(most, math.max(need, least))
			if t >= least * 0.9999 and t <= top * 1.0001 then out[#out + 1] = { name, t } end
		end
	end
	return out
end

-- The slab for a stopping wall holding `energy` joules from `ball` in level n,
-- the `turn`-th of the slab options in rotation: its material and thickness
-- (m). With no option within the cap it is the wood slab that holds the
-- energy.
function M.slab(n, energy, ball, scale, turn)
	local options = M.slab_options(n, energy, ball, scale)
	if #options == 0 then
		-- Wood holds the most energy per joule the ball has to pump through.
		local t = thickness_for("wood", energy, ball)
		return "wood", math.max(t, M.min_thickness(n) * (scale or 1))
	end
	local chosen = options[(turn or 0) % #options + 1]
	return chosen[1], chosen[2]
end

-- A wall of about `energy` joules: the material of `pools` whose slab range
-- holds the energy, rotating among those by `salt`. Returns its name and
-- thickness. An energy past every range takes the strongest material of the
-- pools as thick as it needs; one below every range or between two takes the
-- nearest slab range, held to it.
local function pick(energy, salt, pools, ball)
	local ok = {}
	local strongest, strongest_e = nil, -1
	local nearest, nearest_gap = nil, math.huge
	for _, pool in ipairs(pools) do
		for _, row in ipairs(pool) do
			local lo, hi = wall_energy(row[1], row[2], ball), wall_energy(row[1], row[3], ball)
			if lo <= energy and energy <= hi then ok[#ok + 1] = row[1] end
			if hi > strongest_e then strongest, strongest_e = row, hi end
			local gap = energy < lo and lo / energy or energy > hi and energy / hi or 1
			if gap < nearest_gap then nearest, nearest_gap = row, gap end
		end
	end
	if #ok > 0 and ball == M.PLAIN_BALL then
		local name = ok[salt % #ok + 1]
		return name, thickness_for(name, energy, ball)
	elseif #ok > 0 then
		-- The thicker half of the slabs that fit: a wall reads as a thick wall
		-- of a common material before it reads as a thin plate of an armour one.
		local slabs = {}
		for i, name in ipairs(ok) do slabs[i] = { name, thickness_for(name, energy, ball) } end
		table.sort(slabs, function(a, b)
			if a[2] ~= b[2] then return a[2] > b[2] end
			return a[1] < b[1]
		end)
		-- Every fourth pick draws from all of them, so the thin plates of armour
		-- metals still appear.
		local pool = salt % 4 == 0 and #slabs or math.ceil(#slabs / 2)
		local chosen = slabs[salt % pool + 1]
		return chosen[1], chosen[2]
	end
	if energy > strongest_e then return strongest[1], thickness_for(strongest[1], energy, ball) end
	local th = thickness_for(nearest[1], energy, ball)
	return nearest[1], math.min(nearest[3], math.max(nearest[2], th))
end

-- ----------------------------------------------------------------------
-- Tunnels.

-- A stopping wall needs MARGIN times the speed the held ball arrives with:
-- a ball that hits a little harder than predicted still stops.
M.MARGIN = 1.12
-- A chain wall needs at most 1 / CHAIN_MARGIN of the speed the held ball
-- arrives with, so a stretch of paper shorter by jitter still lets it break.
M.CHAIN_MARGIN = 1.3
-- Bounces of perfect pumping after which the predictor gives a wall up.
M.CROSS_BUDGET = 400

local ZONE_KINDS = { "water", "oil", "honey", "helium" }
-- The zone of each designed tunnel.
local DESIGNED_ZONE = {
	{ "oil", "water", "helium" }, { "oil", "water", "honey" }, { "water", "oil", "honey" }, { "helium", "water", "honey" },
}

-- The stages a tunnel opens with, each { dist = metres from the stage before
-- to its stopping wall, wall = { material, thickness }, chain = { {offset,
-- material, thickness}... } }. Level 1's opening is a house: a room's ceiling
-- boards that a 6 kg rubber ball dropped from a hand cannot break, and a
-- concrete floor slab 3 m above them, then floorboards, the attic's boards,
-- the roof's rafters and tiles, a few metres apart.
local HOUSE = {
	{ dist = 3, wall = { "wood", 0.012 } },
	{ dist = 3, wall = { "concrete", 0.028 } },
	{ dist = 4, chain = { { 1, "wood", 0.022 } }, wall = { "wood", 0.025 } },
	{ dist = 3, wall = { "wood", 0.06 } },
	{ dist = 1, wall = { "brick", 0.05 } },
}

-- The level number past which tunnels stop gaining stages and longer
-- stretches.
M.STAGE_CAP = M.LAST_SCALED

-- Stages in tunnel tn of level n, the opening and the boss included.
local function stage_count(n, tn)
	return 9 + math.floor(math.min(n, M.STAGE_CAP) / 12) + tn
end

-- Longest distance (m) from one stopping wall to the next in level n.
local function max_dist(n)
	return 20 + math.floor(math.min(n, M.STAGE_CAP) / 6)
end

-- Metres from the stage before to the stopping wall of stage k of N: short at
-- the start of a tunnel, longer toward its end, never over max_dist(n).
local function stage_dist(n, k, N, salt)
	local top = max_dist(n)
	local d = 3 + (top - 3) * ((k - 1) / math.max(1, N - 1)) ^ 0.8
	d = d + (salt + 7 * k) % 5 - 2
	return math.max(3, math.min(top, math.floor(d + 0.5)))
end

-- Energy of a chain wall, as a share of the energy the ball arrives at it with.
local SHARES = { 0.3, 0.18, 0.4, 0.24, 0.34 }

-- The line offsets (1 to d - 1 from the stage's first line) of the chain walls
-- of a stage d lines long: spread along it, or a stack of walls that touch
-- right before the stopping wall.
local function chain_offsets(d, k, salt)
	local c = math.min(5, math.floor(d / 3))
	if (salt + k) % 4 == 0 then c = math.min(c + 1, d - 1) end
	local out = {}
	if (salt + k) % 3 == 2 and c >= 3 and d >= 5 then
		for j = 1, 3 do out[j] = d - 4 + j end
		return out
	end
	local last = 0
	for j = 1, c do
		local at = math.max(last + 1, math.floor(d * j / (c + 1) + 0.5))
		if at > d - 1 then break end
		out[#out + 1] = at
		last = at
	end
	return out
end

-- The band of `kind` over lines from+1 to `to` (counted from the first line
-- of the tunnel), as a growth zone; its drag is that of the real medium
-- thinned to the band's lines.
local function zone_def(kind, from, to)
	local def = M.MEDIA[kind]
	local gap = growth.DEFAULT_GAP
	local f, t = gap + from, gap + to
	local medium = def.drag or def.real * math.min(1, def.lines / (t - f))
	return { from = f, to = t, medium = medium, real = def.real, kind = kind }
end

-- The beats of the lines `nm` / `th` with their zones `zn`: runs of the same line merge.
local function lines_to_beats(nm, th, zn)
	local beats = {}
	for i = 1, #nm do
		local default = fracture.MATERIALS[nm[i]].thickness
		local custom = th[i] ~= default and th[i] or nil
		local last = beats[#beats]
		if last and last[1] == nm[i] and last[4] == custom and last.zone == zn[i] then
			last[2] = last[2] + 1
		else
			beats[#beats + 1] = beat(nm[i], 1, custom, zn[i])
		end
	end
	return beats
end

-- The beats of tunnel tn of level n, built from the energy of its strongest
-- wall `top` (J), the ball the level is sized for and the speed v0 (m/s) the
-- ball enters it with. Second, the speed the ball leaves with once it has
-- flown the exit lines; third, one table per stopping wall:
-- { line, height, name, thickness, energy, arrival, need, seconds }.
function M.tunnel(n, tn, top, ball, v0, seed)
	local gap = growth.DEFAULT_GAP
	local salt = (seed or n) * 131 + tn * 17
	local fantasy = n >= M.FANTASY_FROM
	local small = n <= M.LAST_DESIGNED
	local mass, power = design.mass(ball), design.power(ball)
	local chain_pools = small and { SHEET, SOFT } or { SHEET, PLANK }

	local N = stage_count(n, tn)
	local plan = {}
	local opening = (n == 1 and tn == 1) and HOUSE or {}
	for k = 1, N do plan[k] = opening[k] or { dist = stage_dist(n, k, N, salt) } end

	local ctx = { ball = ball, medium = growth.AIR, zones = nil }
	local nm, th, zn = {}, {}, {}      -- every line of the tunnel so far
	local cur = { h = 0, v = v0 or 0 } -- the ball after the last stopping wall's break
	local ln, lt = {}, {}              -- the stage in progress, after the last stopping wall
	local stats = {}
	-- The most energy the held ball may arrive at a stopping wall with: a slab
	-- holding it costs the ball no more than the cap.
	local slab_limit = M.slab_cap(n, ball) / 1.02
	local turn = 0 -- stopping walls built so far: the material of the next is the turn-th
	local function sgap() return gap + #nm end
	local function put(name, thickness)
		ln[#ln + 1], lt[#lt + 1] = name, thickness or fracture.MATERIALS[name].thickness
	end
	local function pad_to(j)
		while #ln < j - 1 do put("paper") end
	end
	local function arrival_at(j)
		return design.arrival(ctx, cur.h, cur.v, ln, lt, sgap() + j, sgap())
	end
	local function play()
		return design.play(ctx, cur.h, cur.v, ln, lt, sgap(), 0, M.CROSS_BUDGET)
	end
	-- Whether the lighter diamond ball, played from where the ball is, cannot
	-- pump through the stage in progress: a designed level built for iron keeps
	-- its band walls and medium-held walls within that ball's reach.
	local function light_stuck()
		if not (small and ball ~= M.PLAIN_BALL) then return false end
		local lctx = { ball = M.LIGHT_BALL, medium = ctx.medium, zones = ctx.zones }
		return design.play(lctx, cur.h, cur.v, ln, lt, sgap(), 0, M.CROSS_BUDGET).stuck == true
	end
	-- Moves the stage's lines into the tunnel and the ball to where the
	-- pumped break of the last of them left it.
	local function commit(p, zone, zlo, zhi)
		for i = 1, #ln do
			nm[#nm + 1], th[#nm + 1] = ln[i], lt[i]
			zn[#nm] = (zone and i >= zlo and i <= zhi) and zone or nil
		end
		cur.h, cur.v = p.h, p.v
		ln, lt = {}, {}
	end

	-- A chain wall at stage line j, about `share` of the energy the ball
	-- arrives with; `wanted` is a { material, thickness } to try first.
	local function chain_wall(j, share, salt2, wanted, heavy)
		pad_to(j)
		local v_a, E_a, stop = arrival_at(j)
		if stop or not (E_a > 0) then
			put("paper")
			return
		end
		local name, t
		local E = math.min(0.6, share + 0.1 * heavy) * E_a
		-- From FANTASY_FROM on, a sixth of the chain walls are fantasy plates.
		local pools = (fantasy and salt2 % 6 == 0) and { FANTASY } or chain_pools
		if wanted then name, t = wanted[1], wanted[2] else name, t = pick(E, salt2, pools, ball) end
		for _ = 1, 5 do
			if design.wall_strength(name, t, ball) * M.CHAIN_MARGIN <= v_a * power then
				put(name, t)
				return
			end
			E = E * 0.5
			name, t = pick(E, salt2, pools, ball)
		end
		put("paper")
	end

	-- The stopping wall at stage line j: the thick slab (M.slab) that holds
	-- the energy of the speed the held ball arrives with. `wall` is a
	-- { material, thickness } to keep to; `limit` the most energy the ball may
	-- arrive with before the stage needs more chain; `zone` the medium its
	-- line lies in. When the stage's medium holds the ball back before the
	-- wall, the medium stops it and the wall is a light one of `medium` =
	-- { energy, pools, salt }; so is a wall in the medium's band that the
	-- ball cannot break as a thick slab.
	local function stopper(j, wall, limit, zone, zlo, zhi, medium)
		pad_to(j)
		local v_a, _, stop = arrival_at(j)
		if stop and stop.stop == "wall" and not zlo then
			-- A chain wall held the ball: take the chain out.
			ln, lt = {}, {}
			pad_to(j)
			v_a, _, stop = arrival_at(j)
		end
		local need_min, E_min = 0, 0
		if not stop then
			need_min = M.MARGIN * v_a * power
			E_min = 0.5 * mass * need_min * need_min
		end
		-- The ball arrives with more than the wall may take: the stage needs
		-- more chain before it.
		if limit and E_min > limit then return false end
		local name, t
		local options = {}
		if wall then
			name, t = wall[1], wall[2]
		elseif stop and medium then
			name, t = pick(medium.energy, medium.salt, medium.pools, ball)
		else
			options = M.slab_options(n, E_min * 1.02, ball)
			if #options > 0 then
				local first = turn % #options
				name, t = options[first + 1][1], options[first + 1][2]
			else
				name, t = M.slab(n, E_min * 1.02, ball)
			end
			turn = turn + 1
		end
		if design.wall_strength(name, t, ball) < need_min * 1.001 then
			t = math.max(t, thickness_for(name, E_min * 1.02, ball))
		end
		ln[j], lt[j] = name, t
		local p = play()
		if p.stuck and #options > 1 and not medium then
			-- The ball cannot pump through this material at that thickness: the
			-- next material of the turn.
			local first = (turn - 1) % #options
			for i = 1, #options - 1 do
				local alt = options[(first + i) % #options + 1]
				ln[j], lt[j] = alt[1], alt[2]
				p = play()
				if not p.stuck then
					name, t = alt[1], alt[2]
					break
				end
			end
			if p.stuck then ln[j], lt[j] = name, t end
		end
		if p.stuck and medium and not wall then
			-- The medium keeps the ball from breaking the thick slab: a light wall.
			if stop then
				name, t = pick(medium.energy, medium.salt, medium.pools, ball)
			else
				name, t = M.slab(n, E_min * 1.02, ball, 0, turn)
			end
			ln[j], lt[j] = name, t
			p = play()
		end
		if medium and not wall then
			local e = medium.energy
			for _ = 1, 6 do
				if not light_stuck() then break end
				e = e * 0.5
				name, t = pick(e, medium.salt, medium.pools, ball)
				ln[j], lt[j] = name, t
				p = play()
			end
		end
		local last = p.stops[#p.stops]
		stats[#stats + 1] = {
			line = #nm + j, height = gap + #nm + j, name = name, thickness = t,
			energy = wall_energy(name, t, ball), arrival = v_a, need = design.wall_strength(name, t, ball),
			seconds = last and last.seconds, stuck = p.stuck, held = not stop, zone = zone ~= nil, fixed = wall ~= nil,
		}
		commit(p, zone, zlo, zhi)
		return true
	end

	-- Stage k of the plan: chain walls, then its stopping wall. `heavy` (0 to
	-- 3) makes the chain denser and its walls stronger, for a stage whose
	-- ball arrives with more than the wall may take. False when it does.
	local function build(k, heavy)
		ln, lt = {}, {}
		local st = plan[k]
		-- The first stage starts on the floor, the gap below line 1 from it; a
		-- ball that enters fast gets a longer first stage, room for the chain
		-- that takes its speed down.
		local d = k == 1 and math.max(1, st.dist - gap) + 4 * heavy or st.dist
		local offsets, have = {}, {}
		if st.chain then
			for _, c in ipairs(st.chain) do offsets[#offsets + 1], have[c[1]] = c, true end
		else
			for i, o in ipairs(chain_offsets(d, k, salt)) do offsets[i], have[o] = { o }, true end
		end
		if heavy >= 1 then
			for o = 2, d - 1, 2 do
				if not have[o] then offsets[#offsets + 1] = { o } end
			end
			table.sort(offsets, function(a, b) return a[1] < b[1] end)
		end
		for i, c in ipairs(offsets) do
			if c[1] < d then
				chain_wall(c[1], SHARES[(salt + k + i) % #SHARES + 1], salt + k + i, c[2] and { c[2], c[3] }, heavy)
			end
		end
		return stopper(d, st.wall, heavy < 3 and math.min(top, slab_limit) or nil)
	end

	for k = 1, N do
		for heavy = 0, 3 do
			if build(k, heavy) then break end
		end
	end

	-- The last stage: a chain, the zone of another medium and the tunnel's last
	-- wall just above it. The band holds a wall and a crate.
	local kind = small and DESIGNED_ZONE[n][tn] or ZONE_KINDS[(n + tn) % #ZONE_KINDS + 1]
	local len = M.MEDIA[kind].lines
	-- The band's walls of the designed levels built for iron are sized for the
	-- lighter diamond ball, which a liquid lifts more than iron.
	local zone_E = zone_energy(kind, len, (small and ball ~= M.PLAIN_BALL) and M.LIGHT_BALL or ball)
	local zone_pools = small and { SOFT } or { PLANK, BLOCK }
	local crate_at = len == 3 and 3 or math.floor(len / 2) + 1
	local function build_final(heavy)
		local pre = 3 + 2 * heavy
		ln, lt = {}, {}
		ctx.zones = nil
		local offsets = chain_offsets(pre + 1, N + 1, salt)
		if heavy >= 1 then
			offsets = {}
			for o = 2, pre, 2 do offsets[#offsets + 1] = o end
		end
		for i, o in ipairs(offsets) do
			chain_wall(o, SHARES[(salt + i) % #SHARES + 1], salt + i, nil, heavy)
		end
		pad_to(pre + 1)
		ctx.zones = { zone_def(kind, #nm + pre, #nm + pre + len) }
		local E_a = zone_E * 0.3
		local band = #ln
		local settled = false
		for _ = 1, 6 do
			for i = #ln, band + 1, -1 do ln[i], lt[i] = nil, nil end
			local a_name, a_th = pick(E_a, salt + 3, zone_pools, ball)
			for i = 1, len do
				if i == 2 then put(a_name, a_th) elseif i == crate_at then put("crate") else put("paper") end
			end
			local zp = play()
			local held_up = false
			for _, s in ipairs(zp.stops) do
				if s.kind == "wall" then held_up = true end
			end
			-- A band wall the held ball only just breaks is one a little less
			-- speed holds.
			local f = design.flight(ctx, cur.h, cur.v, ln, lt, sgap())
			for _, a in ipairs(f.arrivals) do
				if a.speed * power < a.need * M.CHAIN_MARGIN then held_up = true end
			end
			if not held_up and not zp.stuck and not light_stuck() then
				settled = true
				break
			end
			E_a = E_a * 0.5
		end
		if not settled then
			-- Not even the lightest wall of the pools lets the ball through: the
			-- band's wall is a sheet of card.
			for i = #ln, band + 1, -1 do ln[i], lt[i] = nil, nil end
			for i = 1, len do
				if i == 2 then put("card") elseif i == crate_at then put("crate") else put("paper") end
			end
		end
		-- The last wall, a line above the band: a stopping wall when the held
		-- ball reaches it, otherwise one the band's medium keeps the ball from.
		return stopper(#ln + 2, nil, heavy < 3 and math.min(top, slab_limit) or nil, kind, band + 1, band + len,
			{ energy = math.min(M.ZONE_SHARE * zone_E, M.ZONE_TOP * top), pools = zone_pools, salt = salt + 7 })
	end
	for heavy = 0, 3 do
		if build_final(heavy) then break end
	end

	local exit = design.arrival(ctx, cur.h, cur.v, {}, {}, gap + #nm + design.EXIT_LINES, gap + #nm)
	return lines_to_beats(nm, th, zn), exit, stats
end

M.ZONE_SHARE = 0.4 -- a zone wall, as a share of the zone's top energy for the expected ball
M.ZONE_TOP = 0.9   -- the most a zone wall asks, as a share of the tunnel's strongest wall


-- The speed a tunnel of level n is entered with from the one before: the
-- speed the last tunnel of the level before leaves with. The first level is
-- entered at rest.
local entry_cache, entry_order = {}, {}
function M.entry_speed(n)
	if n <= 1 then return 0 end
	local v = entry_cache[n]
	if v then return v end
	local ball = M.expected_ball(n - 1)
	local free = design.arrival({ ball = ball, medium = growth.AIR }, 0, 0, {}, {}, design.EXIT_LINES, 0)
	local _, exit = M.tunnel(n - 1, 3, tunnel_top(n - 1, 3), ball, free)
	entry_cache[n] = exit
	entry_order[#entry_order + 1] = n
	if #entry_order > M.MAX_CACHED then entry_cache[table.remove(entry_order, 1)] = nil end
	return exit
end

-- Level -k, below the floor, is built as level k + BELOW_FROM - 1 is, from
-- its own seed, so its walls differ from that level's. Level -1 is entered
-- falling through a broken floor; each level below it is entered at the
-- speed the last tunnel of the level above it leaves with.
M.BELOW_FROM = 5
M.BELOW_SEED = 1000 -- level -k's layouts come from seed BELOW_SEED + k

local function generate_below(k)
	local n = k + M.BELOW_FROM - 1
	local ball = M.expected_ball(n)
	local v = design.arrival({ ball = ball, medium = growth.AIR }, 0, 0, {}, {}, design.EXIT_LINES, 0)
	if k > 1 then
		local up = k + M.BELOW_FROM - 2
		local _, exit = M.tunnel(up, 3, tunnel_top(up, 3), M.expected_ball(up), v, M.BELOW_SEED + k - 1)
		v = exit
	end
	local tunnels = {}
	for tn = 1, 3 do
		local beats, exit, stats = M.tunnel(n, tn, tunnel_top(n, tn), ball, v, M.BELOW_SEED + k)
		tunnels[tn] = { name = "Tunnel " .. tn, beats = beats, stops = stats }
		v = exit
	end
	return { name = "Underground", tunnels = tunnels }
end

-- Level n of the generator, or a designed level: its tunnels built from the
-- energy of each tunnel's strongest wall. A negative n is a level below the
-- floor.
function M.generate(n)
	n = M.level_number(n)
	if n < 0 then return generate_below(-n) end
	local ball = M.expected_ball(n)
	local tunnels = {}
	local v = M.entry_speed(n)
	for tn = 1, 3 do
		local beats, exit, stats = M.tunnel(n, tn, tunnel_top(n, tn), ball, v)
		tunnels[tn] = { name = "Tunnel " .. tn, beats = beats, stops = stats }
		v = exit
	end
	return { name = n <= M.LAST_DESIGNED and ({ "First shift", "Spring floor", "Heavy", "Insane" })[n] or "Level " .. n, tunnels = tunnels }
end

-- Level number n as the whole number the levels are numbered by: 1 up above
-- the floor, -1 down below it. A fraction rounds toward zero, and anything
-- between -1 and 1 is level 1. NaN and infinity have no level and raise an
-- error naming it.
function M.level_number(n)
	if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
		error("level " .. tostring(n) .. " does not exist: a level number is a finite number", 3)
	end
	if n <= -1 then return -math.floor(-n) end
	return math.max(1, math.floor(n))
end

-- ----------------------------------------------------------------------

-- The designed levels, built once.
M.LEVELS = {}
for n = 1, M.LAST_DESIGNED do M.LEVELS[n] = M.generate(n) end

local generated, order = {}, {}

-- Level n, designed or generated. The designed levels stay in memory; of the
-- generated ones only the last MAX_CACHED asked for do.
function M.get(n)
	n = M.level_number(n)
	if M.LEVELS[n] then return M.LEVELS[n] end
	local level = generated[n]
	if not level then
		level = M.generate(n)
		generated[n] = level
		order[#order + 1] = n
		if #order > M.MAX_CACHED then generated[table.remove(order, 1)] = nil end
	end
	return level
end

-- The bands of other mediums of each layout M.layout returned.
local bands_of = setmetatable({}, { __mode = "k" })

-- The line names, one per line, for tunnel t of level n, and second a
-- parallel list of their thicknesses in metres. With `random` (a function
-- returning numbers in [0, 1)), paper runs outside zones become shorter.
function M.layout(n, t, random)
	local names, thick, bands = {}, {}, {}
	local open
	for _, b in ipairs(M.get(n).tunnels[t].beats) do
		local kind, count = b[1], b[2]
		local th = b[4] or fracture.MATERIALS[kind].thickness
		if random and kind == "paper" and not b.zone and count >= M.JITTER_MIN then
			count = math.max(1, math.floor(count * (1 - M.JITTER * random()) + 0.5))
		end
		if b.zone then
			if not open or open.kind ~= b.zone then
				open = { kind = b.zone, from = #names }
				bands[#bands + 1] = open
			end
		else
			open = nil
		end
		for _ = 1, count do
			names[#names + 1] = kind
			thick[#thick + 1] = th
		end
		if open then open.to = #names end
	end
	bands_of[names] = bands
	return names, thick
end

-- Density (kg/m^3) of what fills tunnel t of level n: the tunnel's own
-- `medium`, or sea-level air.
function M.medium(n, t)
	return M.get(n).tunnels[t].medium or growth.AIR
end

-- Zones of other mediums in a layout M.layout returned, as a list of
-- {from, to, medium, real, kind} in heights (see growth.new), or nil.
function M.zones(n, t, layout)
	local bands = bands_of[layout]
	if not bands or #bands == 0 then return nil end
	local zones = {}
	for _, b in ipairs(bands) do
		zones[#zones + 1] = zone_def(b.kind, b.from, b.to)
	end
	return zones
end

-- Every level above stands on the same concrete floor, FLOOR_THICKNESS
-- thick: the slab a house is built on, 10 to 15 cm of concrete. The rubber ball of levels 1 and 2 never even cracks it; the iron
-- ball pumped through level 3 cracks it at most once, through level 4 a few
-- times, and through level 5 breaks it.
M.FLOOR_THICKNESS = 0.15 -- m

-- The lines below the floor of tunnel t of level n, as M.layout returns the
-- lines above: their names from the floor down, and their thicknesses by
-- line index (-1 for the floor). A level below the floor stands on nothing
-- that breaks: nil.
function M.below(n, t)
	if M.level_number(n) < 1 then return nil end
	return { "concrete" }, { [-1] = M.FLOOR_THICKNESS }
end

-- Number of tunnels in level n.
function M.tunnel_count(n)
	return #M.get(n).tunnels
end

return M
