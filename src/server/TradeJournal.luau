--!strict
-- Hai profile dùng chung một quyết định bất biến. Khi chưa có quyết định,
-- người đầu tiên khôi phục giao dịch sẽ hủy cả hai phía.
local okHttp, HttpServiceRaw = pcall(function()
	return game:GetService("HttpService")
end)
local TradeJournal = {}
local fallbackSeq = 0

local function generateTradeId(): string
	if okHttp and HttpServiceRaw then
		return (HttpServiceRaw :: HttpService):GenerateGUID(false)
	end
	fallbackSeq += 1
	return string.format("trade_v5_%d_%d_%d", os.time(), math.random(100000, 999999), fallbackSeq)
end

type Retry = (() -> unknown) -> (boolean, unknown)
export type Side = {
	key: string,
	version: string?,
	before: unknown,
	after: unknown,
}

local function transactionId(raw: unknown): string?
	if type(raw) ~= "table" then
		return nil
	end
	local id = (raw :: { [string]: unknown }).tradeId
	return if type(id) == "string" then id else nil
end

local function decide(store: DataStore, id: string, canCommit: () -> boolean, retry: Retry): string?
	local ok, decision = retry(function()
		return store:UpdateAsync("trade_" .. id, function(old: unknown)
			if old ~= nil then
				return old
			end
			return if canCommit() then "commit" else "abort"
		end)
	end)
	if ok and (decision == "commit" or decision == "abort") then
		return decision
	end
	return nil
end

local function finish(store: DataStore, key: string, id: string, decision: string, retry: Retry): unknown
	local ok, saved = retry(function()
		return store:UpdateAsync(key, function(old: unknown)
			if transactionId(old) ~= id then
				return nil
			end
			local staged = old :: { [string]: unknown }
			return if decision == "commit" then staged.after else staged.before
		end)
	end)
	return if ok then saved else nil
end

function TradeJournal.recover(store: DataStore, key: string, raw: unknown, retry: Retry): unknown
	local id = transactionId(raw)
	if not id then
		return raw
	end
	local decision = decide(store, id, function()
		return false
	end, retry)
	if not decision then
		return nil
	end
	return finish(store, key, id, decision, retry)
end

local function prepare(store: DataStore, side: Side, id: string, retry: Retry): boolean
	local ok, saved = retry(function()
		return store:UpdateAsync(side.key, function(old: unknown)
			if transactionId(old) == id then
				return old
			end
			if old ~= nil then
				if type(old) ~= "table" or transactionId(old) then
					return nil
				end
				local current = old :: { [string]: unknown }
				if current.writeId ~= side.version then
					return nil
				end
			elseif side.version ~= nil then
				return nil
			end
			return { schemaVersion = 5, tradeId = id, before = side.before, after = side.after }
		end)
	end)
	return ok and transactionId(saved) == id
end

function TradeJournal.exchange(store: DataStore, a: Side, b: Side, allowed: () -> boolean, retry: Retry): (string?, unknown, unknown)
	local id = generateTradeId()
	local staged = prepare(store, a, id, retry) and prepare(store, b, id, retry)
	local decision = decide(store, id, function()
		return staged and allowed()
	end, retry)
	if not decision then
		return nil, nil, nil
	end
	local left = finish(store, a.key, id, decision, retry)
	local right = finish(store, b.key, id, decision, retry)
	return decision, left, right
end

return TradeJournal
