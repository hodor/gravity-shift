-- A ball bouncing in a vertical tunnel between a floor and a stack of lines,
-- with gravity the player can shift up or down.
--
-- One line is one metre, so heights are in metres, measured up from the floor
-- at 0, and speeds in m/s. Line i (from 1) sits at height gap + i. Gravity
-- pulls the ball at `gravity` m/s^2 toward the floor (gravity_dir = -1) or
-- toward the lines (gravity_dir = 1).
--
-- Lines also stack below the floor: the floor is line -1, the top of that
-- stack, and line -k sits at height 1 - k. Lines below break and bounce the
-- ball by the same rule as lines above. With no lines below, the floor never
-- breaks.
--
-- The ball bounces off the floor and off any line it cannot break, keeping its
-- speed, whichever way gravity points. Each line is a slab of a material at a
-- thickness, and it breaks when the ball's kinetic energy reaches the energy
-- the slab takes (main/fracture.lua). A line that breaks takes the energy the
-- break used and the speed the ball spends carrying the plug it pushes out;
-- the ball flies on to the next.
--
-- Shifting gravity is how the ball gains speed: shifted up as the ball leaves
-- the floor, gravity speeds it all the way to the lines; shifted down as it
-- leaves a line, gravity speeds it all the way to the floor. Each well-timed
-- shift adds speed, until the ball hits hard enough to break the line above.
--
-- Motion is exact per step: the ball moves under constant acceleration between
-- hits, each solved in closed form, so one long step lands where many short
-- steps would.
local drag = require("main.drag")
local energy = require("main.energy")
local fracture = require("main.fracture")

local M = {}

M.DEFAULT_GRAVITY = 9.80665 -- m/s^2, standard gravity
M.DEFAULT_GAP = 2         -- empty lines between the floor and line 1: line 1 is a room's ceiling, 3 m up
M.AIR = 1.225             -- density of sea-level air, kg/m^3; one line is one metre
M.SPHERE_CD = 0.47        -- drag coefficient of a sphere

-- What the ball can be made of: density (kg/m^3), the temperature (K) at
-- which it burns (oxidises in air) and the temperature (K) at which it melts.
-- Iron and tungsten melt at 1811 K and 3695 K (CRC Handbook). Vulcanised
-- rubber does not melt: it pyrolyses between 500 and 700 K (thermogravimetry
-- of natural rubber), taken as 650 K. Diamond has no melting point at one
-- atmosphere: it turns to vapour near 3915 K (CRC Handbook, carbon).
--
-- restitution is the coefficient of restitution of the ball on the floor: the
-- share of its hit speed a bounce keeps when the player does not pump it.
-- Rubber is set to 0.7, which returns a ball dropped from 1.75 m (centre) to 0.91 m (centre), 0.80 m above its resting height.
-- Iron takes 0.6, the measured 0.597 of a steel ball on concrete (Physics
-- Factbook, 92 cm drop). Diamond takes 0.65, the 0.658 measured for a glass
-- marble, the nearest measured hard brittle ball. Tungsten has no measured
-- value, and takes 0.55, below iron as its denser mass dents the floor more.
M.BALLS = {
	rubber = { name = "rubber", density = 1100, burns = 550, melts = 650, restitution = 0.7 },
	iron = { name = "iron", density = 7870, burns = 1100, melts = 1811, restitution = 0.6 },
	tungsten = { name = "tungsten", density = 19300, burns = 1300, melts = 3695, restitution = 0.55 },
	diamond = { name = "diamond", density = 3510, burns = 1100, melts = 3915, restitution = 0.65 },
}
M.REST_SPEED = 0.1        -- a bounce slower than this (m/s) leaves the ball at rest against what it hit
M.MAX_SPEED = 2.998e8     -- speeds stop growing at the speed of light, m/s
M.BREAK_GRAVITY_LOSS = 0.99 -- gravity kept when a wall breaks (1 turns this off)
M.SPRING_BOOST = 1.6      -- speed multiplier of a bounce on the charged floor
M.SPRING_MIN_HIT = 1      -- floor hits slower than this (m/s) keep the charge
M.FIXED_ENERGY = 8        -- joules that break a line with no material

