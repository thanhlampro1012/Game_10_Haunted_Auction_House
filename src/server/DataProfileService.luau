--!strict
-- src/server/DataProfileService.luau
-- Lưu trữ bền vững qua DataStoreService:UpdateAsync (tự fallback RAM trong Studio chưa bật API)

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Localization = require(Shared:WaitForChild("Localization"))
local BadgeAndCodexService = require(script.Parent:WaitForChild("BadgeAndCodexService"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))
local SecurityGuard = require(script.Parent:WaitForChild("SecurityGuard"))

export type StoredProfile = {
	schemaVersion: number,
	writeId: string?,
	codexUnlocked: { [string]: { seen: boolean, purified: boolean } },
	achievements: { [string]: boolean },
	codexRewards: { [string]: boolean },
	processedReceipts: { [string]: boolean },
	receiptOrder: { string },
	coins: number,
	wins: number,
	purifiedTotal: number,
	onboardingStep: number?,
	onboardingCompleted: boolean,
	funnel: { [string]: boolean },
	streak: number,
	lastDailyDay: number,
	dailyQuestDay: number,
	dailyQuestProgress: number,
	dailyQuestClaimed: boolean,
	upgrades: { [string]: number },
	redeemedCodes: { [string]: boolean },
}

local DataProfileService = {}

local DATASTORE_NAME = "HauntedAuctionHouse_LIVE_v1"
local SCHEMA_VERSION = 3
local RECEIPT_LIMIT = 50
local MAX_ATTEMPTS = 4

type PurchaseRequest = {
	id: string,
	coins: number,
	prepare: ((Player) -> (number, () -> (), { string }))?,
}

type Purchase = {
	id: string,
	coins: number,
	purified: number,
	questDay: number,
	purifiedKeys: { string }?,
	apply: (() -> ())?,
}

type Session = {
	userId: number,
	player: Player?,
	bidHold: number,
	profile: StoredProfile,
	active: boolean,
	memoryOnly: boolean,
	writing: boolean,
	conflict: StoredProfile?,
	pending: { snapshot: StoredProfile, purchase: Purchase? }?,
}

local sessions: { [number]: Session } = {}
local dirtyFlags: { [number]: boolean } = {}
local dataStore: DataStore? = nil
local closeDeadline: number? = nil

local function retry(operation: () -> unknown): (boolean, unknown)
	for attempt = 1, MAX_ATTEMPTS do
		local ok, result = pcall(operation)
		if ok then
			return true, result
		end
		warn("[DataProfileService] DataStore attempt", attempt, result)
		local deadline = closeDeadline
		local resumeAt = os.clock() + 0.5 * 2 ^ (attempt - 1) + math.random() * 0.25
		if attempt == MAX_ATTEMPTS or (deadline and resumeAt >= deadline) then
			break
		end
		repeat
			RunService.Heartbeat:Wait()
		until os.clock() >= resumeAt
	end
	return false, nil
end

local function createDefaultProfile(): StoredProfile
	return {
		schemaVersion = SCHEMA_VERSION,
		codexUnlocked = {},
		achievements = {},
		codexRewards = {},
		processedReceipts = {},
		receiptOrder = {},
		coins = GameConfig.STARTING_COINS,
		wins = 0,
		purifiedTotal = 0,
		onboardingStep = 1,
		onboardingCompleted = false,
		funnel = {},
		streak = 0,
		lastDailyDay = 0,
		dailyQuestDay = 0,
		dailyQuestProgress = 0,
		dailyQuestClaimed = false,
		upgrades = {
			uv_lens = 0,
			fast_seal = 0,
			vip_pedestal = 0,
			sanity_shield = 0,
		},
		redeemedCodes = {},
	}
end

local function currentUtcDay(): number
	return math.floor(os.time() / 86400)
end

function DataProfileService.init()
	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok then
		dataStore = storeOrErr :: DataStore
	elseif not RunService:IsStudio() then
		warn("[DataProfileService] DataStore unavailable:", storeOrErr)
	end
end

