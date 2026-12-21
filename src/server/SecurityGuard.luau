--!strict
-- src/server/SecurityGuard.luau
-- Chống Exploit, NaN/Inf, giới hạn tốc độ trượt (Sliding Window) và dọn bộ nhớ theo UserId

local SecurityGuard = {}

local lastEventAt: { [string]: number } = {}
local windowLog: { [string]: { number } } = {}

function SecurityGuard.isFiniteNumber(val: unknown): boolean
	if type(val) ~= "number" then
		return false
	end
	local num = val :: number
	return num == num and math.abs(num) ~= math.huge
end

function SecurityGuard.isInteger(value: unknown): boolean
	return type(value) == "number" and SecurityGuard.isFiniteNumber(value)
		and value >= 0 and value <= 9007199254740991 and value % 1 == 0
end

function SecurityGuard.isSafeShortString(val: unknown, maxLen: number): boolean
	if type(val) ~= "string" then
		return false
	end
	local txt = val :: string
	return #txt > 0 and #txt <= math.min(32, maxLen) and string.match(txt, "^[%w_]+$") ~= nil
end

function SecurityGuard.isRelicId(value: unknown): boolean
	return SecurityGuard.isSafeShortString(value, 32) and string.match(value :: string, "^rel_%d+$") ~= nil
end

local function admit(key: string, now: number, minCooldownSec: number, maxPerSec: number): boolean

	local prev = lastEventAt[key]
	if prev and (now - prev) < minCooldownSec then
		return false
	end

	local log = windowLog[key]
	if not log then
		log = {}
		windowLog[key] = log
	end

	local writePtr = 1
	for readPtr = 1, #log do
		if (now - log[readPtr]) < 1.0 then
			log[writePtr] = log[readPtr]
			writePtr += 1
		end
	end
	for clearPtr = #log, writePtr, -1 do
		table.remove(log, clearPtr)
	end

	if #log >= maxPerSec then
		return false
	end

	table.insert(log, now)
	lastEventAt[key] = now
	return true
end

function SecurityGuard.checkRateLimit(player: Player, channel: string, minCooldownSec: number, maxPerSec: number): boolean
	local prefix = tostring(player.UserId) .. ":"
	local now = os.clock()
	-- Giới hạn cả khi đổi liên tục giữa các kênh trong cùng cửa sổ một giây.
	return admit(prefix .. channel, now, minCooldownSec, maxPerSec) and admit(prefix .. "*", now, 0, 12)
end

function SecurityGuard.isValidVaultIndex(raw: unknown): boolean
	return raw == 1 or raw == 2 or raw == 3
end

function SecurityGuard.isValidBidStep(raw: unknown): boolean
	if not SecurityGuard.isFiniteNumber(raw) then
		return false
	end
	local step = raw :: number
	return step == 25 or step == 100 or step == 250
end

function SecurityGuard.cleanupPlayer(userId: number)
	local prefix = tostring(userId) .. ":"
	for k in pairs(lastEventAt) do
		if string.sub(k, 1, #prefix) == prefix then
			lastEventAt[k] = nil
		end
	end
	for k in pairs(windowLog) do
		if string.sub(k, 1, #prefix) == prefix then
			windowLog[k] = nil
		end
	end
end

return SecurityGuard
