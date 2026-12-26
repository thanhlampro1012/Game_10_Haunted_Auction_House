--!strict
-- tests/run.luau · Unit test bo cuc HUD thuan cho Game 10 (chay: lune run tests/run.luau)

local HudLayout = require("../src/client/HudLayout")
local TradeJournal = require("../src/server/TradeJournal")

local passed = 0
local failed = 0
local failures: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(err))
	end
end

local function expect(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local SIZES = {
	{ 320, 568 },
	{ 360, 740 },
	{ 392, 844 },
	{ 844, 390 },
	{ 740, 360 },
	{ 768, 1024 },
	{ 1024, 768 },
	{ 1366, 768 },
	{ 1920, 1080 },
}
local INSETS = { 0, 36, 58 }

local function inside(r: HudLayout.Rect, x0: number, y0: number, w: number, h: number): boolean
	return r.x >= x0 and r.y >= y0 and r.x + r.w <= w and r.y + r.h <= h
end

test("HudLayout: panel chinh nam gon trong man hinh (9 co x touch x 3 inset)", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			for _, inset in ipairs(INSETS) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d touch=%s inset=%d", w, h, tostring(touch), inset)
				expect(L.topBar.y >= inset, tag .. " topBar de Roblox topbar")
				for _, r in ipairs({ L.topBar, L.toast, L.deck }) do
					expect(inside(r, 0, inset, w, h), tag .. string.format(" panel tran (%d,%d,%d,%d)", r.x, r.y, r.w, r.h))
				end
			end
		end
	end
end)

test("HudLayout: topButtons du 5 nut >= 44px va khong chong nhau tren man rong", function()
	for _, sz in ipairs(SIZES) do
		for _, inset in ipairs(INSETS) do
			local w, h = sz[1], sz[2]
			local L = HudLayout.compute(w, h, false, inset)
			local tag = string.format("%dx%d inset=%d", w, h, inset)
			expect(#L.topButtons == 5, tag .. " phai co dung 5 topButtons")
			for _, b in ipairs(L.topButtons) do
				expect(b.w >= 44 and b.h >= 44, tag .. " nut topBar < 44px")
			end
			if w >= 768 then
				for i, b in ipairs(L.topButtons) do
					for j = i + 1, #L.topButtons do
						expect(not HudLayout.overlaps(b, L.topButtons[j]), tag .. " topButtons chong nhau")
					end
				end
			end
		end
	end
end)

test("HudLayout: topBar, toast, deck khong chong lan nhau", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			for _, inset in ipairs(INSETS) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d touch=%s inset=%d", w, h, tostring(touch), inset)
				local stack = { L.topBar, L.toast, L.deck }
				for i = 1, #stack do
					for j = i + 1, #stack do
						expect(not HudLayout.overlaps(stack[i], stack[j]), tag .. string.format(" stack[%d] de stack[%d]", i, j))
					end
				end
			end
		end
	end
end)

test("HudLayout: 4 modal nam gon trong [0..vw, insetTop..vh] va cao >= 180px", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			for _, inset in ipairs(INSETS) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d touch=%s inset=%d", w, h, tostring(touch), inset)
				for _, m in ipairs({ L.shopModal, L.settingsModal, L.helpModal, L.titleCard }) do
					expect(inside(m, 0, inset, w, h), tag .. string.format(" modal tran (%d,%d,%d,%d)", m.x, m.y, m.w, m.h))
					expect(m.h >= 180, tag .. string.format(" modal qua thap (%d)", m.h))
				end
			end
		end
	end
end)

type FakeProfile = {
	schemaVersion: number,
	writeId: string,
	coins: number,
	items: { string },
}

type FakeStore = {
	data: { [string]: unknown },
	calls: number,
	failOnCall: { [number]: boolean },
	UpdateAsync: (self: FakeStore, key: string, transform: (unknown) -> unknown) -> unknown,
}

local function deepCopy(v: unknown): unknown
	if type(v) ~= "table" then
		return v
	end
	local out: { [unknown]: unknown } = {}
	for k, val in pairs(v :: { [unknown]: unknown }) do
		out[k] = deepCopy(val)
	end
	return out
end

local function makeFakeStoreV5(initial: { [string]: unknown }, failOnCall: { [number]: boolean }?): FakeStore
	local store = {
		data = {} :: { [string]: unknown },
		calls = 0,
		failOnCall = failOnCall or {},
	}
	for k, v in pairs(initial) do
		store.data[k] = deepCopy(v)
	end
	function store:UpdateAsync(key: string, transform: (unknown) -> unknown): unknown
		self.calls += 1
		if self.failOnCall[self.calls] then
			error("simulated datastore outage at call #" .. tostring(self.calls))
		end
		local nextVal = transform(deepCopy(self.data[key]))
		if nextVal ~= nil then
			self.data[key] = deepCopy(nextVal)
		end
		return deepCopy(self.data[key])
	end
	return store :: FakeStore
end

local function directRetry(fn: () -> unknown): (boolean, unknown)
	return pcall(fn)
end

local function profileTotals(a: FakeProfile, b: FakeProfile): (number, { [string]: number })
	local itemCounts: { [string]: number } = {}
	for _, id in ipairs(a.items) do
		itemCounts[id] = (itemCounts[id] or 0) + 1
	end
	for _, id in ipairs(b.items) do
		itemCounts[id] = (itemCounts[id] or 0) + 1
	end
	return a.coins + b.coins, itemCounts
end

local function assertConserved(label: string, store: FakeStore, expectedCoins: number, expectedItems: { string })
	local pa = store.data["p_v5_A"] :: FakeProfile
	local pb = store.data["p_v5_B"] :: FakeProfile
	expect((pa :: { [string]: unknown }).tradeId == nil, label .. " A van con staged tradeId")
	expect((pb :: { [string]: unknown }).tradeId == nil, label .. " B van con staged tradeId")
	local totalCoins, counts = profileTotals(pa, pb)
	expect(totalCoins == expectedCoins, string.format("%s tong xu lech: %d != %d", label, totalCoins, expectedCoins))
	local totalItems = 0
	for _, id in ipairs(expectedItems) do
		expect(counts[id] == 1, label .. " vat pham " .. id .. " bi mat hoac nhan doi")
		totalItems += 1
	end
	expect(#pa.items + #pb.items == totalItems, label .. " tong so vat pham khong khop")
end

local function makeTradeFixture(): (TradeJournal.Side, TradeJournal.Side, { [string]: unknown })
	local beforeA: FakeProfile = { schemaVersion = 5, writeId = "wA1", coins = 500, items = { "relic_crown", "relic_ring" } }
	local beforeB: FakeProfile = { schemaVersion = 5, writeId = "wB1", coins = 300, items = { "relic_mirror" } }
	local afterA: FakeProfile = { schemaVersion = 5, writeId = "wA2", coins = 350, items = { "relic_ring", "relic_mirror" } }
	local afterB: FakeProfile = { schemaVersion = 5, writeId = "wB2", coins = 450, items = { "relic_crown" } }
	local sideA: TradeJournal.Side = { key = "p_v5_A", version = "wA1", before = beforeA, after = afterA }
	local sideB: TradeJournal.Side = { key = "p_v5_B", version = "wB1", before = beforeB, after = afterB }
	return sideA, sideB, { p_v5_A = beforeA, p_v5_B = beforeB }
end

test("TradeJournal v5: giao dich thanh cong bao toan tong xu, vat pham va recover lap idempotent", function()
	local sideA, sideB, initial = makeTradeFixture()
	local store = makeFakeStoreV5(initial)
	local decision, left, right = TradeJournal.exchange((store :: unknown) :: DataStore, sideA, sideB, function()
		return true
	end, directRetry)
	expect(decision == "commit", "phai commit")
	expect((left :: FakeProfile).coins == 350 and (right :: FakeProfile).coins == 450, "so du sau commit sai")
	assertConserved("happy-commit", store, 800, { "relic_crown", "relic_ring", "relic_mirror" })

	-- Goi recover 2 lan tren moi phia khong doi so du hoac vat pham
	for _ = 1, 2 do
		TradeJournal.recover((store :: unknown) :: DataStore, "p_v5_A", store.data["p_v5_A"], directRetry)
		TradeJournal.recover((store :: unknown) :: DataStore, "p_v5_B", store.data["p_v5_B"], directRetry)
	end
	assertConserved("happy-recover-2x", store, 800, { "relic_crown", "relic_ring", "relic_mirror" })
	expect((store.data["p_v5_A"] :: FakeProfile).coins == 350, "recover lam doi xu A")
	expect((store.data["p_v5_B"] :: FakeProfile).coins == 450, "recover lam doi xu B")
end)

test("TradeJournal v5: gian doan sau prepare A (loi prepare B) -> ca hai cung abort khi recover 2 lan", function()
	local sideA, sideB, initial = makeTradeFixture()
	-- Call 1 = prepare A (ok), Call 2 = prepare B (fail), Call 3 = decide (abort), Call 4 = finish A (fail -> bo lo), Call 5 = finish B
	local store = makeFakeStoreV5(initial, { [2] = true, [4] = true })
	local decision = TradeJournal.exchange((store :: unknown) :: DataStore, sideA, sideB, function()
		return true
	end, directRetry)
	expect(decision == "abort", "phai abort khi prepare B loi")
	expect((store.data["p_v5_A"] :: { [string]: unknown }).tradeId ~= nil, "A dang o trang thai staged cho recover")

	store.failOnCall = {}
	for _ = 1, 2 do
		TradeJournal.recover((store :: unknown) :: DataStore, "p_v5_A", store.data["p_v5_A"], directRetry)
		TradeJournal.recover((store :: unknown) :: DataStore, "p_v5_B", store.data["p_v5_B"], directRetry)
	end
	assertConserved("abort-after-prepareA", store, 800, { "relic_crown", "relic_ring", "relic_mirror" })
	expect((store.data["p_v5_A"] :: FakeProfile).coins == 500, "A phai tro ve 500 xu")
	expect((store.data["p_v5_B"] :: FakeProfile).coins == 300, "B phai giu 300 xu")
end)

test("TradeJournal v5: gian doan sau prepare A+B (loi decide) -> recover dau tien chot abort cho ca hai phia", function()
	local sideA, sideB, initial = makeTradeFixture()
	-- Call 1 = prepare A, Call 2 = prepare B, Call 3 = decide (fail -> chua co quyet dinh)
	local store = makeFakeStoreV5(initial, { [3] = true })
	local decision = TradeJournal.exchange((store :: unknown) :: DataStore, sideA, sideB, function()
		return true
	end, directRetry)
	expect(decision == nil, "decide that bai phai tra nil")
	expect((store.data["p_v5_A"] :: { [string]: unknown }).tradeId ~= nil, "A con staged")
	expect((store.data["p_v5_B"] :: { [string]: unknown }).tradeId ~= nil, "B con staged")

	store.failOnCall = {}
	for _ = 1, 2 do
		TradeJournal.recover((store :: unknown) :: DataStore, "p_v5_A", store.data["p_v5_A"], directRetry)
		TradeJournal.recover((store :: unknown) :: DataStore, "p_v5_B", store.data["p_v5_B"], directRetry)
	end
	assertConserved("abort-after-prepareAB", store, 800, { "relic_crown", "relic_ring", "relic_mirror" })
	expect((store.data["p_v5_A"] :: FakeProfile).coins == 500 and (store.data["p_v5_B"] :: FakeProfile).coins == 300, "ca hai phai abort ve so du cu")
end)

test("TradeJournal v5: gian doan sau decide=commit va finish A (loi finish B) -> recover dua B cung commit", function()
	local sideA, sideB, initial = makeTradeFixture()
	-- Call 1 = prepare A, Call 2 = prepare B, Call 3 = decide (commit), Call 4 = finish A (ok), Call 5 = finish B (fail)
	local store = makeFakeStoreV5(initial, { [5] = true })
	local decision, left, right = TradeJournal.exchange((store :: unknown) :: DataStore, sideA, sideB, function()
		return true
	end, directRetry)
	expect(decision == "commit", "quyet dinh da chot commit")
	expect(left ~= nil and right == nil, "A finish thanh cong, B bi ngat")
	expect((store.data["p_v5_B"] :: { [string]: unknown }).tradeId ~= nil, "B van dang staged")

	store.failOnCall = {}
	for _ = 1, 2 do
		TradeJournal.recover((store :: unknown) :: DataStore, "p_v5_B", store.data["p_v5_B"], directRetry)
		TradeJournal.recover((store :: unknown) :: DataStore, "p_v5_A", store.data["p_v5_A"], directRetry)
	end
	assertConserved("commit-finishB-recover", store, 800, { "relic_crown", "relic_ring", "relic_mirror" })
	expect((store.data["p_v5_A"] :: FakeProfile).coins == 350 and (store.data["p_v5_B"] :: FakeProfile).coins == 450, "ca hai phia phai cung commit")
end)

test("TradeJournal v5: allowed=false hoac lech writeId deu abort an toan, khong de ghi du lieu moi", function()
	local sideA, sideB, initial = makeTradeFixture()
	-- Ca 1: allowed() = false + finish A bi ngat -> recover dua ca hai ve abort
	local storeDenied = makeFakeStoreV5(initial, { [4] = true })
	local dec1 = TradeJournal.exchange((storeDenied :: unknown) :: DataStore, sideA, sideB, function()
		return false
	end, directRetry)
	expect(dec1 == "abort", "allowed=false phai abort")
	storeDenied.failOnCall = {}
	TradeJournal.recover((storeDenied :: unknown) :: DataStore, "p_v5_A", storeDenied.data["p_v5_A"], directRetry)
	TradeJournal.recover((storeDenied :: unknown) :: DataStore, "p_v5_B", storeDenied.data["p_v5_B"], directRetry)
	assertConserved("allowed-false", storeDenied, 800, { "relic_crown", "relic_ring", "relic_mirror" })
	expect((storeDenied.data["p_v5_A"] :: FakeProfile).coins == 500, "A khong mat xu")

	-- Ca 2: B da thay doi writeId (xung dot ghi song song) -> prepare B tu choi, khong ghi de
	local staleStore = makeFakeStoreV5({
		p_v5_A = initial["p_v5_A"],
		p_v5_B = { schemaVersion = 5, writeId = "wB_NEWER", coins = 999, items = { "relic_mirror" } },
	})
	local dec2 = TradeJournal.exchange((staleStore :: unknown) :: DataStore, sideA, sideB, function()
		return true
	end, directRetry)
	expect(dec2 == "abort", "stale writeId phai abort")
	assertConserved("stale-writeId", staleStore, 1499, { "relic_crown", "relic_ring", "relic_mirror" })
	expect((staleStore.data["p_v5_B"] :: FakeProfile).coins == 999, "khong duoc ghi de ban B moi hon")
end)

print(string.format("Luau tests: %d passed, %d failed", passed, failed))
for _, f in ipairs(failures) do
	print("  FAIL " .. f)
end
if failed > 0 then
	error(string.format("%d test that bai", failed))
end