local function syncLeaderstats(player: Player, profile: StoredProfile)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		local folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
		ls = folder
	end
	assert(ls, "Missing leaderstats folder")
	local coinsVal = ls:FindFirstChild("Coins")
	if not coinsVal then
		local nv = Instance.new("IntValue")
		nv.Name = "Coins"
		nv.Parent = ls
		coinsVal = nv
	end
	local purifiedVal = ls:FindFirstChild("Purified")
	if not purifiedVal then
		local pv = Instance.new("IntValue")
		pv.Name = "Purified"
		pv.Parent = ls
		purifiedVal = pv
	end
	local coinsIv = coinsVal :: IntValue
	coinsIv.Value = math.floor(profile.coins)
	local purifiedIv = purifiedVal :: IntValue
	purifiedIv.Value = math.floor(profile.purifiedTotal)
end

local function addReceipt(profile: StoredProfile, id: string)
	if profile.processedReceipts[id] then
		return
	end
	if #profile.receiptOrder == RECEIPT_LIMIT then
		local oldest = table.remove(profile.receiptOrder, 1)
		if oldest then
			profile.processedReceipts[oldest] = nil
		end
	end
	table.insert(profile.receiptOrder, id)
	profile.processedReceipts[id] = true
end

local function readFlags(raw: unknown): { [string]: boolean }
	local flags: { [string]: boolean } = {}
	if type(raw) == "table" then
		for key, value in pairs(raw :: { [string]: unknown }) do
			if type(key) == "string" and type(value) == "boolean" then
				flags[key] = value
			end
		end
	end
	return flags
end

local function natural(value: unknown, default: number): number
	if type(value) == "number" and value >= 0 and value < math.huge then
		return math.floor(value)
	end
	return default
end

local function decode(raw: unknown): StoredProfile?
	local profile = createDefaultProfile()
	if raw == nil then
		return profile
	end
	if type(raw) ~= "table" then
		return nil
	end
	local tbl = raw :: { [string]: unknown }
	local version = tbl.schemaVersion
	if version ~= nil and (type(version) ~= "number" or version > SCHEMA_VERSION) then
		return nil
	end
	if type(tbl.writeId) == "string" then
		profile.writeId = tbl.writeId
	end
	profile.coins = natural(tbl.coins, profile.coins)
	profile.wins = natural(tbl.wins, 0)
	profile.purifiedTotal = natural(tbl.purifiedTotal, 0)
	-- Chỉ xét điều kiện tân thủ khi bắt đầu. Người đã thắng lô đầu vẫn giữ bước tiếp theo.
	profile.onboardingCompleted = tbl.onboardingCompleted == true
	local step = tbl.onboardingStep
	if not profile.onboardingCompleted and type(step) == "number" and (step == 1 or step == 2 or step == 3) then
		profile.onboardingStep = step
	elseif profile.onboardingCompleted or profile.wins > 0 or profile.purifiedTotal > 0 then
		profile.onboardingStep = nil
	end
	profile.funnel = readFlags(tbl.funnel)
	if tbl.funnel == nil and (profile.onboardingCompleted or profile.wins > 0 or profile.purifiedTotal > 0) then
		profile.funnel.legacy = true
	end
	profile.streak = natural(tbl.streak, 0)
	profile.lastDailyDay = natural(tbl.lastDailyDay, 0)
	profile.dailyQuestDay = natural(tbl.dailyQuestDay, 0)
	profile.dailyQuestProgress = natural(tbl.dailyQuestProgress, 0)
	profile.dailyQuestClaimed = tbl.dailyQuestClaimed == true
	if type(tbl.upgrades) == "table" then
		for key, level in pairs(tbl.upgrades :: { [string]: unknown }) do
			if type(key) == "string" then
				profile.upgrades[key] = math.min(5, natural(level, 0))
			end
		end
	end
	profile.redeemedCodes = readFlags(tbl.redeemedCodes)
	profile.achievements = readFlags(tbl.achievements)
	profile.codexRewards = readFlags(tbl.codexRewards)
	if type(tbl.codexUnlocked) == "table" then
		for key, entry in pairs(tbl.codexUnlocked :: { [string]: unknown }) do
			if type(key) == "string" and type(entry) == "table" then
				local flags = entry :: { [string]: unknown }
				profile.codexUnlocked[key] = { seen = flags.seen == true or flags.purified == true, purified = flags.purified == true }
			end
		end
	end

	local receipts = readFlags(tbl.processedReceipts)
	if type(tbl.receiptOrder) == "table" then
		for _, id in ipairs(tbl.receiptOrder :: { unknown }) do
			if type(id) == "string" and receipts[id] then
				addReceipt(profile, id)
				receipts[id] = nil
			end
		end
	end
	-- Chấp nhận cả bản ghi chỉ có dictionary, chưa lưu thứ tự.
	for id, processed in pairs(receipts) do
		if processed then
			addReceipt(profile, id)
		end
	end
	return profile
