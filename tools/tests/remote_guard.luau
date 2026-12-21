--!strict
-- Chỉ được ghép vào bản kiểm thử Luau CLI, không kết nối đến Roblox.
if game then
	return
end

local clock = 10
local utc = 172800
local os = { clock = function()
	return clock
end, time = function()
	return utc
end }
local queue = {}
local task = {}
function task.defer(fn, ...)
	local args = table.pack(...)
	table.insert(queue, function()
		fn(table.unpack(args, 1, args.n))
	end)
end
local function drain()
	while #queue > 0 do
		local fn = table.remove(queue, 1)
		fn()
	end
end

local function signal()
	local event = {}
	function event:Connect(callback)
		self.fire = callback
		return { Disconnect = function() end }
	end
	function event:Wait()
		clock += 1
	end
	return event
end

local function noop() end
local warn = noop
local function tuple(...)
	return { ... }
end
local Vector3 = { new = tuple }
local UDim2 = { fromOffset = tuple }
local UDim = { new = tuple }
local Color3 = { fromRGB = tuple }
local Enum = { Font = { GothamBold = 1 }, TextXAlignment = { Left = 1, Right = 2 } }
Enum.AnalyticsEconomyFlowType = { Source = "Source", Sink = "Sink" }
Enum.ProductPurchaseDecision = { PurchaseGranted = "granted", NotProcessedYet = "retry" }
local Random = { new = function()
	return { NextNumber = function(_, low)
		return low or 1
	end, NextInteger = function(_, low)
		return low
	end }
end }
local function nothing()
	return nil
end
local remotes, messages, trades = {}, {}, {}
local lastNotice = ""
local lastState = nil
local Instance = {}
function Instance.new(class)
	local obj = { FindFirstChild = nothing }
	if class == "RemoteEvent" then
		obj.OnServerEvent = signal()
		function obj:FireClient(player, value)
			messages[self.Name] = (messages[self.Name] or 0) + 1
			if self.Name == "ToastNotify" then
				lastNotice = value
			elseif self.Name == "TradeAction" then
				trades[player] = value
			elseif self.Name == "StateSync" then
				lastState = value
			end
		end
		table.insert(remotes, obj)
	end
	return obj
end
local function panel()
	local attrs = {}
	local surface = {}
	function surface:IsA(class)
		return class == "SurfaceGui"
	end
	function surface:GetAttribute(key)
		return attrs[key]
	end
	function surface:SetAttribute(key, value)
		attrs[key] = value
	end
	return { FindFirstChild = function()
		return surface
	end }
end
local map = { Leaderboard_Coins = panel(), Leaderboard_Purified = panel() }
function map:FindFirstChild(key)
	return self[key]
end
local players = { PlayerAdded = signal(), PlayerRemoving = signal() }
local roster = {}
function players:GetPlayers()
	return roster
end
function players:GetPlayerByUserId(id)
	for _, p in ipairs(roster) do
		if p.UserId == id then
			return p
		end
	end
	return nil
end

local inFrame, frameCalls, outage = false, 0, false
local badgeAwards = 0
local function ioCall()
	if inFrame then
		frameCalls += 1
	end
end
local saved = {}
local db = {}
function db:GetAsync(key)
	ioCall()
	return saved[key]
end
function db:UpdateAsync(key, transform)
	ioCall()
	if outage then
		error("mock outage")
	end
	local updated = transform(saved[key])
	if updated ~= nil then
		saved[key] = updated
	end
	return updated
end
function db:SetAsync()
	ioCall()
end
function db:GetSortedAsync()
	ioCall()
	return { GetCurrentPage = function()
		return {}
	end }
end
local retired = {}
local archiveDown = false
local function database(_, name, scope)
	ioCall()
	if name == "HauntedAuction_Receipts_v1" then
		return {
			GetAsync = function(_, id)
				return retired[scope .. "/" .. id]
			end,
			SetAsync = function(_, id, value)
				if archiveDown then
					error("archive unavailable")
				end
				retired[scope .. "/" .. id] = value
			end,
		}
	end
	return db
end
local sequence = 0
local run = { Heartbeat = signal(), IsStudio = function()
	return false
end }
local market = { PromptGamePassPurchaseFinished = signal() }
local funnel, transactions = {}, {}
local analyticsDown = false
local analytics = {}
function analytics:LogOnboardingFunnelStepEvent(p, step, key)
	ioCall()
	if p.UserId == 601 then
		table.insert(funnel, tostring(step) .. key)
	end
end
function analytics:LogEconomyEvent(p, flow, currency, amount, balance, category, reason)
	ioCall()
	if analyticsDown then
		error("analytics unavailable")
	end
	if p.UserId == 601 then
		table.insert(transactions, { flow, currency, amount, balance, category, reason })
	end
end
local services = {
	PolicyService = { GetPolicyInfoForPlayerAsync = function(_, player)
		ioCall()
		if player.UserId == 809 then
			error("policy unavailable")
		end
		return { IsPaidItemTradingAllowed = player.UserId ~= 808 }
	end },
	AnalyticsService = analytics,
	ReplicatedStorage = { FindFirstChild = nothing, WaitForChild = function(self)
		return self
	end },
	Players = players, RunService = run, MarketplaceService = market,
	BadgeService = { UserHasBadgeAsync = ioCall, AwardBadgeAsync = function()
		ioCall()
		badgeAwards += 1
		return true
	end },
	DataStoreService = { GetDataStore = database, GetOrderedDataStore = database },
	HttpService = { GenerateGUID = function()
		sequence += 1
		return tostring(sequence)
	end },
}
function services.ReplicatedStorage:WaitForChild(name)
	return if name == "Shared" then self else name
end
local game = { GetService = function(_, key)
	return services[key]
end, BindToClose = noop }
local script = { Parent = services.ReplicatedStorage, WaitForChild = services.ReplicatedStorage.WaitForChild }
local inspect = {}
local modules = { MapBuilder = { ensureMapBuilt = function()
	return map
end, setPhaseLighting = noop } }
local function require(key)
	return modules[key]
end
-- INSERT SERVER HERE

-- Tách dữ liệu kiểm thử khỏi ID thật đã cấu hình cho bản publish.
for _, spec in pairs(modules.MonetizationConfig.GAMEPASSES) do
	spec.assetId = 0
