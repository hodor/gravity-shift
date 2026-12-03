-- The ball's entry into a new tunnel or level, as a timeline in real seconds.
--
-- 1. Hold (HOLD s): the camera rests on the new tunnel's floor while the
--    ball, still below it, comes closer: the screen rumbles harder and
--    harder. The ball does not move yet.
-- 2. Burst: the ball explodes up through the floor and the run goes on.
--    The camera stays on the floor for RISE s while the floor's pieces fly.
-- 3. Drop (DROP s): a new floor falls from above the screen into place and
--    lands with a thud.
-- 4. Release (RELEASE s): the camera swings from the floor to the ball.
local M = {}

M.HOLD = 0.7
M.RISE = 0.45
M.DROP = 0.35
M.RELEASE = 0.5
M.DROP_FROM = 700 -- pixels above its place the new floor starts falling

function M.new()
	return { t = 0, burst = false, landed = false }
end

local function total()
	return M.HOLD + M.RISE + M.DROP + M.RELEASE
end

-- Advances by dt real seconds. Returns events: burst (the ball breaks
-- through the floor now), landed (the new floor lands now), done (the
-- entry is over).
function M.update(e, dt)
	local events = {}
	if not (dt > 0) then return events end
	e.t = e.t + dt
	if not e.burst and e.t >= M.HOLD then
		e.burst = true
		events.burst = true
	end
	if not e.landed and e.t >= M.HOLD + M.RISE + M.DROP then
		e.landed = true
		events.landed = true
	end
	if e.t >= total() then events.done = true end
	return events
end

-- True while the ball waits under the floor.
function M.holding(e)
	return e.t < M.HOLD
end

-- How hard the screen rumbles, 0 to 1, rising through the hold.
function M.rumble(e)
	if e.t >= M.HOLD then return 0 end
	return (e.t / M.HOLD) ^ 2
end

-- How far the camera has swung from the floor to the ball, 0 to 1.
function M.camera_blend(e)
	local start = M.HOLD + M.RISE + M.DROP
	if e.t <= start then return 0 end
	local k = math.min(1, (e.t - start) / M.RELEASE)
	return 1 - (1 - k) ^ 3
end

-- The floor while the entry runs: "whole" before the burst, "gone" while
-- its pieces fly, "falling" with how many pixels above its place it still
-- is, then "placed".
function M.floor(e)
	if e.t < M.HOLD then return "whole", 0 end
	local start = M.HOLD + M.RISE
	if e.t < start then return "gone", 0 end
	if e.t < start + M.DROP then
		local k = (e.t - start) / M.DROP
		return "falling", M.DROP_FROM * (1 - k * k)
	end
	return "placed", 0
end

return M