-- Line types. A line of type t is a slab of the fracture material of the same
-- name (main/fracture.lua), at the thickness config.thickness gives for its
-- line or the material's own. It breaks when the ball's kinetic energy reaches
-- M.break_energy: the material's energy at that thickness. The speed that
-- takes is M.strength, the same at every height. The plug the ball pushes out
-- is carried on with it: that costs the ball speed after the break (the
-- momentum share m / (m + plug)), never energy to break it. A line with no
-- material (a core, spring, ore or mass) breaks at FIXED_ENERGY.
--
-- Every wall wears: it loses t.wear (the material's wear) of its break energy
-- with every hit that fails to break it and reaches at least WEAR_MIN of the
-- speed the wall needs, cracking more each time (the speed it needs is
-- multiplied by sqrt(1 - wear) per hit). A tap below that does nothing.
-- Glass, brick and concrete wear fastest. Wear is what keeps every wall
-- breakable by a ball that pumps: its break energy falls toward zero while the
-- ball keeps hitting it near its need.
--
-- t.force is the wall's presentation rank (its fracture rank, 1 for a line with
-- no material): the number the screen effects and the tunnel map read, ascending
-- with the wall's energy.
--
-- A spring (t.spring) charges the floor with t.spring elastic bounces when it
-- breaks: each floor bounce while charged sends the ball back SPRING_BOOST
-- times faster than it hit.
--
-- A bounce on the floor keeps only the ball's restitution of its hit speed,
-- and state.contact records the full hit speed: a shift made as the ball
-- bounces (M.rewind) puts the ball back on that full speed, so a pumped
-- bounce loses nothing and a bounce left alone loses energy until the ball
-- rests. A bounce off an unbreakable line loses energy the same way, and
-- comes to rest against the line (state.rests counts these touches, which are
-- not hits) once gravity points at the line and the rebound is slower than
-- REST_SPEED.
--
-- Contacts happen at the ball's surface: the ball's centre is its radius above
-- the floor and its radius below a line (M.floor_contact, M.line_contact).
-- state.height is the centre's height.
--
-- An ore (t.ball) turns the ball into that material for good: a denser ball
-- has less drag and a higher top speed in air.
--
-- A gravity core (t.gravity) multiplies gravity by t.gravity when it breaks.
-- Every other wall (any type but paper) takes a little of gravity's
-- strength when it breaks: gravity keeps BREAK_GRAVITY_LOSS of itself, never
-- going below the starting gravity.
-- Stronger gravity adds more speed per crossing, so every line after it
-- takes fewer shifts. Cores appear only where a layout places them.
M.TYPES = {
	{ name = "diamond" },
	{ name = "obsidian" },
	{ name = "titanium" },
	{ name = "stone" },
	{ name = "concrete" },
	{ name = "steel", every = 100 },
	{ name = "brick" },
	{ name = "wood", every = 25 },
	{ name = "glass" },
	{ name = "card", every = 5 },
	{ name = "crate", crate = true },
	{ name = "paper", every = 1 },
	{ name = "core", gravity = 2.0 },
	{ name = "spring", spring = 3 },
	{ name = "iron_ore", ball = "iron" },
	{ name = "tungsten_ore", ball = "tungsten" },
}