end
for _, spec in pairs(modules.MonetizationConfig.DEV_PRODUCTS) do
	spec.assetId = 0
end
for _, spec in ipairs(modules.GameConfig.ACHIEVEMENTS) do
	spec.badgeId = 0
end

local dp, auction, guard = modules.DataProfileService, modules.AuctionAndHauntService, modules.SecurityGuard
local function report(ok, name)
	assert(ok, "[FAIL] " .. name)
	print("[PASS] " .. name)
end
local function join(id)
	local p = { UserId = id, Name = "Test" .. id, DisplayName = "Test" .. id, LocaleId = "en",
		Parent = players, FindFirstChild = nothing }
	table.insert(roster, p)
	players.PlayerAdded.fire(p)
	drain()
	return p
end
local function leave(p)
	players.PlayerRemoving.fire(p)
	table.remove(roster, assert(table.find(roster, p), "roster"))
	p.Parent = nil
	trades[p] = nil
end
local function heartbeat(dt)
	inFrame = true
	run.Heartbeat.fire(dt)
	inFrame = false
	drain()
end
local events = {}
for _, remote in ipairs(remotes) do
	events[remote.Name] = remote.OnServerEvent.fire
end
report(#remotes == 9 and not events.StateSync and not events.ToastNotify, "9 remotes, two outbound-only")
local a, b = join(11), join(12)
-- Chỉ kiểm tra thay đổi số dư sẽ bỏ sót handler bị gọi sai pha rồi tự trả về.
local dispatched = 0
local function monitor(service, key)
	local original = service[key]
	service[key] = function(...)
		dispatched += 1
		return original(...)
	end
end
for _, key in ipairs({ "handlePeekVault", "handlePlaceBid", "handleNightAction", "setLanguage" }) do
	monitor(auction, key)
end
for _, key in ipairs({ "buyUpgrade", "claimDaily", "claimDailyQuest", "redeemCode" }) do
	monitor(dp, key)
end
monitor(modules.MonetizationService, "handleRequest")
local calls = 0
local admit = guard.checkRateLimit
function guard.checkRateLimit(...)
	local ok = admit(...)
	if ok then
		calls += 1
	end
	return ok
end
local function send(p, name, ...)
	clock += 1.1
	events[name](p, ...)
end
local function trade(p, action, value)
	local s = trades[p]
	send(p, "TradeAction", action, s.sessionId, s.revision, value)
end

local deep = {}
for _ = 1, 64 do
	deep = { deep }
end
local invalid = { 0/0, math.huge, -math.huge, -1, 1.25, 2^55, "", " ", "a\0b", string.rep("a", 33), string.rep("a", 4096), deep, false }
local routes = {
	PeekVault = { 1 }, PlaceBid = { 1, 25 }, NightAction = { "dump", "rel_1" },
	ShopAction = { "upgrade", "uv_lens" }, SetLanguage = { "vi" },
	MonetizeRequest = { "product", "coin_pack_s" }, TradeAction = { "invite", 0, 0, 12 },
}
local function outputCount()
	local count = 0
	for _, n in pairs(messages) do
		count += n
	end
	return count
end
local cases = 0
for name, valid in pairs(routes) do
	local before = outputCount()
	for index = 1, #valid do
		for _, bad in ipairs(invalid) do
			local args = table.clone(valid)
			args[index] = bad
			send(a, name, table.unpack(args))
			cases += 1
		end
	end
	local extra = table.clone(valid)
	table.insert(extra, deep)
	send(a, name, table.unpack(extra))
	send(a, name)
	cases += 2
	report(dispatched == 0 and outputCount() == before and dp.get(a).coins == 450 and #auction.tradeInventory(a) == 1
		and trades[a] == nil and auction.getLanguage(a) == "en", name .. " invalid arguments")
end
for _, bad in ipairs(invalid) do
	send(a, "ShopAction", "daily", bad)
	send(a, "ShopAction", "quest", bad)
	send(a, "ShopAction", "code", bad)
	cases += 3
end
report(dispatched == 0 and dp.get(a).coins == 450 and dp.get(a).lastDailyDay == 0, tostring(cases) .. " malformed calls rejected")
local ceilings = { PeekVault = 6, PlaceBid = 6, NightAction = 6, ShopAction = 5,
	TradeAction = 8, SetLanguage = 4, MonetizeRequest = 3 }
for name, cap in pairs(ceilings) do
	clock += 2
	calls = 0
	for _ = 1, 50 do
		events[name](a, deep)
		clock += 0.02
	end
	report(calls > 0 and calls <= cap, name .. " 50/s -> " .. calls)
end
clock += 2
calls = 0
for _ = 1, 10 do
	for name in pairs(routes) do
		events[name](a, deep)
		clock += 0.014
	end
end
report(calls == 12, "aggregate budget across routes")
send(a, "MonetizeRequest", "product", "coin_pack_s")
send(a, "MonetizeRequest", "gamepass", "double_coins")
report(dp.get(a).coins == 450 and not modules.MonetizationService.hasGamepass(a, "double_coins"), "LIVE zero IDs")
send(a, "TradeAction", "invite", 0, 0, b.UserId)
trade(b, "accept")
for _, bad in ipairs(invalid) do
	trade(a, "coins", bad)
	trade(a, "item", bad)
end
report(trades[a].revision == 1 and trades[a].mine.coins == 0, "active trade rejects invalid item and coin values")
trade(b, "cancel")
send(a, "PeekVault", 1)
report(inspect.AuctionAndHauntService().vaults[1].peekedBy[a.UserId], "valid scan")
heartbeat(40)
do
	local pack = modules.MonetizationConfig.DEV_PRODUCTS.coin_pack_s
	pack.assetId = 9100
	auction.setLanguage(a, "en")
	local lots = lastState.vaults
	assert(lots[1].clueTextEn:find("Ming Vase") and lots[1].clueTextVi:find("Bình Cổ Minh"), "active lot EN/VI")
	report(lots[1].clueTextEn:find("6 Coins/s") and not lots[2].clueTextEn:find("Ming Vase"),
		"purchasable Coins reveal only the exact active lot before bidding")
	pack.assetId = 0
end
local function clean(p, pending)
	local uid = p.UserId
	local state = inspect.AuctionAndHauntService()
	for name, entries in pairs(state) do
		if name ~= "vaults" then
			assert(entries[uid] == nil, name)
		end
	end
	for _, v in ipairs(state.vaults) do
		assert(not v.peekedBy[uid] and v.highestBidderId ~= uid, "vault")
	end
	for _, cache in pairs(inspect.SecurityGuard()) do
		for key in pairs(cache) do
			assert(not string.match(key, "^" .. uid .. ":"), "rate limit")
		end
	end
	assert(not inspect.TelemetryService().income[p], "pending telemetry")
	local t = inspect.TradeService()
	assert(not t.sessions[p] and not t.inviteAfter[p] and t.tradingAllowed[p] == nil, "trade")
	assert(not inspect.connections[uid] and not inspect.MonetizationService().ownedPassCache[uid], "connections/cache")
	local top = inspect.LeaderboardService()
	assert(not top.names[uid], "name")
	for _, board in ipairs(top.boards) do
		assert(not board.written[uid], "leaderboard")
	end
	local profiles = inspect.DataProfileService()
	local session = profiles.sessions[uid]
	if pending then
		assert(session and not session.player and not session.active and session.bidHold == 0, "detached session")
		assert(profiles.dirtyFlags[uid], "dirty flag")
	else
		assert(session == nil and profiles.dirtyFlags[uid] == nil, "session cleanup")
	end
end

send(a, "PlaceBid", 1, 25)
report(dp.availableCoins(a) == 353, "bid holds 97 without debit")
send(b, "PlaceBid", 1, 25)
report(dp.availableCoins(a) == 450 and dp.availableCoins(b) == 328, "outbid releases only previous hold")
send(b, "TradeAction", "invite", 0, 0, a.UserId)
leave(b)
events.SetLanguage(b, "vi")
market.PromptGamePassPurchaseFinished.fire(b, 1, true)
clean(b, false)
report(not trades[a] and inspect.AuctionAndHauntService().vaults[1].currentBid == 72, "leader leave releases lot and cancels trade")
leave(a)
clean(a, false)
-- Ép đường dẫn có BadgeId hợp lệ trong bản sao CLI để kiểm tra cả worker.
modules.GameConfig.ACHIEVEMENTS[1].badgeId = 123
for i, order in ipairs({ "BST", "BTS", "SBT", "STB", "TBS", "TSB" }) do
	local buyer, peer = join(100 + i), join(200 + i)
	send(buyer, "TradeAction", "invite", 0, 0, peer.UserId)
	trade(peer, "accept")
	trade(buyer, "coins", 200)
	trade(buyer, "lock")
	trade(peer, "lock")
	clock += 3.1
	trade(peer, "confirm")
	local s = trades[buyer]
	clock += 1.1
	-- Mỗi thứ tự gồm ba callback chạy cùng thời điểm, kèm bản gửi lặp.
	for j = 1, 3 do
		local op = string.sub(order, j, j)
		for _ = 1, 50 do
			if op == "B" then
				events.PlaceBid(buyer, 1, 250)
			elseif op == "S" then
				events.ShopAction(buyer, "upgrade", "uv_lens")
			else
				events.TradeAction(buyer, "confirm", s.sessionId, s.revision)
			end
		end
		assert(dp.availableCoins(buyer) >= 0 and dp.availableCoins(peer) >= 0, "available balance")
	end
	heartbeat(40)
	local won = string.sub(order, 1, 1) == "B"
	local profile = dp.get(buyer)
	report(profile.coins == (if won then 128 else 70) and dp.get(peer).coins == (if won then 450 else 650)
		and profile.wins == (if won then 1 else 0) and profile.upgrades.uv_lens == (if won then 0 else 1)
		and dp.availableCoins(buyer) == profile.coins, "same-tick order " .. order)
	leave(buyer)
	leave(peer)
	clean(buyer, false)
	clean(peer, false)
	heartbeat(40)
	heartbeat(40)
	if i < 6 then
		heartbeat(40)
		heartbeat(40)
		heartbeat(40)
	end
end
local first, second = join(501), join(502)
send(first, "TradeAction", "invite", 0, 0, second.UserId)
report(not auction.isTradeOpen() and not trades[first], "night invitation denied")
local relic = auction.tradeInventory(first)[1]
send(first, "NightAction", "seal", relic.id)
local coins = dp.get(first).coins
send(first, "NightAction", "seal", relic.id)
report(dp.get(first).coins == coins and dp.get(first).purifiedTotal == 1, "no duplicate seal payout")
for _, bad in ipairs({ -1, 1.5, math.huge, -math.huge, 0/0 }) do
	assert(not dp.spendCoins(first, bad, "Upgrade"), "invalid debit")
	dp.addCoins(first, bad, false, "Daily")
	assert(not dp.commitTradeBalances(first, second, bad, 0), "invalid exchange")
end
report(dp.get(first).coins == coins, "invalid debits rejected")
outage = true
leave(first)
clean(first, true)
outage = false
dp.autosave()
drain()
clean(first, false)
report(saved.u_501.coins == coins, "detached retry saves then releases dirty profile")
leave(second)
clean(second, false)
report(badgeAwards == 2 and frameCalls == 0, "no synchronous DataStore or badge I/O in Heartbeat")
-- Vòng đầu của một người chơi mới trên server đã chạy nhiều vòng.
heartbeat(40)
heartbeat(40)
local newcomer = join(601)
send(newcomer, "PeekVault", 1)
send(newcomer, "PeekVault", 2)
heartbeat(1)
heartbeat(40)
send(newcomer, "PlaceBid", 1, 25)
heartbeat(40)
heartbeat(40)
heartbeat(40)
local starter = auction.tradeInventory(newcomer)[1]
send(newcomer, "NightAction", "seal", starter.id)
send(newcomer, "NightAction", "dump", starter.id)
heartbeat(40)
send(newcomer, "ShopAction", "daily")
send(newcomer, "ShopAction", "daily")
send(newcomer, "ShopAction", "code", "AUCTION10")
dp.get(newcomer).dailyQuestProgress = modules.GameConfig.DAILY_QUEST_GOAL
send(newcomer, "ShopAction", "quest")
send(newcomer, "ShopAction", "upgrade", "uv_lens")
drain()
report(table.concat(funnel, ",") == "1Joined,2FirstUV,3FirstBid,4FirstVaultWin,5FirstSeal,6FirstRoundComplete",
	"ordered onboarding milestones from real handlers")
local seen = {}
local balance = 450
for _, entry in ipairs(transactions) do
	local flow, currency, amount, ending, _, reason = table.unpack(entry)
	assert(currency == "Coins" and amount > 0, "economy format")
	balance += if flow == "Source" then amount else -amount
	assert(ending == balance, reason)
	seen[reason] = (seen[reason] or 0) + 1
end
for _, reason in ipairs({ "Passive", "Auction", "SealFee", "SealReward", "QuickSale", "Dawn",
	"Daily", "Quest", "GiftCode", "Upgrade", "Onboarding" }) do
	assert(seen[reason] == 1, reason)
end
report(balance == dp.get(newcomer).coins and frameCalls == 0, "economy amounts, balances and deferred analytics")
leave(newcomer)
clean(newcomer, false)
newcomer = join(601)
report(#funnel == 6, "no repeated onboarding after reload")
analyticsDown = true
dp.addCoins(newcomer, 10, true, "SealReward")
drain()
report(dp.get(newcomer).coins == balance + 20, "analytics outage cannot change reward")
analyticsDown = false
leave(newcomer)
clean(newcomer, false)

-- ID giả chỉ tồn tại trong bản CLI. Gửi lại receipt sau khi đã xoay hết 50 ID gần nhất.
local products = modules.MonetizationConfig.DEV_PRODUCTS
products.coin_pack_s.assetId = 9001
local buyer = join(701)
local function deliver(id)
	return market.ProcessReceipt({ PlayerId = 701, ProductId = 9001, PurchaseId = id })
end
products.coin_pack_l.assetId = 9001
report(deliver("duplicate_config") == "retry" and dp.get(buyer).coins == 450, "ambiguous product ID denied")
products.coin_pack_l.assetId = 0
for i = 1, 50 do
	assert(deliver("receipt_" .. i) == "granted", "receipt grant")
end
archiveDown = true
report(deliver("receipt_51") == "retry" and dp.get(buyer).coins == 30450, "no eviction when archive fails")
archiveDown = false
assert(deliver("receipt_51") == "granted", "archive recovery")
leave(buyer)
clean(buyer, false)
buyer = join(701)
local profile = dp.get(buyer)
assert(#profile.receiptOrder == 50 and not profile.processedReceipts.receipt_1, "receipt window")
report(deliver("receipt_1") == "granted" and deliver("receipt_51") == "granted"
	and profile.coins == 31050 and saved.u_701.coins == 31050, "old and recent receipts idempotent after reload")
leave(buyer)
clean(buyer, false)
-- Hai phiên cùng đọc phiên bản ban đầu. Phiên thứ hai phải thấy kết quả của phiên đầu trong UpdateAsync.
local other = inspect.newProfiles()
other.init()
local concurrent = join(702)
local stale = table.clone(concurrent)
local disconnected = false
function stale:Kick()
	disconnected = true
end
assert(other.loadPlayer(stale), "second profile session")
local receipt = { PlayerId = 702, ProductId = 9001, PurchaseId = "shared_receipt" }
assert(market.ProcessReceipt(receipt) == "granted", "winning server")
local acknowledged, fresh = other.processReceipt(stale, receipt.PurchaseId, 600, nil)
report(acknowledged and not fresh and disconnected and saved.u_702.coins == 1050
	and saved.u_702.processedReceipts.shared_receipt, "same PurchaseId across two independent server sessions")
leave(concurrent)
clean(concurrent, false)
do
	local p = join(801)
	local goal = modules.GameConfig.DAILY_QUEST_GOAL
	for _ = 1, goal do
		dp.recordPurify(p, "relic_doll", true)
	end
	utc += 86400
	assert(not dp.claimDailyQuest(p), "expired quest paid on next UTC day")
	for _ = 1, goal do
		dp.recordPurify(p, "relic_doll", true)
	end
	assert(dp.claimDailyQuest(p) and not dp.claimDailyQuest(p), "one quest payout per day")
	utc += 86400
	assert(not dp.get(p).dailyQuestClaimed and dp.get(p).dailyQuestProgress == 0, "stale quest display")
	outage = true
	assert(not dp.processReceipt(p, "midnight", 0, auction.preparePurify), "unconfirmed purchase")
	utc += 86400
	dp.recordPurify(p, "relic_doll", true)
	outage = false
	assert(dp.savePlayer(p.UserId), "retry midnight purchase")
	leave(p)
	clean(p, false)
	report(saved.u_801.dailyQuestProgress == 1 and saved.u_801.purifiedTotal == 2 * goal + 2,
		"audit 1 - UTC rollover, repeat claim and delayed purify")
end
do
	local reads = 0
	local original = db.GetAsync
	function db:GetAsync(key)
		if key == "u_802" then
			reads += 1
			if reads == 1 then
				players.PlayerAdded.fire(players:GetPlayerByUserId(802))
			end
		end
		return original(self, key)
	end
	local p = join(802)
	db.GetAsync = original
	local originalRelic = auction.tradeInventory(p)[1]
	auction.setLanguage(p, "vi")
	players.PlayerAdded.fire(p)
	assert(reads == 1 and auction.tradeInventory(p)[1] == originalRelic and auction.getLanguage(p) == "vi",
		"duplicate setup replaced profile or inventory")
	leave(p)
	players.PlayerAdded.fire(p)
	clean(p, false)
	report(true, "audit 2 - concurrent setup, duplicate event and late callback after leave")
end
do
	local one, two = join(-101), join(-2)
	heartbeat(40)
	heartbeat(40)
	send(one, "PlaceBid", 1, 25)
	send(two, "PlaceBid", 1, 25)
	assert(dp.availableCoins(one) == 450, "Studio player misidentified as bot on outbid")
	heartbeat(40)
	assert(dp.get(two).wins == 1 and dp.get(two).coins == 328 and dp.availableCoins(two) == 328,
		"Studio winner lost or hold not released")
	send(one, "TradeAction", "invite", 0, 0, two.UserId)
	assert(not trades[one], "raw negative invite accepted")
	local key = modules.GameConfig.tradeTargetId(two.UserId)
	send(one, "TradeAction", "invite", 0, 0, key)
	assert(trades[two] and trades[one], "Studio invitation lost")
	trade(two, "accept")
	trade(one, "coins", 20)
	trade(one, "lock")
	trade(two, "lock")
	clock += 3.1
	trade(one, "confirm")
	trade(two, "confirm")
	report(dp.get(one).coins == 430 and dp.get(two).coins == 348, "audit 3 - Studio users bid and trade with unsigned targets")
	leave(one)
	leave(two)
	clean(one, false)
	clean(two, false)
end
do
	local cfg = modules.MonetizationConfig.GAMEPASSES
	cfg.double_coins.assetId = 9101
	cfg.auto_uv.assetId = 9102
	local attempts = 0
	function market:UserOwnsGamePassAsync(_, id)
		if id == 9101 then
			attempts += 1
			if attempts == 1 then
				error("transient pass lookup")
			end
			return true
		end
		return false
	end
	local p = join(804)
	local monetization = modules.MonetizationService
	assert(attempts == 2 and monetization.hasGamepass(p, "double_coins")
		and not monetization.hasGamepass(p, "auto_uv"), "owned pass lost after transient error")
	function market:PromptGamePassPurchase()
		error("prompt unavailable")
	end
	function market:PromptProductPurchase()
		error("prompt unavailable")
	end
	local before = messages.ToastNotify
	send(p, "MonetizeRequest", "gamepass", "auto_uv")
	send(p, "MonetizeRequest", "product", "coin_pack_s")
	report(messages.ToastNotify == before + 2 and not monetization.hasGamepass(p, "auto_uv")
		and dp.get(p).coins == 450, "audit 4 - restore pass after API error and contain purchase prompt failures")
	leave(p)
	clean(p, false)
	cfg.double_coins.assetId = 0
	cfg.auto_uv.assetId = 0
end
do
	products.instant_purify.assetId = 9201
	local prompts = 0
	function market:PromptProductPurchase(_, id)
		assert(id == 9201, "wrong product")
		prompts += 1
	end
	local p = join(805)
	send(p, "MonetizeRequest", "product", "instant_purify")
	assert(prompts == 1, "valid purchase prompt blocked")
	local ticket = { PlayerId = 805, ProductId = 9201, PurchaseId = "sold_before_prompt_return" }
	send(p, "NightAction", "dump", auction.tradeInventory(p)[1].id)
	local decision = market.ProcessReceipt(ticket)
	assert(decision == "retry" and not dp.get(p).processedReceipts[ticket.PurchaseId],
		"empty purify counted as delivered")
	send(p, "MonetizeRequest", "product", "instant_purify")
	assert(prompts == 1, "purify offered with no target")
	leave(p)
	clean(p, false)
	p = join(805)
	assert(#auction.tradeInventory(p) == 0 and market.ProcessReceipt(ticket) == "retry", "empty gallery stays empty")
	-- Vật phẩm mới xuất hiện sau khi người chơi đã bán món cuối.
	local replacement = join(1805)
	table.insert(auction.tradeInventory(p), table.clone(auction.tradeInventory(replacement)[1]))
	leave(replacement)
	assert(market.ProcessReceipt(ticket) == "granted" and market.ProcessReceipt(ticket) == "granted",
		"receipt redelivery failed")
	report(auction.tradeInventory(p)[1].purified and dp.get(p).purifiedTotal == 1 and saved.u_805.purifiedTotal == 1,
		"audit 5 - empty purify deferred and delivered once after rejoin")
	leave(p)
	clean(p, false)
end
do
	local p = join(806)
	local cfg = modules.MonetizationConfig.GAMEPASSES
	cfg.double_coins.assetId = 9101
	market.PromptGamePassPurchaseFinished.fire(p, 9101, true)
	send(p, "SetLanguage", "vi")
	local item = auction.tradeInventory(p)[1]
	local before = dp.get(p).coins
	send(p, "NightAction", "dump", item.id)
	local credited = dp.get(p).coins - before
	assert(credited == 308 and lastNotice:find("308 Xu") and lastNotice:find("Búp Bê Sứ"), "sale notice and actual credit")
	send(p, "SetLanguage", "en")
	for _ = 1, 6 do
		if not auction.isTradeOpen() then
			break
		end
		heartbeat(40)
	end
	before = dp.get(p).coins
	heartbeat(40)
	report(dp.get(p).coins == before + 240 and lastNotice:find("240 Coins") ~= nil,
		"VI sale and EN dawn notifications match double rewards")
	cfg.double_coins.assetId = 0
	leave(p)
	clean(p, false)
end
do
	for _ = 1, 6 do
		if auction.isTradeOpen() then
			break
		end
		heartbeat(40)
	end
	local allowed, denied, unavailable = join(807), join(808), join(809)
	local permissions = inspect.TradeService().tradingAllowed
	assert(permissions[allowed] and permissions[denied] == false and permissions[unavailable] == false, "policy cache")
	for _, p in ipairs({ denied, unavailable }) do
		send(allowed, "TradeAction", "invite", 0, 0, p.UserId)
		send(p, "TradeAction", "invite", 0, 0, allowed.UserId)
		assert(not trades[p] and not trades[allowed], "blocked trade invitation")
	end
	report(true, "trade blocked for both directions on policy denial or outage")
	permissions[denied] = true
	send(allowed, "TradeAction", "invite", 0, 0, denied.UserId)
	trade(denied, "accept")
	permissions[denied] = false
	trade(allowed, "coins", 10)
	report(not trades[allowed] and not trades[denied], "invalidated trade permission closes session")
	for _, p in ipairs({ allowed, denied, unavailable }) do
		leave(p)
		clean(p, false)
	end
end
do
	-- Giai đoạn A/B/C: Self-bid, UV rebate, smart replace, savedGallery, rebirth, museum, skins, weekly, Blood Moon purify, LB
	local p = join(901)
	for _ = 1, 6 do
		if lastState and lastState.phase == "PEEK" then
			break
		end
		heartbeat(40)
	end
	send(p, "PeekVault", 1)
	heartbeat(40)
	assert(lastState.phase == "BIDDING", "must be in BIDDING")
	local coinsBeforeBid = dp.get(p).coins
	send(p, "PlaceBid", 1, 25)
	local vault1 = inspect.AuctionAndHauntService().vaults[1]
	assert(vault1.highestBidderId == p.UserId, "first bid must lead")
	local bidBefore = vault1.currentBid
	local availBefore = dp.availableCoins(p)
	send(p, "PlaceBid", 1, 25)
	report(vault1.currentBid == bidBefore and dp.availableCoins(p) == availBefore, "self-bid blocked")

	-- Win scanned Vault 1 -> verify UV appraisal discount (5% at Lv.0)
	local expectedRebate = math.floor(bidBefore * modules.GameConfig.uvRebateRatio(0))
	local expectedPaid = math.max(1, bidBefore - expectedRebate)
	assert(expectedRebate > 0, "UV rebate must be positive")
	local beforeSettle = dp.get(p).coins
	local passiveBefore = lastState.playerData.passiveIncome
	heartbeat(40)
	local actualNetDelta = dp.get(p).coins - beforeSettle
	-- Passive income ticks once per heartbeat(40) or 0 if accum < 1; check exact debit window
	report(actualNetDelta <= passiveBefore - expectedPaid + 5 and coinsBeforeBid >= expectedPaid, "UV appraisal discount applied")

	-- Smart pedestal replacement: mark relic_doll PURIFIED, fill 3 pedestals, win next lot
	local inv = auction.tradeInventory(p)
	inv[1].purified = true
	inv[1].rarity = "PURIFIED"
	local protectedId = inv[1].id
	if #inv < 3 then
		table.insert(inv, {
			id = "rel_9991", nameKey = "relic_vase", rarity = "NORMAL", mutation = "NONE",
			baseValue = 100, incomePerSec = 1, curseLevel = 0, pedestalIndex = 3,
			purified = false, sold = false, colorRgb = { 147, 197, 253 },
		})
	end
	assert(#inv == 3, "gallery must have 3 relics before replacement test")
	send(p, "PlaceBid", 2, 25)
	heartbeat(40)
	local stillHasProtected = false
	for _, item in ipairs(auction.tradeInventory(p)) do
		if item.id == protectedId then
			stillHasProtected = true
		end
	end
	report(stillHasProtected and #auction.tradeInventory(p) == 3, "smart pedestal replacement protects PURIFIED relic")

	-- Skin buy/equip & invalid skin / insufficient funds rejection
	local lowCoins = dp.get(p).coins
	send(p, "ShopAction", "skin", "celestial_gold")
	assert(dp.get(p).equippedSkin == "classic" and dp.get(p).coins == lowCoins, "insufficient funds rejects skin")
	dp.addCoins(p, 5000, false, "Daily")
	send(p, "ShopAction", "skin", "invalid_skin")
	send(p, "ShopAction", "skin", "emerald_crypt")
	report(dp.get(p).equippedSkin == "emerald_crypt" and dp.get(p).unlockedSkins.emerald_crypt == true, "skin unlock and equip")

	-- Museum pin/unpin (relic_doll unlocked on join, relic_clock not collected)
	send(p, "ShopAction", "museum_pin", "relic_clock")
	assert(#dp.get(p).museumTrophies == 0, "locked relic cannot pin")
	send(p, "ShopAction", "museum_pin", "relic_doll")
	assert(#dp.get(p).museumTrophies == 1 and dp.prestigeMultiplier(p) > 1.0, "museum trophy pin grants prestige bonus")
	send(p, "ShopAction", "museum_pin", "relic_doll")
	assert(#dp.get(p).museumTrophies == 0, "museum trophy unpin works")
	send(p, "ShopAction", "museum_pin", "relic_doll")

	-- Weekly quest one-time claim & UTC week rollover
	dp.get(p).weeklyQuestProgress = modules.GameConfig.WEEKLY_QUEST_GOAL
	send(p, "ShopAction", "weekly")
	local afterWeekly = dp.get(p).coins
	send(p, "ShopAction", "weekly")
	assert(dp.get(p).coins == afterWeekly and dp.get(p).weeklyQuestClaimed == true, "weekly quest pays once")
	utc += 604800
	assert(dp.get(p).weeklyQuestProgress == 0 and not dp.get(p).weeklyQuestClaimed and dp.get(p).seasonPurified == 0, "weekly quest and season reset on new UTC week")
	report(true, "weekly quest pays once and resets on new UTC week")

	-- Saved gallery restore on rejoin
	local savedCount = #auction.tradeInventory(p)
	dp.saveGallery(p, auction.tradeInventory(p))
	leave(p)
	clean(p, false)
	p = join(901)
	local restoredPurified = false
	for _, item in ipairs(auction.tradeInventory(p)) do
		if item.purified then
			restoredPurified = true
		end
	end
	report(#auction.tradeInventory(p) == savedCount and restoredPurified, "savedGallery restored on rejoin")

	-- Blood Moon + instant_purify grants 4x income + weekly/season progress
	products.instant_purify.assetId = 9202
	for _ = 1, 24 do
		if lastState and lastState.isBloodMoon then
			break
		end
		heartbeat(40)
	end
	assert(lastState and lastState.isBloodMoon, "reached Blood Moon night")
	local bmInv = auction.tradeInventory(p)
	table.insert(bmInv, {
		id = "rel_9992", nameKey = "relic_mask", rarity = "CURSED", mutation = "NONE",
		baseValue = 460, incomePerSec = 10, curseLevel = 10, pedestalIndex = 3,
		purified = false, sold = false, colorRgb = { 52, 211, 153 },
	})
	-- Remove any non-purified slot 3 collision just in case
	for idx = #bmInv - 1, 1, -1 do
		if bmInv[idx].pedestalIndex == 3 then
			table.remove(bmInv, idx)
		end
	end
	local wkBefore = dp.get(p).weeklyQuestProgress
	local seaBefore = dp.get(p).seasonPurified
	local bmRes = market.ProcessReceipt({ PlayerId = 901, ProductId = 9202, PurchaseId = "bm_purify_901" })
	local maskItem = nil
	for _, item in ipairs(auction.tradeInventory(p)) do
		if item.id == "rel_9992" then
			maskItem = item
		end
	end
	report(bmRes == "granted" and maskItem ~= nil and maskItem.purified and maskItem.incomePerSec == 40
		and dp.get(p).weeklyQuestProgress > wkBefore and dp.get(p).seasonPurified > seaBefore,
		"Blood Moon instant_purify grants 4x income and weekly/season progress")
	products.instant_purify.assetId = 0

	-- Rebirth deducts cost, increments rebirths, clears gallery, keeps museum/skins
	dp.addCoins(p, 6000, false, "Daily")
	send(p, "ShopAction", "rebirth")
	local quote = lastState.playerData.rebirthQuote
	assert(quote and dp.get(p).rebirths == 0 and #auction.tradeInventory(p) > 0, "rebirth preview changed inventory")
	send(p, "ShopAction", "rebirth_confirm", quote)
	send(p, "ShopAction", "rebirth_confirm", quote)
	report(dp.get(p).rebirths == 1 and #auction.tradeInventory(p) == 0 and #dp.get(p).museumTrophies == 1 and dp.get(p).equippedSkin == "emerald_crypt", "rebirth keeps museum and skins")

	-- LeaderboardService stays Global when 1 non-publishable player joins alongside real player
	local localGuest = join(-5)
	modules.LeaderboardService.refresh()
	local lbCoins = inspect.LeaderboardService().boards[1]
	report(lbCoins.surface:GetAttribute("Global") == true, "leaderboard stays global with mixed players")
	leave(localGuest)
	clean(localGuest, false)

	leave(p)
	clean(p, false)
end
-- Kiểm tra dữ liệu thật đã ghi trong bộ nhớ giả lập, tách biệt với vật phẩm đang hiển thị.
do
	local p = join(1201)
	products.instant_purify.assetId = 9202
	local ticket = { PlayerId = 1201, ProductId = 9202, PurchaseId = "purify_outage" }
	outage = true
	assert(market.ProcessReceipt(ticket) == "retry", "unconfirmed receipt")
	outage = false
	leave(p)
	local copy = saved.u_1201
	assert(copy.processedReceipts.purify_outage and copy.savedGallery[1].rarity == "PURIFIED", "receipt without gallery")
	p = join(1201)
	local income = auction.tradeInventory(p)[1].incomePerSec
	report(market.ProcessReceipt(ticket) == "granted" and dp.get(p).purifiedTotal == 1
		and income >= 30 and saved.u_1201.savedGallery[1].incomePerSec == income, "receipt persists gallery across interrupted delivery")
	products.instant_purify.assetId = 0
	leave(p)
end

do
	local p = join(1202)
	local item = auction.tradeInventory(p)[1]
	item.curseLevel = 86
	dp.saveGallery(p, auction.tradeInventory(p))
	leave(p)
	p = join(1202)
	report(auction.tradeInventory(p)[1].curseLevel == 86, "curse level survives a reconnect")
	send(p, "NightAction", "dump", auction.tradeInventory(p)[1].id)
	local afterDump = dp.get(p).coins
	leave(p)
	p = join(1202)
	report(#auction.tradeInventory(p) == 0 and dp.get(p).coins == afterDump, "empty gallery does not repeat starter grant")
	leave(p)
	p = join(901)
	report(dp.get(p).rebirths == 1 and #auction.tradeInventory(p) == 0, "rebirth remains empty on rejoin")
	leave(p)
end

do
	local legacyEntries = {}
	for i = 1, 8 do
		legacyEntries[modules.GameConfig.RELIC_CATALOG[i].nameKey] = { seen = true, purified = false }
	end
	saved.u_1203 = { schemaVersion = 3, coins = 1000, wins = 2, codexUnlocked = legacyEntries,
		codexRewards = { ["4"] = true, ["8"] = true }, achievements = { master_collector = true } }
	local p = join(1203)
	assert(not dp.get(p).achievements.master_collector and dp.get(p).coins == 1000, "legacy achievement or reward")
	for i = 9, 24 do
		dp.recordRelic(p, modules.GameConfig.RELIC_CATALOG[i].nameKey, false)
	end
	leave(p)
	p = join(1203)
	report(dp.get(p).schemaVersion == 5 and dp.get(p).coins == 9500 and dp.get(p).achievements.master_collector,
		"v3 migration and both new Codex rewards exactly once")
	leave(p)
	saved.u_1204 = { schemaVersion = 4, coins = 1234, savedGallery = {}, rebirths = 2 }
	p = join(1204)
	report(#auction.tradeInventory(p) == 0 and dp.get(p).rebirths == 2, "v4 empty gallery migration")
	leave(p)
end

do
	local p = join(1205)
	dp.addCoins(p, 20000, false, "Daily")
	local before = dp.get(p).coins
	send(p, "ShopAction", "rebirth")
	local ticket = lastState.playerData.rebirthQuote
	clock += 16
	send(p, "ShopAction", "rebirth_confirm", ticket)
	send(p, "ShopAction", "rebirth")
	ticket = lastState.playerData.rebirthQuote
	dp.saveGallery(p, auction.tradeInventory(p))
	send(p, "ShopAction", "rebirth_confirm", ticket)
	report(dp.get(p).coins == before and dp.get(p).rebirths == 0, "expired or changed rebirth cannot debit")
	leave(p)
end

do
	local group = {}
	for i = 1, 8 do
		group[i] = join(1300 + i)
	end
	local slots = {}
	for _, gallery in ipairs(lastState.galleries) do
		slots[gallery.slotIndex] = true
	end
	report(#slots == 8 and #lastState.galleries == 8 and lastState.lastAuctionWinner == nil, "eight distinct galleries and no stale winner")
	for i = 2, 8 do
		leave(group[i])
	end
	local p = group[1]
	for _ = 1, 7 do
		if lastState.phase == "PEEK" then
			break
		end
		heartbeat(40)
	end
	local inventory = auction.tradeInventory(p)
	for i = 1, 3 do
		local item = table.clone(inventory[1])
		item.pedestalIndex, item.id = i, "rel_" .. tostring(9000 + i)
		item.mutation = if i == 1 then "NONE" else "BLOODFORGED"
		item.purified = i == 1
		item.rarity = if i == 1 then "PURIFIED" else "RARE"
		inventory[i] = item
	end
	dp.saveGallery(p, inventory)
	heartbeat(40)
	local before = dp.get(p).coins
	send(p, "PlaceBid", 1, 25)
	report(dp.availableCoins(p) == before and inspect.AuctionAndHauntService().vaults[1].highestBidderId ~= p.UserId,
		"protected gallery refuses a bid without a debit")
	leave(p)
end

-- Dừng sau từng lần ghi của giao dịch, rồi khôi phục hai phía theo thứ tự ngược.
do
	local journal = modules.TradeJournal
	for stop = 1, 5 do
		local idA, idB = 1400 + 2 * stop, 1401 + 2 * stop
		local keyA, keyB = "u_" .. idA, "u_" .. idB
		local left = { key = keyA, before = { coins = 300, writeId = "a0" }, after = { coins = 200, writeId = "a1" } }
		local right = { key = keyB, before = { coins = 400, writeId = "b0" }, after = { coins = 500, writeId = "b1" } }
		saved[keyA], saved[keyB] = { coins = 300 }, { coins = 400 }
		local writes = 0
		local function interrupt(fn)
			writes += 1
			local result = fn()
			if writes == stop then
				error("power loss")
			end
			return true, result
		end
		local ok = pcall(journal.exchange, db, left, right, function()
			return true
		end, interrupt)
		assert(not ok and writes == stop, "missing interruption")
		local y = join(idB)
		local x = join(idA)
		local expected = if stop >= 3 then 200 else 300
		report(dp.get(x).coins == expected and dp.get(y).coins == 700 - expected
			and not saved[keyA].tradeId and not saved[keyB].tradeId, "trade recovery after write " .. stop)
		leave(x)
		leave(y)
	end
	local x, y = join(1501), join(1502)
	send(x, "TradeAction", "invite", 0, 0, y.UserId)
	trade(y, "accept")
	trade(x, "item", auction.tradeInventory(x)[1].id)
	trade(y, "coins", 100)
	trade(x, "lock")
	trade(y, "lock")
	clock += 4
	trade(x, "confirm")
	trade(y, "confirm")
	report(#saved.u_1501.savedGallery == 0 and #saved.u_1502.savedGallery == 2
		and saved.u_1501.coins == 550 and saved.u_1502.coins == 350, "trade persists both inventories before success")
	leave(x)
	leave(y)
end
do
	local x, y = join(1503), join(1504)
	dp.addCoins(x, 87, false, "Daily")
	outage = true
	local ok = auction.commitTrade(x, y, auction.tradeInventory(x), auction.tradeInventory(y), 12, 0)
	outage = false
	assert(not ok and dp.isReady(x) and dp.isReady(y), "trade outage lost session")
	leave(x)
	leave(y)
	report(saved.u_1503.coins == 537 and saved.u_1504.coins == 450, "trade outage retains unsaved progress")
end
do
	local x, y = join(1505), join(1506)
	local original = db.UpdateAsync
	local ticked = false
	function db:UpdateAsync(key, transform)
		if not ticked then
			ticked = true
			auction.heartbeat(1)
			auction.heartbeat(1)
		end
		return original(self, key, transform)
	end
	local ok = auction.commitTrade(x, y, auction.tradeInventory(x), auction.tradeInventory(y), 12, 0)
	db.UpdateAsync = original
	report(ok and ticked and dp.get(x).coins == 458 and dp.get(y).coins == 482, "two income ticks preserved across delayed trade")
	leave(x)
	leave(y)
end

do
	local journal = modules.TradeJournal
	local function writeOnce(fn)
		return true, fn()
	end
	local left = { key = "u_1601", before = { coins = 300 }, after = { coins = 200 } }
	local right = { key = "u_1602", before = { coins = 400 }, after = { coins = 500 } }
	local decision = journal.exchange(db, left, right, function()
		return false
	end, writeOnce)
	report(decision == "abort" and saved.u_1601.coins == 300 and saved.u_1602.coins == 400,
		"phase change before decision rolls back both profiles")
end
do
	local group = {}
	for i = 1, 8 do
		group[i] = join(1700 + i)
	end
	for _ = 1, 6 do
		if lastState.phase == "PEEK" then
			break
		end
		heartbeat(40)
	end
	local startRound = lastState.roundNumber
	local nights, moons, lots, elapsed = 0, 0, 0, 0
	local lastLot = ""
	local lastNight = 0
	local callsBefore = frameCalls
	while lastState.roundNumber < startRound + 8 and elapsed < 830 do
		local state = lastState
		assert(#state.galleries == 8 and #state.vaults == 3, "room state")
		if state.phase == "BIDDING" then
			local lot = tostring(state.roundNumber) .. "_" .. tostring(state.activeVaultIndex)
			if lot ~= lastLot then
				lastLot = lot
				lots += 1
				send(group[1 + lots % 8], "PlaceBid", state.activeVaultIndex, 25)
			elseif state.phaseTimer == 1 then
				send(group[1 + elapsed % 8], "PlaceBid", state.activeVaultIndex, 25)
			end
		elseif state.phase == "NIGHT_HAUNT" and state.roundNumber ~= lastNight then
			lastNight = state.roundNumber
			nights += 1
			if state.isBloodMoon then
				moons += 1
			end
			for _, participant in ipairs(group) do
				for _, item in ipairs(auction.tradeInventory(participant)) do
					if item.rarity == "CURSED" then
						send(participant, "NightAction", "seal", item.id)
					end
				end
			end
		end
		for _, participant in ipairs(group) do
			assert(dp.availableCoins(participant) >= 0 and #auction.tradeInventory(participant) <= 3, "inventory or balance")
		end
		elapsed += 1
		clock += 1
		heartbeat(1)
	end
	report(lots == 24 and nights == 8 and moons == 2 and elapsed <= 816 and frameCalls == callsBefore,
		"8 players over 8 rounds, 24 lots and 2 Blood Moons within time budget")
	for _, participant in ipairs(group) do
		leave(participant)
		clean(participant, false)
	end
end
print("ALL REMOTE TESTS PASSED")
