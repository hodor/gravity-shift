-- The ball's material and stacks, kept for the whole play session: across
-- tunnels, levels, restarts and going back to level 1. A new launch of the
-- game starts with the plain rubber ball.
--
-- A snapshot is {ball = material name, stacks = count}, or nil for a plain
-- rubber ball. apply gives a ball that material and those stacks, built the
-- same way picking the items would build it.
local growth = require("main.growth")

local M = {}

-- The snapshot of state's ball, or nil for rubber.
function M.snapshot(state)
	local b = state.ball
	if not b or b.name == "rubber" then return nil end
	return { ball = b.name, stacks = b.stacks or 1 }
end

-- Whether two snapshots hold the same material and stacks.
function M.same(a, b)
	if a == nil or b == nil then return a == b end
	return a.ball == b.ball and a.stacks == b.stacks
end

-- Gives state's ball the snapshot's material and stacks. A snapshot that is
-- missing, names no ball material or has no usable stack count changes
-- nothing; stacks are held to 1..MAX_STACKS.
function M.apply(state, snap)
	if type(snap) ~= "table" or type(snap.ball) ~= "string" or not growth.BALLS[snap.ball] then return end
	if snap.ball == "rubber" then return end
	local stacks = tonumber(snap.stacks)
	if not stacks or stacks ~= stacks then return end
	stacks = math.max(1, math.min(growth.MAX_STACKS, math.floor(stacks)))
	local b = state.ball
	if b and b.name == snap.ball and (b.stacks or 1) == stacks then return end
	-- Start from a plain ball, so the stacks count up from one.
	if b and b.name == snap.ball then growth.become(state, "rubber") end
	growth.become(state, snap.ball)
	if state.ball.name ~= snap.ball then return end
	while (state.ball.stacks or 1) < stacks do
		if not growth.become(state, snap.ball) then break end
	end
end

return M