end

function DataProfileService.isReady(player: Player): boolean
	local session = sessions[player.UserId]
	return closeDeadline == nil and session ~= nil and session.active and session.player == player
end

function DataProfileService.canPublishScore(player: Player): boolean
	local session = sessions[player.UserId]
	return player.UserId > 0 and DataProfileService.isReady(player) and session ~= nil
		and not session.memoryOnly and session.conflict == nil
end

local function refreshQuestDay(profile: StoredProfile): boolean
	local today = currentUtcDay()
	if profile.dailyQuestDay == today then
		return false
	end
	profile.dailyQuestDay = today
	profile.dailyQuestProgress = 0
	profile.dailyQuestClaimed = false
	return true
end

function DataProfileService.loadPlayer(player: Player): boolean
	local userId = player.UserId
	local previous = sessions[userId]
	if previous then
		if previous.active then
			return previous.player == player
		end
		if not DataProfileService.savePlayer(userId) then
			return false
		end
	end
	local store = dataStore
	local ok, raw = false, nil :: unknown
	if store then
		local options = Instance.new("DataStoreGetOptions")
		options.UseCache = false
		ok, raw = retry(function()
			return store:GetAsync("u_" .. tostring(userId), options)
		end)
	end
	if (not ok and not RunService:IsStudio()) or player.Parent ~= Players or closeDeadline then
		return false
	end
	local profile = decode(raw)
	if not profile then
		return false
	end
	local resetQuest = refreshQuestDay(profile)
	sessions[userId] = {
		userId = userId,
		bidHold = 0,
		player = player,
		profile = profile,
		active = true,
		memoryOnly = not ok,
		writing = false,
	}
	local joined = TelemetryService.milestone(player, profile.funnel, 1)
	local before = profile.coins
	local progressed = BadgeAndCodexService.restore(profile, player)
	TelemetryService.economy(player, profile.coins - before, profile.coins, "Codex")
	dirtyFlags[userId] = joined or progressed or resetQuest or profile.writeId == nil
	syncLeaderstats(player, profile)
	return true
end

function DataProfileService.get(player: Player): StoredProfile
	local session = sessions[player.UserId]
	assert(session and session.active and session.player == player, "Profile not loaded")
	if refreshQuestDay(session.profile) then
		dirtyFlags[player.UserId] = true
	end
	return session.profile
end

function DataProfileService.recordMilestone(player: Player, step: number)
	if TelemetryService.milestone(player, DataProfileService.get(player).funnel, step) then
		dirtyFlags[player.UserId] = true
	end
end

function DataProfileService.addCoins(player: Player, amount: number, doublePass: boolean, reason: TelemetryService.Source)
	if not SecurityGuard.isInteger(amount) then
		return
	end
	local p = DataProfileService.get(player)
	local gained = math.floor(amount)
	if gained > 0 and doublePass then
		gained = math.floor(gained * 2)
	end
	if not SecurityGuard.isInteger(p.coins + gained) then
		return
	end
	p.coins += gained
	TelemetryService.economy(player, gained, p.coins, reason)
	BadgeAndCodexService.checkCoins(p, player)
	dirtyFlags[player.UserId] = true
	syncLeaderstats(player, p)
