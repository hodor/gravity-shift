-- The player's best results, kept across plays: the highest level reached
-- above the floor, the deepest reached below it, the best score of each
-- level and the longest chain. save and load turn a record into a plain
-- table for sys.save and back; load turns anything unreadable into a fresh
-- record.
local M = {}

-- A record with nothing reached past level 1.
function M.new()
	return { highest = 1, deepest = 0, best_chain = 0, scores = {} }
end

-- Notes that level n was reached; true when it is a new highest or deepest.
function M.reach(r, n)
	if n > r.highest then r.highest = n return true end
	if n < r.deepest then r.deepest = n return true end
	return false
end

-- Notes a chain of n lines; true when it is a new best chain.
function M.chain(r, n)
	if n > r.best_chain then r.best_chain = n return true end
	return false
end

-- The best score of level n, 0 when it was never finished.
function M.best_score(r, n)
	return r.scores[tostring(n)] or 0
end

-- Notes level n finished with `score` and a best chain of `chain` lines;
-- true when the score is a new best for that level.
function M.finish(r, n, score, chain)
	M.chain(r, chain or 0)
	if score > M.best_score(r, n) then
		r.scores[tostring(n)] = score
		return true
	end
	return false
end

-- A plain table of the record, for sys.save.
function M.save(r)
	local scores = {}
	for k, v in pairs(r.scores) do scores[k] = v end
	return { highest = r.highest, deepest = r.deepest, best_chain = r.best_chain, scores = scores }
end

local function number(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

-- The record a saved table holds; what is missing or unreadable in it is
-- left fresh.
function M.load(data)
	local r = M.new()
	if type(data) ~= "table" then return r end
	if number(data.highest) and data.highest >= 1 then r.highest = math.floor(data.highest) end
	if number(data.deepest) and data.deepest <= 0 then r.deepest = math.ceil(data.deepest) end
	if number(data.best_chain) and data.best_chain >= 0 then r.best_chain = math.floor(data.best_chain) end
	if type(data.scores) == "table" then
		for k, v in pairs(data.scores) do
			if tonumber(k) and number(v) and v > 0 then r.scores[tostring(math.floor(tonumber(k)))] = v end
		end
	end
	return r
end

return M