-- Every fantasy material of fracture.lua is a wall type too, ahead of the real
-- ones, strongest first. Each type takes its wear and presentation rank from
-- its material.
do
	local fantasy = {}
	for name, mat in pairs(fracture.MATERIALS) do
		if mat.fantasy then fantasy[#fantasy + 1] = name end
	end
	table.sort(fantasy, function(a, b) return fracture.MATERIALS[a].rank > fracture.MATERIALS[b].rank end)
	for k, name in ipairs(fantasy) do table.insert(M.TYPES, k, { name = name }) end
	for _, t in ipairs(M.TYPES) do
		local mat = fracture.MATERIALS[t.name]
		t.wear = mat and mat.wear
		t.force = mat and mat.rank or 1
	end
end

M.TYPE_BY_NAME = {}
for _, t in ipairs(M.TYPES) do M.TYPE_BY_NAME[t.name] = t end

-- True for a line that is only in the way: not paper, and not a core, a
-- spring, an ore or mass that gives the ball something.
function M.is_wall(t)
	return t.name ~= "paper" and not t.gravity and not t.spring and not t.ball
end

-- The type of line i in the repeating pattern used when no layout is given.
function M.type_of(i)
	for _, t in ipairs(M.TYPES) do
		if t.every and i % t.every == 0 then return t end
	end
	return M.TYPE_BY_NAME.paper
end

-- Height of the ball's centre when it starts, at rest in the hand: a standing
-- person's height, metres.
M.START_HEIGHT = 1.75

local function start_state(state)
	-- At rest at a person's height, falling: it bounces back to the same
	-- height, far below line 1, so nothing breaks until the player shifts.
	state.height = M.START_HEIGHT
	state.velocity = 0
	state.broken = 0
	state.broken_below = 0 -- lines broken below the floor
	state.gravity_dir = -1 -- -1 toward the floor, 1 toward the lines
	state.hits = 0         -- hits on lines too strong to break
	state.rests = 0        -- times the ball came to rest against such a line
	state.last_event = nil -- "floor", "spring", "bounce" or "break": the latest hit
	state.spring = 0       -- elastic floor bounces left
	state.springs = 0      -- elastic floor bounces used
	state.wear = {}        -- line index -> hits it has taken without breaking
	state.contact = nil    -- the latest bounce: {height, velocity, age}; velocity is the lossless speed
	return state
end

-- Materials rank rubber < iron < tungsten < diamond. Picking the ball's own
-- material again stacks it: each stack adds STACK_GAIN of the material's
-- density, up to MAX_STACKS (5x iron is denser than plain iron, still
-- lighter than 1x tungsten). Picking any other material turns the ball into
-- 1x of it, with that material's own density: its stacks are lost.
-- A change of density keeps the ball's kinetic energy: its speed becomes
-- speed * sqrt(m_old / m_new), so a denser ball is slower and the change adds
-- no energy.
-- Diamond, the hardest, loses half as much speed breaking walls. Returns what
-- happened: "stack" or "become", or nil when nothing changed.
M.RANK = { rubber = 0, iron = 1, tungsten = 2, diamond = 3 }
M.STACK_GAIN = 0.25
M.MAX_STACKS = 5

local function material(name, base, stacks, extra)
	local def = M.BALLS[name]
	extra = extra or 0
	return {
		name = name, burns = def.burns, melts = def.melts, base = base, stacks = stacks, extra = extra,
		density = base * (1 + M.STACK_GAIN * (stacks - 1)) + extra,
	}
end

function M.become(state, name)
	local old = state.ball
	local new = M.BALLS[name]
	local m_old = M.mass(state)
	local result
	if old and name == old.name then
		local stacks = old.stacks or 1
		if stacks >= M.MAX_STACKS then return nil end
		state.ball = material(old.name, old.base or old.density, stacks + 1, old.extra)
		result = "stack"
	else
		state.ball = material(name, new.density, 1)
		result = "become"
	end
	state.velocity = state.velocity * math.sqrt(m_old / M.mass(state))
	return result
end

-- config.layout, when given, is a list of type names, one per line from
-- line 1; past its end there are no more lines and the level is clear.
-- config.medium is the density (kg/m^3) of what fills the tunnel: 0, the
-- default, is a vacuum with no drag. config.ball is a material from BALLS
-- (rubber by default) and config.radius the ball's radius in metres.
-- config.zones lists bands of another medium, each {from, to, medium, real,
-- kind} in heights: medium is the density that sets its drag, real the
-- density that sets buoyancy (a liquid buoys the ball), kind its name.
-- config.below, when given, is a list of type names for the lines below,
-- from the floor (line -1) down; with none, the floor never breaks.
-- config.thickness maps a line's index (negative below the floor) to its
-- thickness in metres; a line it leaves out has its material's own thickness.
function M.new(config)
	config = config or {}
	local state = {
		gravity = config.gravity or M.DEFAULT_GRAVITY,
		base_gravity = config.base_gravity or config.gravity or M.DEFAULT_GRAVITY,
		gap = config.gap or M.DEFAULT_GAP,
		medium = config.medium or 0,
		ball = material(config.ball or "rubber", M.BALLS[config.ball or "rubber"].density, 1),
		radius = config.radius or M.BASE_RADIUS,
		base_radius = M.BASE_RADIUS,
		zones = config.zones,
		thickness = config.thickness or {},
	}
	assert(not state.zones or state.medium > 0, "zones need a medium around them")
	if config.layout then
		state.layout = {}
		for i, name in ipairs(config.layout) do
			state.layout[i] = assert(M.TYPE_BY_NAME[name], "unknown line type " .. tostring(name))
		end
	end
	if config.below then
		state.below = {}
		for k, name in ipairs(config.below) do
			state.below[k] = assert(M.TYPE_BY_NAME[name], "unknown line type " .. tostring(name))
		end
	end
	return start_state(state)
end

function M.reset(state)
	start_state(state)
end

-- The type of line i in this state's layout, or nil past the layout's end.
-- A negative i is a line below the floor: nil when there are none.
function M.line_type(state, i)
	if i < 0 then return state.below and state.below[-i] end
	if state.layout then return state.layout[i] end
	return M.type_of(i)
end

-- Height of the surface of line i the ball meets: gap + i above, 1 + i below.
function M.line_height(state, i)
	if i < 0 then return 1 + i end
	return state.gap + i
end

-- True once every line below the floor is broken: there is no floor left.
function M.cleared_below(state)
	return state.below ~= nil and state.broken_below >= #state.below
end

-- Index of the first unbroken line below: the floor the ball stands on.
function M.next_below(state)
	return -(state.broken_below + 1)
end

-- True once every line of the layout is broken.
function M.cleared(state)
	return state.layout ~= nil and state.broken >= #state.layout
end

-- Index of the first unbroken line, and its height.
function M.next_line(state)
	return state.broken + 1
end

function M.first_unbroken(state)
	return state.gap + state.broken + 1
end

-- Height of the ball's centre when its surface rests on the floor, the first
-- unbroken line below; nil when every line below is broken.
function M.floor_contact(state)
	if M.cleared_below(state) then return nil end
	return M.line_height(state, M.next_below(state)) + state.radius
end

-- Height of the ball's centre when its surface touches the first unbroken
-- line, or nil when every line is broken.
function M.line_contact(state)
	if M.cleared(state) then return nil end
	return M.first_unbroken(state) - state.radius
end

M.LIQUID = 100 -- kg/m^3: a medium at least this dense is a liquid, which buoys the ball
M.BASE_RADIUS = 0.11 -- metres: the ball's own size, a 22 cm solid rubber ball (6.1 kg)
M.MAX_SPRING = 5    -- most elastic floor charges the ball can hold
M.WEAR_MIN = 0.5    -- share of the speed a wall needs a failed hit must reach to wear it
M.RELAX = 20        -- seconds for extra gravity and mass to fade most of the way back

-- Adds n elastic floor charges, up to MAX_SPRING.
function M.add_spring(state, n)
	state.spring = math.max(0, math.min(M.MAX_SPRING, state.spring + n))
end

-- Lets gravity's extra strength and the ball's extra size fade back toward
-- the starting gravity and the ball's own size over dt seconds.
function M.relax(state, dt)
	if not (dt > 0) then return end
	local k = math.exp(-dt / M.RELAX)
	if state.gravity > state.base_gravity then
		state.gravity = state.base_gravity + (state.gravity - state.base_gravity) * k
	end
	local base = state.base_radius or M.BASE_RADIUS
	if state.radius > base then state.radius = base + (state.radius - base) * k end
end

-- The zone at height h for a ball moving the way d, or nil.
function M.zone_at(state, h, d)
	if state.zones then
		local p = h + (d or 0) * 1e-9
		for _, z in ipairs(state.zones) do
			if p >= z.from and p < z.to then return z end
		end
	end
	return nil
end

-- Density of what fills the tunnel at height h, for a ball there moving the
-- way d (1 up, -1 down): a zone's medium inside it, the tunnel's outside.
function M.medium_at(state, h, d)
	local z = M.zone_at(state, h, d)
	if z then return z.medium end
	return state.medium
end

-- Drag constant k of the ball in a medium, per metre: the ball slows by
-- k * v^2 along its motion. For a sphere k = 3 rho_fluid Cd / (8 rho_ball r).
local function k_in(state, medium)
	if not (medium > 0) then return 0 end
	return 3 * medium * M.SPHERE_CD / (8 * state.ball.density * state.radius)
end

-- A liquid lifts the ball LIFT times harder than real buoyancy, so a ball
-- lighter than LIFT times the liquid's density is pushed back against
-- gravity. Each time a liquid zone turns the ball back, the zone's lift
-- keeps LIFT_WEAR of itself, the way a wall wears under hits, so every
-- liquid lets every ball through after a few tries. A net pull weaker than
-- MIN_PULL of gravity is MIN_PULL along gravity, so the ball never hangs.
M.LIFT = 2
M.LIFT_WEAR = 0.75
M.MIN_PULL = 0.05

-- Lift of a liquid zone after its push-backs.
function M.lift(z)
	return M.LIFT * M.LIFT_WEAR ^ (z.pushes or 0)
end

-- The liquid zone at height h for a ball moving the way d, or nil.
local function liquid_at(state, h, d)
	local z = M.zone_at(state, h, d)
	if z and (z.real or z.medium) >= M.LIQUID then return z end
	return nil
end

-- Net pull on the ball in a medium, as a strength and a direction (1 up,
-- -1 down): gravity, less a liquid's lift, which can turn it around.
local function pull(state, liquid)
	if not liquid then return state.gravity, state.gravity_dir end
	local net = 1 - M.lift(liquid) * (liquid.real or liquid.medium) / state.ball.density
	if net > -M.MIN_PULL and net < M.MIN_PULL then net = M.MIN_PULL end
	if net > 0 then return state.gravity * net, state.gravity_dir end
	return state.gravity * -net, -state.gravity_dir
end

local function direction(state)
	local v = state.velocity
	if v > 0 then return 1 elseif v < 0 then return -1 end
	-- At rest the ball goes the way it is pulled where gravity points.
	local _, dir = pull(state, liquid_at(state, state.height, state.gravity_dir))
	return dir
end

-- Drag constant k where the ball is now.
function M.drag_k(state)
	return k_in(state, M.medium_at(state, state.height, direction(state)))
end

-- The tunnel's own medium is what the ball pumps in, so its top speed there
-- bounds every wall: pumping closes in on it and never passes it.
-- math.huge in a vacuum.
function M.top_speed(state)
	local k = k_in(state, state.medium)
	if k == 0 then return math.huge end
	return drag.terminal(state.gravity, k)
end

M.MAX_MASS = 1e100 -- kg: a ball's mass stops growing here, far from overflow

-- The ball's mass, kg, at most MAX_MASS.
function M.mass(state)
	return math.min(energy.mass(state.ball.density, state.radius), M.MAX_MASS)
end

-- Scale on the part of its speed a break takes from the ball: 1, halved for a
-- diamond ball (the hardest, which cuts through), times a super ball's own
-- loss factor.
function M.loss_scale(state)
	local scale = 1
	if state.ball.name == "diamond" then scale = 0.5 end
	if M.is_super(state) then scale = scale * (M.SUPER[state.ball.name].loss or 1) end
	return scale
end

-- A ball at MAX_STACKS of a material is super: its impact energy is power^2
-- times that of its speed alone, and it loses less breaking walls (loss).
-- Super diamond is close to unstoppable. Rubber has no super form.
M.SUPER = {
	iron = { power = 1.4, loss = 0.7, label = "SUPER IRON" },
	tungsten = { power = 2.0, loss = 0.5, label = "SUPER TUNGSTEN" },
	diamond = { power = 5.0, loss = 0.15, label = "SUPER DIAMOND" },
}

function M.is_super(state)
	local b = state.ball
	return b ~= nil and (b.stacks or 1) >= M.MAX_STACKS and M.SUPER[b.name] ~= nil
end

-- How hard the ball hits for its speed: 1, or a super ball's power. The break
-- test compares hit * power with the speed a line needs.
function M.power(state)
	if M.is_super(state) then return M.SUPER[state.ball.name].power end
	return 1
end

-- Paper above a band of liquid is soaked: it keeps WET of its strength;
-- paper inside the liquid, and DRIP lines above it, keeps only DISSOLVED. A ball slowed nearly to a
-- stop by the liquid still breaks it, so the ball always makes its way
-- through, at its top speed in the liquid at the slowest.
M.WET = 0.2
M.DISSOLVED = 0.02 -- paper inside a liquid has all but dissolved
M.DRIP = 20        -- lines above a liquid whose paper is dissolved too: the ball
                   -- leaves the liquid slow and needs room to speed up again

-- How soaked the paper at height h is: "in" a liquid zone, "above" one, or nil.
function M.wet(state, h)
	local above
	for _, z in ipairs(state.zones or {}) do
		if (z.real or z.medium) >= M.LIQUID and h >= z.from then
			if h <= z.to + M.DRIP then return "in" end
			above = "above"
		end
	end
	return above
end

-- Thickness in metres of line i, or nil for a line with no material.
function M.line_thickness(state, i)
	local lt = M.line_type(state, i)
	local mat = lt and fracture.MATERIALS[lt.name]
	if not mat then return nil end
	return state.thickness[i] or mat.thickness
end

-- Kg of the plug the ball pushes out of line i as it breaks it; 0 for a line
-- with no material.
function M.plug_mass(state, i)
	local th = M.line_thickness(state, i)
	if not th then return 0 end
	return fracture.plug_mass(M.line_type(state, i).name, th, 2 * state.radius)
end

-- Joules the ball must bring to break line i: the material's energy at the
-- line's thickness for the ball's diameter, or FIXED_ENERGY for a line with
-- no material. The plug the
-- ball carries on is not counted here: it takes speed from the ball after the
-- break (see arrive), so a bigger or denser ball loses a smaller share.
function M.break_energy(state, i)
	local th = M.line_thickness(state, i)
	if not th then return M.FIXED_ENERGY end
	return fracture.energy(M.line_type(state, i).name, th, 2 * state.radius)
end

-- Hit speed line i needs to break: sqrt(2 E / m) for its break energy E. It
-- does not depend on the line's height, only on the wall and the ball. The
-- floor with no lines below needs math.huge.
function M.strength(state, i)
	local lt = M.line_type(state, i)
	if not lt then return math.huge end
	local full = math.sqrt(2 * M.break_energy(state, i) / M.mass(state))
	if lt.name == "paper" or lt.crate then
		local wet = M.wet(state, M.line_height(state, i))
		if wet == "in" then full = full * M.DISSOLVED elseif wet then full = full * M.WET end
	end
	local hits = state.wear[i]
	-- Each failed hit takes `wear` of the break energy, so the speed it takes
	-- is multiplied by sqrt(1 - wear).
	if lt.wear and hits then return full * (1 - lt.wear) ^ (hits / 2) end
	return full
end

-- First and last line of the run of walls of the same type as line i, from
-- the first unbroken line on. A run of several is drawn as one block.
function M.block_at(state, i)
	local lt = M.line_type(state, i)
	local a, b = i, i
	while a - 1 > state.broken and M.line_type(state, a - 1) == lt do a = a - 1 end
	while M.line_type(state, b + 1) == lt do b = b + 1 end
	return a, b
end

-- Height at which gravity stops the ball and turns it around, when gravity
-- points against the motion; nil when gravity points along it. Lines broken
-- on the way take a little speed, so the ball turns a little sooner.
function M.turn_height(state)
	local v = state.velocity
	local dv = direction(state)
	local g, dir = pull(state, liquid_at(state, state.height, dv))
	if v == 0 or (v > 0) == (dir > 0) then return nil end
	local medium = M.medium_at(state, state.height, dv)
	local k = k_in(state, medium)
	local d
	if k > 0 then
		local _, x = drag.against_stop(math.abs(v), g, k)
		d = x
	else
		d = v * v / (2 * state.gravity)
	end
	return v > 0 and state.height + d or state.height - d
end

-- Crossings of the gap between the floor and line i, with gravity always
-- pointing the way the ball moves, that take a ball from rest to the speed
-- line i needs. A crossing runs from the ball's surface on the floor to its
-- surface on the line: the line's height less the ball's diameter. Each such
-- crossing adds 2 * gravity * (that distance) to the square of the speed, and
-- the line needs strength(i)^2 whatever its height, so a higher line takes
-- fewer crossings, and so does stronger gravity.
function M.crossings_needed(state, i)
	local h = state.gap + i - 2 * state.radius
	if not (h > 0) then return math.huge end
	local need = M.strength(state, i)
	local k = k_in(state, state.medium)
	if k > 0 then
		-- With drag, n crossings from rest reach w^2 (1 - e^(-2 k L n)).
		local x = need * need * k / state.gravity
		if x >= 1 then return math.huge end
		return math.ceil(-math.log(1 - x) / (2 * k * h))
	end
	return math.ceil(need * need / (2 * state.gravity * h))
end

-- The share of its hit speed a floor bounce keeps, from the ball's material.
function M.restitution(state)
	local def = M.BALLS[state.ball.name]
	return def and def.restitution or 1
end

-- Puts the ball back on its latest bounce, at the speed it hit with, when the
-- bounce is at most `within` seconds old, and returns the seconds since it;
-- nil when there is no such bounce. The caller changes gravity and steps the
-- ball on for that long.
function M.rewind(state, within)
	local c = state.contact
	if not c or c.age > within then return nil end
	local age = c.age
	state.height, state.velocity = c.height, c.velocity
	state.contact = { height = c.height, velocity = c.velocity, age = 0 }
	return age
end

-- Shifts gravity to point up (1) or down (-1). With no argument, flips it.
function M.shift(state, dir)
	state.gravity_dir = dir or -state.gravity_dir
end

-- Smallest t > 0 with h + v t + a t^2 / 2 = target, or nil. A root within a
-- femtosecond is dropped when the ball is already at the target (the line it
-- just left) and kept when the target is a distance away, however fast the
-- ball is.
local function time_to(h, v, a, target)
	if a == 0 then
		if v == 0 then return nil end
		local t = (target - h) / v
		return t > 0 and t or nil
	end
	local disc = v * v + 2 * a * (target - h)
	if disc < 0 then return nil end
	local r = math.sqrt(disc)
	local q = -(v + (v >= 0 and r or -r)) / 2
	local best
	local apart = target ~= h
	local function try(t)
		if t and t > 0 and (t > 1e-15 or apart) and (not best or t < best) then best = t end
	end
	try(q / (a / 2))
	if q ~= 0 then try((h - target) / q) end
	return best
end

local function clamp_speed(v)
	if v > M.MAX_SPEED then return M.MAX_SPEED end
	if v < -M.MAX_SPEED then return -M.MAX_SPEED end
	return v
end

-- Whether an elastic charge throws the ball back from the surface it hits
-- going the way d (1 up, -1 down) at speed hit: the surface gravity points at,
-- with a charge left, hit at SPRING_MIN_HIT or faster.
local function springs(state, d, hit)
	return state.spring > 0 and state.gravity_dir == d and hit >= M.SPRING_MIN_HIT
end

-- The ball, going the way d (1 up, -1 down), reaches line i at speed hit with
-- its centre at h: it breaks the line and flies on, or bounces off it.
local function hit_line(state, i, d, hit, h)
	state.height = h
	local need = M.strength(state, i)
	local lt = M.line_type(state, i)
	if lt and hit * M.power(state) >= need then
		if i > 0 then state.broken = i else state.broken_below = -i end
		-- The break takes the energy the wall needs and shares what is left with
		-- the plug it pushes out: the ball keeps m / (m + plug) of the speed
		-- left over, and a diamond or super ball loses a smaller part of it.
		local m = M.mass(state)
		local residual = m / (m + M.plug_mass(state, i)) * math.sqrt(math.max(0, hit * hit - need * need))
		state.velocity = d * clamp_speed(residual + (1 - M.loss_scale(state)) * (hit - residual))
		if lt.gravity then
			state.gravity = state.gravity * lt.gravity
		elseif M.is_wall(lt) then
			state.gravity = math.max(state.base_gravity, state.gravity * M.BREAK_GRAVITY_LOSS)
		end
		if lt.spring then M.add_spring(state, lt.spring) end
		if lt.ball then M.become(state, lt.ball) end
		state.last_event = "break"
		state.contact = nil
		return
	end
	-- A rebound loses energy: the ball keeps its restitution of the hit speed,
	-- and a perfect shift (run.shift) restores the full speed from contact. A
	-- rebound slower than REST_SPEED with gravity pulling toward the surface
	-- leaves the ball at rest against it.
	local rebound = hit * M.restitution(state)
	local rest = state.gravity_dir == d and rebound < M.REST_SPEED
	state.velocity = rest and 0 or -d * clamp_speed(rebound)
	if i > 0 then
		if rest then state.rests = state.rests + 1 else state.hits = state.hits + 1 end
		state.last_event = "bounce"
	else
		state.last_event = "floor"
	end
	state.contact = { height = h, velocity = -d * clamp_speed(hit), age = 0 }
	if lt and lt.wear and hit * M.power(state) >= M.WEAR_MIN * need then
		state.wear[i] = (state.wear[i] or 0) + 1
	end
end

-- The ball reaches the floor, or the first unbroken line with its centre at
-- `top`, at speed `hit`: an elastic charge throws it back from the surface
-- gravity points at; otherwise it breaks the line or bounces off it.
local function arrive(state, event, hit, top)
	local d = event == "floor" and -1 or 1
	local h = event == "floor" and M.floor_contact(state) or top
	if springs(state, d, hit) then
		state.height = h
		state.spring = state.spring - 1
		state.springs = state.springs + 1
		local full = clamp_speed(hit * M.SPRING_BOOST)
		state.velocity = -d * full
		state.last_event = "spring"
		state.contact = { height = h, velocity = -d * full, age = 0 }
		return
	end
	hit_line(state, event == "floor" and M.next_below(state) or M.next_line(state), d, hit, h)
end

-- The next thing the ball meets in a medium: "floor", "line", "boundary"
-- (the edge of a zone), "stop" (gravity turns it around in mid-air) or nil;
-- the seconds until it; the speed it arrives with; and for a boundary, its
-- height.
local floats

local function next_drag_event(state)
	local h, v = state.height, state.velocity
	local s = math.abs(v)
	local d = direction(state)
	local medium = M.medium_at(state, h, d)
	local k = k_in(state, medium)
	local g, dir = pull(state, liquid_at(state, h, d))
	local target, dist
	if d > 0 then
		if not M.cleared(state) then target, dist = "line", M.line_contact(state) - h end
	elseif not M.cleared_below(state) then
		target, dist = "floor", h - M.floor_contact(state)
	end
	-- The nearest zone edge ahead.
	local edge
	if state.zones then
		for _, z in ipairs(state.zones) do
			for _, e in ipairs({ z.from, z.to }) do
				local ahead = (e - h) * d
				if ahead > 1e-12 and (not edge or ahead < (edge - h) * d) then edge = e end
			end
		end
	end
	local edge_dist = edge and math.abs(edge - h)
	if edge_dist and dist and edge_dist >= dist then edge, edge_dist = nil, nil end
	if d == dir then
		if edge then
			local t, s1 = drag.along_time_to(s, g, k, edge_dist)
			return "boundary", t, s1, edge
		end
		if not target then return nil end
		if dist <= 0 then return target, 0, s end
		local t, s1 = drag.along_time_to(s, g, k, dist)
		return target, t, s1
	end
	local t_stop, x_stop = drag.against_stop(s, g, k)
	if edge and edge_dist <= x_stop then
		local t, s1 = drag.against_time_to(s, g, k, edge_dist)
		if t then return "boundary", t, s1, edge end
	end
	if target and dist <= x_stop then
		local t, s1 = drag.against_time_to(s, g, k, dist)
		if t then return target, t, s1 end
	end
	return "stop", t_stop, 0
end

-- Speed below which a ball crossing a liquid's surface, pulled back on both
-- sides of it, stops there and floats.
M.FLOAT_SPEED = 0.5

-- Whether the ball at a zone edge is pulled toward the edge from both sides.
floats = function(state)
	local h = state.height
	local _, below = pull(state, liquid_at(state, h, -1))
	local _, above = pull(state, liquid_at(state, h, 1))
	return below > 0 and above < 0
end

-- Moves the ball t seconds in a medium with no event in between.
local function drift(state, t)
	local s = math.abs(state.velocity)
	local d = direction(state)
	local medium = M.medium_at(state, state.height, d)
	local k = k_in(state, medium)
	local g, dir = pull(state, liquid_at(state, state.height, d))
	local s1, x
	if d == dir then
		s1, x = drag.along_after(s, g, k, t)
	else
		s1, x = drag.against_after(s, g, k, t)
	end
	state.height = state.height + d * x
	state.velocity = clamp_speed(d * s1)
end

-- The next thing the ball meets in vacuum: "floor", "line", "rest_floor" or
-- "rest_line" (resting against it, pulled onto it) or nil; the seconds until
-- it; and the speed it arrives with. A ball inside the floor or a line is
-- brought to its surface first.
local function vacuum_event(state)
	local h, v = state.height, state.velocity
	local a = state.gravity_dir * state.gravity
	local floor_h, top = M.floor_contact(state), M.line_contact(state)
	if floor_h and h <= floor_h and v == 0 and a < 0 then return "rest_floor" end
	if top and h >= top and v == 0 and a > 0 then return "rest_line" end
	if floor_h and h < floor_h then
		if v < 0 then return "floor", 0, -v end
		h = floor_h
	end
	if top and h > top then
		if v > 0 then return "line", 0, v end
		h = top
	end
	local t_line = top and time_to(h, v, a, top) or nil
	local t_floor = floor_h and time_to(h, v, a, floor_h) or nil
	local event, t
	if t_line then event, t = "line", t_line end
	if t_floor and (not t or t_floor < t) then event, t = "floor", t_floor end
	if not event then return nil end
	return event, t, math.abs(v + a * t)
end

-- The next event of the ball in whatever fills the tunnel: for a medium, see
-- next_drag_event; in vacuum only "floor" or "line", or nil.
local function next_event(state)
	if state.medium > 0 then return next_drag_event(state) end
	local event, t, hit = vacuum_event(state)
	if event == "rest_floor" or event == "rest_line" then return nil end
	return event, t, hit
end

-- Follows the ball through boundaries and mid-air stops to its next hit on
-- the floor or a line, without moving it. Returns the seconds until the hit,
-- the speed it arrives with and "floor" or "line", or nil. With `line_only`
-- the ball bounces off the floor (as a floor hit does, springs included) and
-- the hit it returns is the next one on a line, nil if the ball comes to rest
-- on the floor first.
local function look_ahead(state, line_only)
	local probe = {
		height = state.height, velocity = state.velocity, gravity = state.gravity,
		gravity_dir = state.gravity_dir, gap = state.gap, broken = state.broken, layout = state.layout,
		below = state.below, broken_below = state.broken_below or 0,
		thickness = state.thickness, wear = state.wear,
		medium = state.medium, zones = state.zones, ball = state.ball, radius = state.radius,
		spring = state.spring or 0,
	}
	local t = 0
	for _ = 1, 24 do
		local event, te, hit, edge = next_event(probe)
		if not event then return nil end
		t = t + te
		if event == "line" or (event == "floor" and not line_only) then return t, hit, event end
		if event == "floor" then
			local v
			if springs(probe, -1, hit) then
				probe.spring = probe.spring - 1
				v = hit * M.SPRING_BOOST
			elseif hit * M.power(probe) >= M.strength(probe, M.next_below(probe)) then
				return nil -- the ball breaks through the floor
			else
				v = hit * M.restitution(probe)
				if probe.gravity_dir < 0 and v < M.REST_SPEED then return nil end
			end
			probe.height, probe.velocity = M.floor_contact(probe), clamp_speed(v)
		elseif event == "boundary" then
			probe.height, probe.velocity = edge, direction(probe) * hit
		else
			drift(probe, te)
			probe.velocity = 0
		end
	end
	return nil
end

M.MAX_INSTANT_EVENTS = 1000 -- hits within a femtosecond of each other that one step handles

-- Advances the ball by dt seconds. Returns the number of lines broken in this step.
function M.step(state, dt)
	if not (dt > 0) then return 0 end
	local before = state.broken + state.broken_below
	local instant = 0 -- events so far in this step that took under a femtosecond
	local in_medium = state.medium > 0
	if state.floating and state.floating ~= state.gravity_dir then state.floating = nil end
	for _ = 1, 200000 do
		if not (dt > 0) or state.floating then
			if state.contact then state.contact.age = state.contact.age + dt end
			break
		end
		if in_medium then
			local event, t_event, hit, edge = next_drag_event(state)
			if not event or dt < t_event then
				drift(state, dt)
				if state.contact then state.contact.age = state.contact.age + dt end
				dt = 0
			else
				dt = dt - t_event
				if state.contact then state.contact.age = state.contact.age + t_event end
				if event == "boundary" then
					state.height, state.velocity = edge, direction(state) * hit
					if hit < M.FLOAT_SPEED and floats(state) then
						-- Pulled back on both sides of a liquid's surface: the
						-- ball floats there until gravity turns.
						state.velocity = 0
						state.floating = state.gravity_dir
					end
				elseif event == "stop" then
					local liquid = liquid_at(state, state.height, direction(state))
					drift(state, t_event)
					state.velocity = 0
					if liquid and direction(state) ~= state.gravity_dir then
						-- The liquid turned the ball back: it wears.
						liquid.pushes = (liquid.pushes or 0) + 1
						state.pushed_back = (state.pushed_back or 0) + 1
					end
				elseif event == "floor" and hit <= 1e-9 then
					-- Resting on the floor with gravity down.
					state.height, state.velocity = M.floor_contact(state), 0
					dt = 0
				elseif event == "line" and hit <= 1e-9 then
					-- Resting against a line with gravity up.
					state.height, state.velocity = M.line_contact(state), 0
					dt = 0
				else
					arrive(state, event, hit, M.line_contact(state))
					if t_event <= 1e-15 then
						instant = instant + 1
						if instant >= M.MAX_INSTANT_EVENTS then dt = 0 end
					end
				end
			end
		else
			local h, v = state.height, state.velocity
			local a = state.gravity_dir * state.gravity
			local event, t_event, hit = vacuum_event(state)
			if event == "rest_floor" or event == "rest_line" then
				-- Resting on the floor with gravity down, or against a line with gravity up.
				state.height = event == "rest_floor" and M.floor_contact(state) or M.line_contact(state)
				if state.contact then state.contact.age = state.contact.age + dt end
				dt = 0
			elseif not event or dt < t_event then
				state.height = h + v * dt + a * dt * dt / 2
				state.velocity = clamp_speed(v + a * dt)
				if state.contact then state.contact.age = state.contact.age + dt end
				dt = 0
			else
				dt = dt - t_event
				if state.contact then state.contact.age = state.contact.age + t_event end
				arrive(state, event, hit, M.line_contact(state))
				if t_event <= 1e-15 then
					instant = instant + 1
					if instant >= M.MAX_INSTANT_EVENTS then dt = 0 end
				end
			end
		end
	end
	return state.broken + state.broken_below - before
end

-- What a shift right now is worth, from 1 down to -1. Positive when gravity
-- points against the motion: a shift now turns it along the motion for the
-- rest of the crossing, and the gain is largest right after a bounce (1),
-- nothing at the middle of the gap (0) and a loss past it. 0 when gravity
-- already points along the motion, since a shift then only costs speed.
function M.shift_value(state)
	local v = state.velocity
	if v == 0 or (v > 0) == (state.gravity_dir > 0) then return 0 end
	local lo, hi = M.floor_contact(state), M.line_contact(state)
	if not hi or not lo or not (hi > lo) then return 0 end
	local L = hi - lo
	local d = v > 0 and (state.height - lo) or (hi - state.height)
	return (L - 2 * d) / L
end

-- Seconds until the ball next hits the floor or a line, or nil if it never will.
function M.time_to_hit(state)
	if state.medium > 0 then
		local t = look_ahead(state)
		return t
	end
	local event, t = vacuum_event(state)
	if event == "floor" or event == "line" then return t end
	return nil
end

-- The ball's next hit on the floor or a line: the seconds until it, the speed
-- it arrives with and "floor" or "line"; nil if it never hits anything.
function M.next_hit(state)
	if state.medium > 0 then return look_ahead(state) end
	local event, t, hit = vacuum_event(state)
	if event == "floor" or event == "line" then return t, hit, event end
	return nil
end

-- The ball's next hit on a line, past any floor bounce on the way: the seconds
-- until it and the speed it arrives with, under the gravity it has now. nil
-- when the ball turns back or comes to rest before reaching a line.
function M.next_line_hit(state)
	local t, hit = look_ahead(state, true)
	return t, hit
end

-- Speed the ball will hit with at its next hit on the floor or a line, or
-- its speed now if it will never hit anything.
function M.impact_speed(state)
	if state.medium > 0 then
		local t, hit = look_ahead(state)
		if not t then return math.abs(state.velocity) end
		return hit
	end
	local t = M.time_to_hit(state)
	if not t then return math.abs(state.velocity) end
	return math.abs(state.velocity + state.gravity_dir * state.gravity * t)
end

-- The ball's acceleration right now in m/s^2, signed (up is positive):
-- gravity less any liquid's lift, and the medium's drag against the motion.
function M.acceleration(state)
	local d = direction(state)
	local g, dir = pull(state, liquid_at(state, state.height, d))
	local v = state.velocity
	local k = state.medium > 0 and k_in(state, M.medium_at(state, state.height, d)) or 0
	local a = dir * g
	if v ~= 0 then a = a - (v > 0 and 1 or -1) * k * v * v end
	return a
end

-- Speed right now, in m/s.
function M.speed(state)
	return math.abs(state.velocity)
end

return M