end

-- Chỉ giữ chỗ cho người đang dẫn lô hiện tại. Không ghi khoản giữ vào DataStore.
function DataProfileService.availableCoins(player: Player): number
	return DataProfileService.get(player).coins - sessions[player.UserId].bidHold
end

function DataProfileService.reserveBid(player: Player, amount: number): boolean
	if not SecurityGuard.isInteger(amount) or amount > DataProfileService.get(player).coins then
		return false
	end
	sessions[player.UserId].bidHold = amount
	return true
end

function DataProfileService.releaseBid(userId: number)
	local session = sessions[userId]
	if session then
		session.bidHold = 0
	end
end

function DataProfileService.spendCoins(player: Player, cost: number, reason: TelemetryService.Sink): boolean
	if not SecurityGuard.isInteger(cost) or cost > DataProfileService.availableCoins(player) then
		return false
	end
	local p = DataProfileService.get(player)
	p.coins -= cost
	TelemetryService.economy(player, -cost, p.coins, reason)
	dirtyFlags[player.UserId] = true
	syncLeaderstats(player, p)
	return true
end

function DataProfileService.commitTradeBalances(a: Player, b: Player, giveA: number, giveB: number): boolean
	if a == b or not SecurityGuard.isInteger(giveA) or not SecurityGuard.isInteger(giveB)
		or giveA > DataProfileService.availableCoins(a) or giveB > DataProfileService.availableCoins(b) then
		return false
	end
	local first, second = DataProfileService.get(a), DataProfileService.get(b)
	local balanceA = first.coins - giveA + giveB
	local balanceB = second.coins - giveB + giveA
	if not SecurityGuard.isInteger(balanceA) or not SecurityGuard.isInteger(balanceB) then
		return false
	end
	first.coins, second.coins = balanceA, balanceB
	TelemetryService.economy(a, giveB - giveA, balanceA, "Trade")
	TelemetryService.economy(b, giveA - giveB, balanceB, "Trade")
	dirtyFlags[a.UserId], dirtyFlags[b.UserId] = true, true
	BadgeAndCodexService.checkCoins(first, a)
	BadgeAndCodexService.checkCoins(second, b)
	syncLeaderstats(a, first)
	syncLeaderstats(b, second)
	return true
end

-- Chỉ gọi từ hành động đã được server chấp nhận. Cờ và Xu nằm trong cùng snapshot.
function DataProfileService.advanceOnboarding(player: Player, step: number): boolean
	local profile = DataProfileService.get(player)
	if step == 1 or step == 2 then
		DataProfileService.recordMilestone(player, step + 1)
	end
	if profile.onboardingCompleted or profile.onboardingStep ~= step then
		return false
	end
	if step == 3 then
		profile.onboardingCompleted = true
		profile.onboardingStep = nil
		DataProfileService.addCoins(player, GameConfig.ONBOARDING_REWARD, false, "Onboarding")
	else
		profile.onboardingStep = step + 1
		dirtyFlags[player.UserId] = true
	end
	return true
end

function DataProfileService.recordRelic(player: Player, key: string, purified: boolean)
	local profile = DataProfileService.get(player)
	local before = profile.coins
	if BadgeAndCodexService.record(profile, player, key, purified) then
		TelemetryService.economy(player, profile.coins - before, profile.coins, "Codex")
		dirtyFlags[player.UserId] = true
		syncLeaderstats(player, profile)
	end
end

function DataProfileService.recordBloodMoonSurvival(player: Player)
	if BadgeAndCodexService.survived(DataProfileService.get(player), player) then
		dirtyFlags[player.UserId] = true
	end
end

function DataProfileService.recordPurify(player: Player, key: string, manual: boolean)
	local p = DataProfileService.get(player)
	p.purifiedTotal += 1
	DataProfileService.recordRelic(player, key, true)
	BadgeAndCodexService.checkPurified(p, player)
	if manual then
		DataProfileService.recordMilestone(player, 5)
		BadgeAndCodexService.firstSeal(p, player)
	end
	p.dailyQuestProgress = math.min(GameConfig.DAILY_QUEST_GOAL, p.dailyQuestProgress + 1)
	dirtyFlags[player.UserId] = true
	syncLeaderstats(player, p)
