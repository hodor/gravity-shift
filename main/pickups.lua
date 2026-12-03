-- Bonus items: debris that flies out of a broken wall, to be tapped.
--
-- Every wall that breaks throws out items that burst across the screen,
-- drift and fade over LIFE seconds, in screen pixels. Tapping one takes it:
-- an elastic floor, slow motion to spend later, more mass, a gravity core,
-- or a ball material. Each item has a rarity: common, rare or epic. Stronger
-- walls throw more items and make the rare ones likelier.
local growth = require("main.growth")
local fracture = require("main.fracture")

local M = {}

M.RADIUS = 18      -- pixels around an item that a tap takes it
M.DRAG = 2.2       -- share of an item's speed lost per second
M.FALL = -60       -- pixels per second squared an item sinks
M.SLOW_SECONDS = 5.25 -- seconds of slow motion a SLOW-MO item stores
M.LIFE = 5          -- seconds an item lasts before it fades away
M.CORE_GAIN = 2     -- factor a STRONGER GRAVITY item multiplies gravity's strength by

-- What an item can be: weight is how often it drops, from = the walls that
-- can drop it (nil for any wall); fantasy = true lets every fantasy tier
-- of fracture.lua drop it too. A material comes only from walls that hold
-- it: iron from steel and titanium, tungsten from titanium, obsidian and
-- the fantasy tiers, diamond from diamond and the fantasy tiers.
M.KINDS = {
	{ kind = "elastic", label = "ELASTIC FLOOR", weight = 0.4, rarity = "rare", one_at_a_time = true },
	{ kind = "slow", label = "SLOW-MO", weight = 3, rarity = "common" },
	{ kind = "gravity", label = "STRONGER GRAVITY", weight = 1.2, rarity = "rare" },
	{ kind = "ball", ball = "iron", label = "IRON BALL", weight = 3, rarity = "common",
		from = { steel = true, titanium = true, crate = true } },
	{ kind = "ball", ball = "tungsten", label = "TUNGSTEN BALL", weight = 2, rarity = "rare",
		from = { titanium = true, obsidian = true, crate = true }, fantasy = true },
	{ kind = "ball", ball = "diamond", label = "DIAMOND BALL", weight = 1, rarity = "epic",
		from = { diamond = true, crate = true }, fantasy = true },
}

-- Share of wall breaks that drop anything at all. A crate always drops.
M.DROP_CHANCE = 0.25

-- Most items on screen at once: a break while this many are flying drops none.
M.MAX_LIVE = 2

-- A crate's drop makes rare and epic items this many times likelier.
M.CRATE_BOOST = { common = 1, rare = 3, epic = 2 }

local function weight(k, wall)
	if k.from and not k.from[wall] then
		local mat = fracture.MATERIALS[wall]
		if not (k.fantasy and mat and mat.fantasy) then return 0 end
	end
	if wall == "crate" then return k.weight * M.CRATE_BOOST[k.rarity] end
	return k.weight
end

function M.new(random)
	return { list = {}, random = random or math.random }
end

-- How many items a break throws when it throws any: one, or two from a
-- block of four or more walls.
function M.count(walls)
	if walls <= 0 then return 0 end
	return walls >= 4 and 2 or 1
end

-- True when an item of kind `k` is already in the air.
local function flying(p, k)
	for _, it in ipairs(p.list) do
		if it.def == k then return true end
	end
	return false
end

-- How often kind `k` drops from a break of `wall` while the items of `p`
-- are in the air: a one_at_a_time kind never drops beside another of itself.
local function chance(p, k, wall)
	if k.one_at_a_time and flying(p, k) then return 0 end
	return weight(k, wall)
end

-- Picks an item for a break of wall type `wall`.
local function pick(p, wall)
	local total = 0
	for _, k in ipairs(M.KINDS) do total = total + chance(p, k, wall) end
	local r = p.random() * total
	local last
	for _, k in ipairs(M.KINDS) do
		local w = chance(p, k, wall)
		if w > 0 then
			last = k
			r = r - w
			if r <= 0 then return k end
		end
	end
	return last
end

-- Drops the items of a break at screen point (x, y): `walls` walls broken,
-- the strongest of type `wall`. Returns how many.
function M.drop(p, x, y, walls, wall)
	if wall ~= "crate" and p.random() >= M.DROP_CHANCE then return 0 end
	local n = math.min(M.count(walls), M.MAX_LIVE - #p.list)
	if n <= 0 then return 0 end
	for k = 1, n do
		local item = pick(p, wall)
		local a = math.pi * (k - 0.5) / n + math.pi / 2 * (p.random() - 0.5) * 0.4
		local side = k % 2 == 0 and 1 or -1
		local speed = 260 + 120 * p.random()
		p.list[#p.list + 1] = {
			def = item, x = x, y = y,
			vx = side * (math.abs(math.cos(a)) * speed + 160), vy = math.sin(a) * speed * 0.6,
			age = 0,
		}
	end
	return n
end

-- Moves items by dt seconds: they burst out, slow, and drift down.
function M.update(p, dt)
	if not (dt > 0) then return end
	local keep = math.max(0, 1 - M.DRAG * dt)
	local kept = {}
	for _, it in ipairs(p.list) do
		it.age = it.age + dt
		it.vx, it.vy = it.vx * keep, it.vy * keep + M.FALL * dt
		it.x, it.y = it.x + it.vx * dt, it.y + it.vy * dt
		if it.age < M.LIFE and it.y > -40 then kept[#kept + 1] = it end
	end
	p.list = kept
end

-- Moves every item dy pixels up the screen, staying with the world.
function M.shift(p, dy)
	if not (dy == dy) or dy == 0 then return end
	for _, it in ipairs(p.list) do it.y = it.y + dy end
end

-- The item under screen point (x, y), taken out of the list, or nil.
function M.take(p, x, y)
	local best, best_d
	for i, it in ipairs(p.list) do
		local d = (it.x - x) ^ 2 + (it.y - y) ^ 2
		if d <= M.RADIUS ^ 2 and (not best_d or d < best_d) then best, best_d = i, d end
	end
	if not best then return nil end
	return table.remove(p.list, best)
end

-- Drops every item left.
function M.clear(p)
	p.list = {}
end

-- What taking an item would make of the ball, as its label shows it, and
-- whether taking it is a warning. The ball's own material says the level it
-- would reach ("DIAMOND BALL LV 2"). A material that would turn a rubber
-- ball reads as its ball ("IRON BALL"). A material that would replace the
-- ball's own says so ("IRON BALL: replaces yours") and is a warning: the
-- ball's material and level would be lost.
function M.preview(state, def)
	if def.kind ~= "ball" then return def.label, false end
	local b = state.ball
	local stacks = b.stacks or 1
	local name = b.name:upper()
	if def.ball == b.name then
		if stacks >= growth.MAX_STACKS then return name .. " BALL MAX", false end
		return name .. " BALL LV " .. (stacks + 1), false
	end
	if b.name == "rubber" then return def.label, false end
	return def.label .. ": replaces yours", true
end

-- Gives the ball what an item holds.
function M.apply(state, item, player)
	local d = item.def
	if d.kind == "slow" then
		if player then player.slow_store = (player.slow_store or 0) + M.SLOW_SECONDS end
		return
	end
	if d.kind == "elastic" then
		growth.add_spring(state, 2)
	elseif d.kind == "gravity" then
		-- Doubles gravity from no less than its base, so it never ends below it.
		state.gravity = math.max(state.gravity, state.base_gravity or state.gravity) * M.CORE_GAIN
	elseif d.kind == "ball" then
		return growth.become(state, d.ball)
	end
end

return M