end

function DataProfileService.recordAuctionWin(player: Player)
	local p = DataProfileService.get(player)
	p.wins += 1
	DataProfileService.recordMilestone(player, 4)
	BadgeAndCodexService.firstWin(p, player)
	dirtyFlags[player.UserId] = true
end

function DataProfileService.buyUpgrade(player: Player, upgradeId: string): (boolean, string)
	local p = DataProfileService.get(player)
	local foundSpec: { id: string, baseCost: number, stepCost: number, maxLevel: number }? = nil
	for _, spec in ipairs(GameConfig.F2P_UPGRADES) do
		if spec.id == upgradeId then
			foundSpec = spec
			break
		end
	end
	if not foundSpec then
		return false, "upgrade_missing"
	end
	local lvl = p.upgrades[upgradeId] or 0
	if lvl >= foundSpec.maxLevel then
		return false, "upgrade_max"
	end
	local cost = foundSpec.baseCost + lvl * foundSpec.stepCost
	if not DataProfileService.spendCoins(player, cost, "Upgrade") then
		return false, "upgrade_funds"
	end
	p.upgrades[upgradeId] = lvl + 1
	dirtyFlags[player.UserId] = true
	return true, "upgrade_ok"
end

function DataProfileService.claimDaily(player: Player): (boolean, number)
	local p = DataProfileService.get(player)
	local today = currentUtcDay()
	if p.lastDailyDay == today then
		return false, 0
	end
	if p.lastDailyDay == today - 1 then
		p.streak = (p.streak % #GameConfig.DAILY_REWARDS) + 1
	else
		p.streak = 1
	end
	p.lastDailyDay = today
	local reward = GameConfig.DAILY_REWARDS[p.streak] or 100
	DataProfileService.addCoins(player, reward, false, "Daily")
	return true, reward
end

function DataProfileService.claimDailyQuest(player: Player): (boolean, number)
	local p = DataProfileService.get(player)
	if p.dailyQuestClaimed or p.dailyQuestProgress < GameConfig.DAILY_QUEST_GOAL then
		return false, 0
	end
	p.dailyQuestClaimed = true
	DataProfileService.addCoins(player, GameConfig.DAILY_QUEST_REWARD, false, "Quest")
	return true, GameConfig.DAILY_QUEST_REWARD
end

function DataProfileService.redeemCode(player: Player, rawCode: string): (boolean, number)
	local code = string.upper((string.gsub(rawCode, "%s+", "")))
	local codes = GameConfig.GIFTCODES :: { [string]: number }
	local reward = codes[code]
	if not reward then
		return false, 0
	end
	local p = DataProfileService.get(player)
	if p.redeemedCodes[code] then
		return false, 0
	end
	p.redeemedCodes[code] = true
	DataProfileService.addCoins(player, reward, false, "GiftCode")
	return true, reward
end

local function creditPurchase(profile: StoredProfile, purchase: Purchase, player: Player?)
	addReceipt(profile, purchase.id)
	profile.coins += purchase.coins
	BadgeAndCodexService.checkCoins(profile, player)
	if purchase.purified > 0 then
		profile.purifiedTotal += purchase.purified
		BadgeAndCodexService.checkPurified(profile, player)
		for _, key in ipairs(purchase.purifiedKeys or {}) do
			BadgeAndCodexService.record(profile, player, key, true)
		end
		-- Receipt xác nhận sau nửa đêm không cộng lại nhiệm vụ của hôm qua.
		if purchase.questDay == profile.dailyQuestDay then
			profile.dailyQuestProgress = math.min(GameConfig.DAILY_QUEST_GOAL, profile.dailyQuestProgress + purchase.purified)
		end
	end
end

-- Một snapshot bất biến cho mọi lần retry, kể cả khi lần ghi trước bị mất phản hồi.
local function commit(session: Session): boolean
	local store = dataStore
	local pending = session.pending
	if not store or not pending then
		return false
	end
	local profile = session.profile
	local snapshot = pending.snapshot
	local purchase = pending.purchase
	local key = "u_" .. tostring(session.userId)
	local conflict: StoredProfile? = nil
	local ok, saved = retry(function()
		return store:UpdateAsync(key, function(old: unknown)
			conflict = nil
			local current = decode(old)
			if not current then
				return nil
			end
			if current.writeId == snapshot.writeId then
				return current
			end
			-- Server khác đã ghi sau lần load. Không ghi đè dữ liệu của phiên mới.
			if current.writeId ~= profile.writeId or (purchase and current.processedReceipts[purchase.id]) then
				conflict = current
				return nil
			end
			return snapshot
		end)
	end)
	if ok and conflict then
		session.conflict = conflict
		return false
	end
	if not ok or saved == nil then
		warn("[DataProfileService] Unconfirmed write", key)
		return false
	end
	profile.writeId = snapshot.writeId
	session.pending = nil
	if purchase then
		local player = session.player
		local before = profile.coins
		creditPurchase(profile, purchase, player)
		if player then
			TelemetryService.economy(player, purchase.coins, before + purchase.coins, "DevProduct")
			TelemetryService.economy(player, profile.coins - before - purchase.coins, profile.coins, "Codex")
			syncLeaderstats(player, profile)
			if purchase.apply then
				purchase.apply()
			end
		end
	end
	return true
end

-- Chỉ lưu dấu của giao dịch đã được ghi cùng phần thưởng. Không bỏ ID cũ nếu kho lưu trữ lỗi.
-- Chạy dưới khóa ghi của phiên, ngoài callback UpdateAsync của profile.
local function checkArchive(session: Session, id: string): (boolean, boolean)
	local order = session.profile.receiptOrder
	if #order < RECEIPT_LIMIT then
		return true, false
	end
	local oldest = order[1]
	local ok, duplicate = retry(function()
		local archive = DataStoreService:GetDataStore("HauntedAuction_Receipts_v1", tostring(session.userId))
		local options = Instance.new("DataStoreGetOptions")
		options.UseCache = false
		if archive:GetAsync(id, options) == true then
			return true
		end
		archive:SetAsync(oldest, true)
		return false
	end)
	return ok, duplicate == true
end

local function write(session: Session, request: PurchaseRequest?): (boolean, boolean)
	local userId = session.userId
	if session.memoryOnly then
		dirtyFlags[userId] = false
		return request == nil, false
	end
	if session.pending and not commit(session) then
		return false, false
	end
	local profile = session.profile
	local purchase: Purchase? = nil
	if request then
		if profile.processedReceipts[request.id] then
			return true, false
		end
		local checked, duplicate = checkArchive(session, request.id)
		if not checked or duplicate then
			return checked and duplicate, false
		end
		local player = session.player
		if not player or not DataProfileService.isReady(player) then
			return false, false
		end
		refreshQuestDay(profile)
		local reward: Purchase = { id = request.id, coins = request.coins, purified = 0, questDay = profile.dailyQuestDay }
		local prepare = request.prepare
		if prepare then
			reward.purified, reward.apply, reward.purifiedKeys = prepare(player)
			-- Món cuối có thể đã bán trong lúc mở cửa sổ mua. Không xác nhận receipt rỗng.
			if reward.purified == 0 then
				return false, false
			end
		end
		purchase = reward
	elseif not dirtyFlags[userId] then
		return true, false
	end
	local snapshot = assert(decode(profile), "Invalid profile snapshot")
	snapshot.writeId = HttpService:GenerateGUID(false)
	if purchase then
		creditPurchase(snapshot, purchase, nil)
	end
	session.pending = { snapshot = snapshot, purchase = purchase }
	-- Thay đổi phát sinh khi UpdateAsync yield sẽ đánh dấu bẩn lại.
	dirtyFlags[userId] = false
	local saved = commit(session)
	return saved, saved and purchase ~= nil
end

local function flush(session: Session, request: PurchaseRequest?): (boolean, boolean)
	local userId = session.userId
	while session.writing do
		RunService.Heartbeat:Wait()
	end
	if sessions[userId] ~= session then
		return request == nil, false
	end
	session.writing = true
	local ok, saved, fresh = pcall(write, session, request)
	session.writing = false
	local conflict = session.conflict
	if conflict then
		-- Không tiếp tục chơi hoặc thử ghi lại snapshot đã lỗi thời.
		warn("[DataProfileService] Stale session, newer data preserved", userId)
		sessions[userId] = nil
		dirtyFlags[userId] = nil
		local player = session.player
		if player and player.Parent == Players then
			player:Kick(Localization.t(Localization.detectLang(player.LocaleId), "profile_conflict"))
		end
		return request ~= nil and conflict.processedReceipts[request.id] == true, false
	end
	if not ok or not saved then
		dirtyFlags[userId] = true
		if not ok then
			warn("[DataProfileService] Save error", userId, saved)
		end
		return false, false
	end
	return true, fresh
end

function DataProfileService.isPurifying(player: Player): boolean
	local session = sessions[player.UserId]
	local pending = session and session.pending
	local purchase = pending and pending.purchase
	return purchase ~= nil and purchase.apply ~= nil
end

function DataProfileService.processReceipt(player: Player, id: string, coins: number, prepare: ((Player) -> (number, () -> (), { string }))?): (boolean, boolean)
	-- MarketplaceService có thể chuyển receipt trước khi GetAsync hoàn tất.
	local deadline = os.clock() + 25
	while not DataProfileService.isReady(player) do
		if player.Parent ~= Players or closeDeadline or os.clock() >= deadline then
			return false, false
		end
		RunService.Heartbeat:Wait()
	end
	if id == "" or not SecurityGuard.isInteger(coins) then
		return false, false
	end
	return flush(sessions[player.UserId], { id = id, coins = coins, prepare = prepare })
end

function DataProfileService.savePlayer(userId: number): boolean
	local session = sessions[userId]
	if not session then
		return true
	end
	local saved = flush(session, nil)
	if saved and not session.active and sessions[userId] == session and not dirtyFlags[userId] then
		sessions[userId] = nil
		dirtyFlags[userId] = nil
	end
	return saved
end

function DataProfileService.cleanupPlayer(player: Player)
	TelemetryService.flush(player)
	local session = sessions[player.UserId]
	if session and session.player == player then
		session.active = false
		session.bidHold = 0
		session.player = nil
		-- Khi lưu thất bại chỉ giữ dữ liệu chờ ghi, bỏ closure giữ Player và cổ vật.
		local purchase = session.pending and session.pending.purchase
		if purchase then
			purchase.apply = nil
		end
		DataProfileService.savePlayer(player.UserId)
	end
end

function DataProfileService.autosave()
	for userId, dirty in pairs(dirtyFlags) do
		if dirty and not sessions[userId].writing then
			task.defer(DataProfileService.savePlayer, userId)
		end
	end
end

function DataProfileService.saveAllActive()
	for _, player in ipairs(Players:GetPlayers()) do
		TelemetryService.flush(player)
	end
	local deadline = os.clock() + 28
	closeDeadline = deadline
	local retryAt: { [number]: number } = {}
	repeat
		local remaining = 0
		for userId, session in pairs(sessions) do
			if dirtyFlags[userId] or session.pending or session.writing then
				remaining += 1
				if not session.writing and os.clock() >= (retryAt[userId] or 0) then
					retryAt[userId] = os.clock() + 2
					task.defer(DataProfileService.savePlayer, userId)
				end
			end
		end
		if remaining == 0 then
			return
		end
		RunService.Heartbeat:Wait()
	until os.clock() >= deadline
	for userId, session in pairs(sessions) do
		if dirtyFlags[userId] or session.pending or session.writing then
			warn("[DataProfileService] Shutdown save incomplete", userId)
		end
	end
end

return DataProfileService
