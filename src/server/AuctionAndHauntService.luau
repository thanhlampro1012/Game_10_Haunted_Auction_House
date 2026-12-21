--!strict
-- src/server/AuctionAndHauntService.luau
-- Vòng lặp chính: Ban Ngày Soi UV & Đấu giá cùng AI Bot -> Ban Đêm Ma Ám Phong Ấn/Bán Tháo -> Bình Minh trả thưởng

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local Localization = require(Shared:WaitForChild("Localization"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))

local DataProfileService = require(script.Parent:WaitForChild("DataProfileService"))
local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local MonetizationService = require(script.Parent:WaitForChild("MonetizationService"))

type DayNightPhase = GameTypes.DayNightPhase
type RelicItem = GameTypes.RelicItem
type RelicRarity = GameTypes.RelicRarity
type AuctionVault = GameTypes.AuctionVault
type GallerySummary = GameTypes.GallerySummary
type StatePayload = GameTypes.StatePayload

export type RemotesBundle = {
	stateSync: RemoteEvent,
	toastNotify: RemoteEvent,
}

local AuctionAndHauntService = {}

local mapRef: Folder? = nil
local remotesRef: RemotesBundle? = nil

local phase: DayNightPhase = "PEEK"
local phaseTimer: number = GameConfig.DAY_PEEK_SEC
local roundNumber = 1
local moon = GameConfig.BLOOD_MOON
local sealSerial = 0
local winSerial = 0
local lastAuctionWinner: GameTypes.VaultWinEffect? = nil

local grandGala = false
local function isGrandGala(): boolean
	if roundNumber % GameConfig.GRAND_GALA_INTERVAL == 0 then
		return true
	end
	local wday = (math.floor(os.time() / 86400) + 4) % 7
	return wday == 5 or wday == 6 or wday == 0
end

local function bloodMoonRound(): boolean
	return roundNumber % moon.interval == 0
end

local function isBloodMoon(): boolean
	return phase == "NIGHT_HAUNT" and bloodMoonRound()
end

local function sealRewards(): (number, number)
	if isBloodMoon() then
		return moon.incomeMult, moon.sealBonus
	end
	return GameConfig.PURIFY_INCOME_MULT, GameConfig.SEAL_BONUS
end

local activeVaultIndex = 1
local bidExtensions = 0
local MAX_BID_EXTENSIONS = 2
local EXTENSION_SECONDS = 2
local vaults: { AuctionVault } = {}

local playerRelics: { [number]: { RelicItem } } = {}
local playerSanity: { [number]: number } = {}
local bloodMoonSurvivors: { [number]: boolean } = {}
local playerGallerySlot: { [number]: number } = {}
local playerLang: { [number]: "en" | "vi" } = {}

local introThrough: { [number]: number } = {}
local botBidCooldown = 2.0
local botBidCount = 0
local counteredPlayer = false
-- nil: chưa tham gia, true: đang theo, false: đã rút khỏi lô.
local participating: { [number]: boolean } = {}
local bidReactions: { GameTypes.BotReaction }? = nil
local reactionTime = 0
local incomeTickAccum = 0.0
local incomeTick = 0
local syncTickAccum = 0.0
local relicSeq = 0
local lastHauntMsgEn = Localization.t("en", "no_haunts")
local lastHauntMsgVi = Localization.t("vi", "no_haunts")

local rng = Random.new()

local function getPlayerLang(player: Player): "en" | "vi"
	return playerLang[player.UserId] or "en"
end

AuctionAndHauntService.getLanguage = getPlayerLang

local function notify(player: Player, enMsg: string, viMsg: string)
	if not remotesRef then
		return
	end
	local msg = if getPlayerLang(player) == "vi" then viMsg else enMsg
	remotesRef.toastNotify:FireClient(player, msg)
end

local function broadcastToast(enMsg: string, viMsg: string)
	for _, plr in ipairs(Players:GetPlayers()) do
		notify(plr, enMsg, viMsg)
	end
end

-- Dùng cùng dữ liệu thu nhập cho manh mối UV và cổ vật được trao.
local catalogByKey: { [string]: { income: number, color: { number }, rarity: string } } = {}
local cursedCatalog: { { nameKey: string, rarity: string, baseValue: number, income: number, color: { number } } } = {}
local mythicCatalog: { { nameKey: string, rarity: string, baseValue: number, income: number, color: { number } } } = {}
for _, item in ipairs(GameConfig.RELIC_CATALOG) do
	catalogByKey[item.nameKey] = { income = item.income, color = item.color, rarity = item.rarity }
	if item.rarity == "CURSED" then
		table.insert(cursedCatalog, item)
	end
	if item.collection == "MYTHIC" then
		table.insert(mythicCatalog, item)
	end
end

local function rollMutation(): GameTypes.RelicMutation
	local boost = if bloodMoonRound() or grandGala then 2 else 1
	local muts = GameConfig.MUTATIONS
	local wNone = muts.NONE.weight
	local wGilded = muts.GILDED.weight * boost
	local wSpectral = muts.SPECTRAL.weight * boost
	local wBlood = muts.BLOODFORGED.weight * boost
	local total = wNone + wGilded + wSpectral + wBlood
	local roll = rng:NextNumber() * total
	if roll < wBlood then
		return "BLOODFORGED"
	elseif roll < wBlood + wSpectral then
		return "SPECTRAL"
	elseif roll < wBlood + wSpectral + wGilded then
		return "GILDED"
	end
	return "NONE"
end

local function mutationPrefix(mutation: GameTypes.RelicMutation, lang: Localization.Lang): string
	if mutation == "NONE" then
		return ""
	end
	return "[" .. Localization.t(lang, "mut_" .. mutation) .. "] "
end

local function makeUvClue(vault: AuctionVault, level: number, lang: Localization.Lang): string
	local cursed = vault.trueRarity == "CURSED"
	local rare = vault.trueRarity == "RARE"
	if level < 2 then
		-- Nhiễu cố định theo lô để soi lại và StateSync không đổi kết quả.
		local noisy = vault.uvNoise < (if level == 0 then 0.30 else 0.12)
		local key = if cursed then "uv_cold" elseif rare then "uv_glint" else "uv_dust"
		return Localization.t(lang, if noisy then key .. "_noise" else key)
	end

	local width = if level == 2 then 100 elseif level == 5 then 25 else 50
	local low = math.floor(vault.baseValue / width) * width
	if level < 4 then
		local key = if cursed then "uv_warning" else "uv_estimate"
		return string.format(Localization.t(lang, key), low, low + width)
	end

	local rarityKey = if cursed then "uv_cursed" elseif rare then "uv_rare" else "uv_normal"
	local mult = GameConfig.mutationMult(vault.mutation)
	local income = math.floor(catalogByKey[vault.relicNameKey].income * mult)
	local margin = if level == 4 then 2 else 1
	return mutationPrefix(vault.mutation, lang) .. string.format(Localization.t(lang, "uv_detail"), Localization.t(lang, rarityKey),
		math.max(0, income - margin), income + margin, low, low + width)
end

local function rollNewVaults()
	vaults = {}
	grandGala = isGrandGala()
	for vIdx = 1, 3 do
		local entry = GameConfig.RELIC_CATALOG[rng:NextInteger(1, #GameConfig.RELIC_CATALOG)]
		if vIdx == 3 and grandGala and #mythicCatalog > 0 then
			entry = mythicCatalog[rng:NextInteger(1, #mythicCatalog)]
		elseif vIdx == 3 and entry.rarity ~= "CURSED" and #cursedCatalog > 0 then
			entry = cursedCatalog[rng:NextInteger(1, #cursedCatalog)]
		end
		local mutation = rollMutation()
		local mutMult = GameConfig.mutationMult(mutation)
		local baseValue = math.floor(entry.baseValue * mutMult)
		local startBid = math.floor(baseValue * 0.45)
		table.insert(vaults, {
			vaultIndex = vIdx,
			labelKey = "vault_" .. tostring(vIdx),
			uvNoise = rng:NextNumber(),
			trueRarity = entry.rarity :: RelicRarity,
			mutation = mutation,
			relicNameKey = entry.nameKey,
			baseValue = baseValue,
			startingBid = startBid,
			currentBid = startBid,
			highestBidderId = 0,
			leaderIsBot = false,
			highestBidderName = "-",
			peekedBy = {},
		} :: AuctionVault)
	end
	activeVaultIndex = 1
end

local function assignGallerySlot(userId: number)
	if playerGallerySlot[userId] then
		return
	end
	local used: { [number]: boolean } = {}
	for _, slot in pairs(playerGallerySlot) do
		used[slot] = true
	end
	for candidate = 1, GameConfig.GALLERY_SLOTS do
		if not used[candidate] then
			playerGallerySlot[userId] = candidate
			return
		end
	end
	-- Hết chỗ trưng bày, người chơi vẫn nhận thu nhập và chờ ô trống.
end

local function updateGalleryVisuals()
	if not mapRef then
		return
	end
	for gSlot = 1, GameConfig.GALLERY_SLOTS do
		local ownerId: number? = nil
		for uid, sIdx in pairs(playerGallerySlot) do
			if sIdx == gSlot then
				ownerId = uid
				break
			end
		end
		local list = if ownerId then (playerRelics[ownerId] or {}) else {}
		for pSlot = 1, 3 do
			local orb = mapRef:FindFirstChild("RelicOrb_" .. tostring(gSlot) .. "_" .. tostring(pSlot))
			if orb and orb:IsA("BasePart") then
				local found: RelicItem? = nil
				for _, rel in ipairs(list) do
					if rel.pedestalIndex == pSlot and not rel.sold then
						found = rel
						break
					end
				end
				if found then
					local state = if found.purified then "PURIFIED" else found.rarity
					orb:SetAttribute("RelicKey", found.nameKey)
					orb:SetAttribute("RelicState", state)
					orb:SetAttribute("RelicMutation", found.mutation or "NONE")
					orb.Transparency = 0.08
					if state == "CURSED" then
						orb.Color = Color3.fromRGB(163, 67, 255)
					elseif state == "PURIFIED" then
						orb.Color = Color3.fromRGB(63, 236, 191)
					else
						orb.Color = Color3.fromRGB(found.colorRgb[1], found.colorRgb[2], found.colorRgb[3])
					end
				else
					orb:SetAttribute("RelicKey", nil)
					orb:SetAttribute("RelicState", nil)
					orb:SetAttribute("RelicMutation", nil)
					orb.Transparency = 0.85
					orb.Color = Color3.fromRGB(100, 116, 139)
				end
			end
		end
	end
end

local function computePassiveIncome(player: Player): number
	local profile = DataProfileService.get(player)
	local pedestalMult = 1.0 + (profile.upgrades.vip_pedestal or 0) * 0.2
	local vipMult = if MonetizationService.hasGamepass(player, "vip_collector") then 1.35 else 1.0
	local prestigeMult = DataProfileService.prestigeMultiplier(player)
	local total = 0
	for _, rel in ipairs(playerRelics[player.UserId] or {}) do
		if not rel.sold then
			total += rel.incomePerSec
		end
	end
	return math.floor(total * pedestalMult * vipMult * prestigeMult)
end

-- Không thanh lý tự động cổ vật đã thanh tẩy hoặc có đột biến.
local function replacementIndex(list: { RelicItem }): number?
	local worst: number? = nil
	local score = math.huge
	for idx, item in ipairs(list) do
		if not item.purified and item.mutation == "NONE" then
			local value = item.incomePerSec * 100 + item.baseValue
			if value < score then
				worst, score = idx, value
			end
		end
	end
	return worst
end

local function hasAuctionSpace(player: Player): boolean
	local list = playerRelics[player.UserId]
	if list and (#list < GameConfig.MAX_RELICS_PER_PLAYER or replacementIndex(list)) then
		return true
	end
	notify(player, Localization.t("en", "gallery_protected"), Localization.t("vi", "gallery_protected"))
	return false
end

local function grantRelicToPlayer(player: Player, vault: AuctionVault, paidBid: number, rebate: number, scanned: boolean)
	local list = playerRelics[player.UserId]
	if not list then
		list = {}
		playerRelics[player.UserId] = list
	end
	-- Nếu đầy 3 bệ, ưu tiên giữ món Thanh Tẩy / Đột biến / Thu nhập cao nhất
	local occupied: { [number]: boolean } = {}
	for _, existing in ipairs(list) do
		if not existing.sold then
			occupied[existing.pedestalIndex] = true
		end
	end
	local freeSlot = 0
	for slot = 1, GameConfig.MAX_RELICS_PER_PLAYER do
		if not occupied[slot] then
			freeSlot = slot
			break
		end
	end
	if freeSlot == 0 then
		local worstIdx = replacementIndex(list)
		if not worstIdx then
			return
		end
		local dropped = list[worstIdx]
		if dropped then
			local sellBonus = math.floor(dropped.baseValue * 0.6)
			local doublePass = MonetizationService.hasGamepass(player, "double_coins")
			local credited = if doublePass then sellBonus * 2 else sellBonus
			DataProfileService.addCoins(player, sellBonus, doublePass, "QuickSale")
			notify(
				player,
				string.format(Localization.t("en", "auto_replaced"), Localization.t("en", dropped.nameKey), credited),
				string.format(Localization.t("vi", "auto_replaced"), Localization.t("vi", dropped.nameKey), credited)
			)
			freeSlot = dropped.pedestalIndex
			table.remove(list, worstIdx)
		else
			freeSlot = 1
		end
	end

	relicSeq += 1
	local catalogMatch = catalogByKey[vault.relicNameKey]
	local mutation = vault.mutation or "NONE"
	local mutIncome = math.max(1, math.floor(catalogMatch.income * GameConfig.mutationMult(mutation)))
	local newRelic: RelicItem = {
		id = "rel_" .. tostring(relicSeq),
		nameKey = vault.relicNameKey,
		rarity = vault.trueRarity,
		mutation = mutation,
		baseValue = vault.baseValue,
		incomePerSec = mutIncome,
		curseLevel = if vault.trueRarity == "CURSED" then (if scanned then 5 else 20) else 0,
		pedestalIndex = freeSlot,
		purified = false,
		sold = false,
		colorRgb = catalogMatch.color,
	}
	table.insert(list, newRelic)
	local slot = playerGallerySlot[player.UserId]
	if slot then
		winSerial += 1
		lastAuctionWinner = { serial = winSerial, vaultIndex = vault.vaultIndex, galleryIndex = slot }
	end
	DataProfileService.recordAuctionWin(player)
	DataProfileService.recordRelic(player, newRelic.nameKey, false)
	DataProfileService.saveGallery(player, list)
	local vaultEn = Localization.t("en", vault.labelKey)
	local vaultVi = Localization.t("vi", vault.labelKey)
	if rebate > 0 then
		notify(
			player,
			string.format(Localization.t("en", "vault_won_rebate"), vaultEn, paidBid, rebate, Localization.t("en", newRelic.nameKey), freeSlot),
			string.format(Localization.t("vi", "vault_won_rebate"), vaultVi, paidBid, rebate, Localization.t("vi", newRelic.nameKey), freeSlot)
		)
	else
		notify(
			player,
			string.format(Localization.t("en", "vault_won"), vaultEn, paidBid, Localization.t("en", newRelic.nameKey), freeSlot),
			string.format(Localization.t("vi", "vault_won"), vaultVi, paidBid, Localization.t("vi", newRelic.nameKey), freeSlot)
		)
	end
	updateGalleryVisuals()
end

local function resolveCurrentVaultWinner()
	local v = vaults[activeVaultIndex]
	if not v then
		return
	end
	if v.highestBidderId ~= 0 and not v.leaderIsBot then
		local winner = Players:GetPlayerByUserId(v.highestBidderId)
		if winner and DataProfileService.isReady(winner) then
			DataProfileService.releaseBid(winner.UserId)
			if not hasAuctionSpace(winner) then
				return
			end
			local scanned = v.peekedBy[winner.UserId] == true
			local rebate = 0
			if scanned then
				local uvLvl = DataProfileService.get(winner).upgrades.uv_lens or 0
				rebate = math.floor(v.currentBid * GameConfig.uvRebateRatio(uvLvl))
			end
			local finalCost = math.max(1, v.currentBid - rebate)
			if DataProfileService.spendCoins(winner, finalCost, "Auction") then
				grantRelicToPlayer(winner, v, finalCost, rebate, scanned)
			else
				notify(winner, Localization.t("en", "bid_settle_failed"), Localization.t("vi", "bid_settle_failed"))
			end
		end
	elseif v.leaderIsBot then
		local vaultEn = Localization.t("en", v.labelKey)
		local vaultVi = Localization.t("vi", v.labelKey)
		broadcastToast(
			string.format(Localization.t("en", "bot_won"), v.highestBidderName, vaultEn, v.currentBid),
			string.format(Localization.t("vi", "bot_won"), v.highestBidderName, vaultVi, v.currentBid)
		)
	end
end

local function buildGallerySummaries(): { GallerySummary }
	local summaries: { GallerySummary } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local slot = playerGallerySlot[plr.UserId]
		if not slot or not DataProfileService.isReady(plr) then
			continue
		end
		local list = playerRelics[plr.UserId] or {}
		local haunted = 0
		for _, rel in ipairs(list) do
			if rel.rarity == "CURSED" and not rel.purified and not rel.sold then
				haunted += 1
			end
		end
		table.insert(summaries, {
			ownerId = plr.UserId,
			ownerName = plr.DisplayName,
			slotIndex = slot,
			passiveIncome = computePassiveIncome(plr),
			relicCount = #list,
			hauntedCount = haunted,
			rebirths = DataProfileService.get(plr).rebirths,
		})
	end
	return summaries
end

local function lotDescription(v: AuctionVault, lang: Localization.Lang): string
	local rarity = if v.trueRarity == "CURSED" then "uv_cursed" elseif v.trueRarity == "RARE" then "uv_rare" else "uv_normal"
	local income = math.max(1, math.floor(catalogByKey[v.relicNameKey].income * GameConfig.mutationMult(v.mutation)))
	return mutationPrefix(v.mutation, lang) .. string.format(Localization.t(lang, "bid_item"), Localization.t(lang, v.relicNameKey),
		Localization.t(lang, rarity), income)
end

local function buildSanitizedVaultsForPlayer(player: Player, autoUv: boolean, level: number): { GameTypes.VaultSnapshot }
	local out: { GameTypes.VaultSnapshot } = {}
	local products = MonetizationConfig.DEV_PRODUCTS
	local sellsCoins = products.coin_pack_s.assetId > 0 or products.coin_pack_l.assetId > 0
	local lockedKey = if phase == "PEEK" then "uv_locked" else "uv_missed"
	for _, v in ipairs(vaults) do
		-- Áp dụng ngay ở lần sync đầu pha, kể cả khi cache GamePass vừa tải xong.
		if phase == "PEEK" and autoUv then
			v.peekedBy[player.UserId] = true
		end
		local scanned = v.peekedBy[player.UserId] == true
		local revealed = scanned or phase == "SETTLEMENT"
		-- Kho đã được chốt từ đầu vòng. Cho xem đúng món trước khi dùng Xu có thể mua bằng Robux.
		local showLot = sellsCoins and phase == "BIDDING" and v.vaultIndex == activeVaultIndex
		table.insert(out, {
			vaultIndex = v.vaultIndex,
			labelKey = v.labelKey,
			scanned = scanned,
			clueTextEn = if showLot then lotDescription(v, "en") elseif revealed then makeUvClue(v, level, "en") else Localization.t("en", lockedKey),
			clueTextVi = if showLot then lotDescription(v, "vi") elseif revealed then makeUvClue(v, level, "vi") else Localization.t("vi", lockedKey),
			currentBid = v.currentBid,
			highestBidderId = v.highestBidderId,
			highestBidderName = v.highestBidderName,
			leaderIsBot = v.leaderIsBot,
			mutation = if revealed or showLot then v.mutation else nil,
		} :: GameTypes.VaultSnapshot)
	end
	return out
end

local function syncPlayerState(player: Player, sealEffect: GameTypes.SealEffect?, summaries: { GallerySummary }?)
	if not remotesRef or not DataProfileService.isReady(player) then
		return
	end
	local prof = DataProfileService.get(player)
	local autoUv = MonetizationService.hasGamepass(player, "auto_uv")
	local uvLevel = math.clamp(prof.upgrades.uv_lens or 0, 0, 5)
	local visibleVaults = buildSanitizedVaultsForPlayer(player, autoUv, uvLevel)
	if phase == "PEEK" and autoUv and prof.onboardingStep == 1 then
		DataProfileService.advanceOnboarding(player, 1)
	end
	local payload: StatePayload = {
		phase = phase,
		phaseTimer = math.max(0, math.ceil(phaseTimer)),
		roundNumber = roundNumber,
		isBloodMoon = isBloodMoon(),
		isGrandGala = grandGala,
		sealEffect = sealEffect,
		lastAuctionWinner = lastAuctionWinner,
		activeVaultIndex = activeVaultIndex,
		bidReactions = if phase == "BIDDING" then bidReactions else nil,
		vaults = visibleVaults,
		galleries = summaries or buildGallerySummaries(),
		playerData = {
			onboardingStep = prof.onboardingStep,
			codexUnlocked = prof.codexUnlocked,
			codexRewards = prof.codexRewards,
			achievements = prof.achievements,
			coins = prof.coins,
			availableCoins = DataProfileService.availableCoins(player),
			wins = prof.wins,
			purifiedTotal = prof.purifiedTotal,
			streak = prof.streak,
			sanity = math.floor(playerSanity[player.UserId] or GameConfig.STARTING_SANITY),
			passiveIncome = computePassiveIncome(player),
			relics = playerRelics[player.UserId] or {},
			upgrades = prof.upgrades,
			dailyClaimed = prof.lastDailyDay,
			dailyClaimedToday = prof.lastDailyDay == prof.dailyQuestDay,
			dailyQuestProgress = prof.dailyQuestProgress,
			dailyQuestGoal = GameConfig.DAILY_QUEST_GOAL,
			dailyQuestClaimed = prof.dailyQuestClaimed,
			weeklyQuestProgress = prof.weeklyQuestProgress,
			weeklyQuestGoal = GameConfig.WEEKLY_QUEST_GOAL,
			weeklyQuestClaimed = prof.weeklyQuestClaimed,
			seasonWeek = prof.seasonWeek,
			seasonHoursLeft = math.ceil((604800 - os.time() % 604800) / 3600),
			seasonPurified = prof.seasonPurified,
			rebirths = prof.rebirths,
			rebirthCost = GameConfig.rebirthCost(prof.rebirths),
			rebirthQuote = DataProfileService.rebirthQuote(player),
			prestigeMult = DataProfileService.prestigeMultiplier(player),
			museumTrophies = prof.museumTrophies,
			museumBonusPct = #prof.museumTrophies * math.floor(GameConfig.MUSEUM_BONUS_PER_TROPHY * 100),
			unlockedSkins = prof.unlockedSkins,
			equippedSkin = prof.equippedSkin,
			vipPass = MonetizationService.hasGamepass(player, "vip_collector"),
			doubleCoins = MonetizationService.hasGamepass(player, "double_coins"),
			autoUvPass = autoUv,
		},
		topHauntMessageEn = lastHauntMsgEn,
		topHauntMessageVi = lastHauntMsgVi,
	}
	remotesRef.stateSync:FireClient(player, payload)
end

AuctionAndHauntService.syncPlayer = syncPlayerState

local function syncAllPlayers(sealEffect: GameTypes.SealEffect?)
	local summaries = buildGallerySummaries()
	for _, plr in ipairs(Players:GetPlayers()) do
		syncPlayerState(plr, sealEffect, summaries)
	end
	lastAuctionWinner = nil
end

function AuctionAndHauntService.isTradeOpen(): boolean
	return phase ~= "NIGHT_HAUNT"
end

function AuctionAndHauntService.tradeInventory(player: Player): { RelicItem }?
	return playerRelics[player.UserId]
end

-- Chỉ cập nhật vật phẩm hiển thị sau quyết định chung của hai profile.
function AuctionAndHauntService.commitTrade(
	a: Player, b: Player, itemsA: { RelicItem }, itemsB: { RelicItem }, giveA: number, giveB: number
): boolean
	if not DataProfileService.isReady(a) or not DataProfileService.isReady(b) then
		return false
	end
	local started = incomeTick
	local incomeA, incomeB = computePassiveIncome(a), computePassiveIncome(b)
	-- Heartbeat bỏ qua hai profile đang khóa. Bù đúng số nhịp theo Gallery trước khi đổi.
	local function restoreIncome()
		local missed = incomeTick - started
		if missed > 0 and DataProfileService.isReady(a) then
			DataProfileService.addCoins(a, incomeA * missed, false, "Passive")
		end
		if missed > 0 and DataProfileService.isReady(b) then
			DataProfileService.addCoins(b, incomeB * missed, false, "Passive")
		end
	end
	if not AuctionAndHauntService.isTradeOpen() or not DataProfileService.commitTradeBalances(a, b, giveA, giveB, {
		itemsA = itemsA, itemsB = itemsB, allowed = AuctionAndHauntService.isTradeOpen,
	}) then
		restoreIncome()
		return false
	end
	restoreIncome()
	local function deliver(player: Player, items: { RelicItem })
		if not DataProfileService.isReady(player) then
			return
		end
		playerRelics[player.UserId] = items
		for _, item in ipairs(items) do
			DataProfileService.recordRelic(player, item.nameKey, item.purified)
		end
		DataProfileService.saveGallery(player, items)
	end
	deliver(a, itemsA)
	deliver(b, itemsB)
	updateGalleryVisuals()
	syncAllPlayers()
	return true
end

function AuctionAndHauntService.init(mapFolder: Folder, remotes: RemotesBundle)
	mapRef = mapFolder
	remotesRef = remotes
	rollNewVaults()
	MapBuilder.setPhaseLighting(false)
end

function AuctionAndHauntService.onPlayerAdded(player: Player)
	playerLang[player.UserId] = Localization.detectLang(player.LocaleId)
	-- Vào sau khi đấu giá kết thúc thì tính từ vòng đấu tiếp theo.
	local firstRound = if phase == "NIGHT_HAUNT" or phase == "SETTLEMENT" then roundNumber + 1 else roundNumber
	introThrough[player.UserId] = firstRound + GameConfig.AI_INTRO.rounds - 1
	playerRelics[player.UserId] = {}
	playerSanity[player.UserId] = GameConfig.STARTING_SANITY
	assignGallerySlot(player.UserId)
	local prof = DataProfileService.get(player)
	if #prof.savedGallery > 0 then
		for _, saved in ipairs(prof.savedGallery) do
			local match = catalogByKey[saved.nameKey]
			if match then
				relicSeq += 1
				table.insert(playerRelics[player.UserId], {
					id = "rel_" .. tostring(relicSeq),
					nameKey = saved.nameKey,
					rarity = saved.rarity,
					mutation = saved.mutation or "NONE",
					baseValue = saved.baseValue,
					incomePerSec = saved.incomePerSec,
					curseLevel = if saved.rarity == "CURSED" and not saved.purified then saved.curseLevel else 0,
					pedestalIndex = saved.pedestalIndex,
					purified = saved.purified,
					sold = false,
					colorRgb = match.color,
				} :: RelicItem)
			end
		end
	elseif not prof.starterRelicGranted then
		prof.starterRelicGranted = true
		relicSeq += 1
		table.insert(playerRelics[player.UserId], {
			id = "rel_" .. tostring(relicSeq),
			nameKey = "relic_doll",
			rarity = "CURSED",
			mutation = "NONE",
			baseValue = 280,
			incomePerSec = 10,
			curseLevel = 15,
			pedestalIndex = 1,
			purified = false,
			sold = false,
			colorRgb = { 226, 232, 240 },
		} :: RelicItem)
		DataProfileService.recordRelic(player, "relic_doll", false)
		DataProfileService.saveGallery(player, playerRelics[player.UserId])
	end
	updateGalleryVisuals()
	syncPlayerState(player)
end

function AuctionAndHauntService.onPlayerRemoving(userId: number)
	DataProfileService.releaseBid(userId)
	for index, vault in ipairs(vaults) do
		vault.peekedBy[userId] = nil
		if not vault.leaderIsBot and vault.highestBidderId == userId then
			vault.highestBidderId = 0
			vault.highestBidderName = "-"
			if phase == "BIDDING" and index == activeVaultIndex then
				vault.currentBid = vault.startingBid
				participating = {}
				botBidCooldown = 1.2
			end
		end
	end
	introThrough[userId] = nil
	playerRelics[userId] = nil
	playerSanity[userId] = nil
	bloodMoonSurvivors[userId] = nil
	local freedSlot = playerGallerySlot[userId]
	playerGallerySlot[userId] = nil
	playerLang[userId] = nil
	if freedSlot then
		for _, player in ipairs(Players:GetPlayers()) do
			local id = player.UserId
			if playerRelics[id] and not playerGallerySlot[id] then
				playerGallerySlot[id] = freedSlot
				break
			end
		end
	end
	updateGalleryVisuals()
end

function AuctionAndHauntService.setLanguage(player: Player, lang: "en" | "vi")
	playerLang[player.UserId] = lang
	syncPlayerState(player)
end

function AuctionAndHauntService.handlePeekVault(player: Player, vaultIndex: number)
	local v = vaults[vaultIndex]
	if phase ~= "PEEK" or not v then
		return
	end
	v.peekedBy[player.UserId] = true
	DataProfileService.advanceOnboarding(player, 1)
	notify(
		player,
		string.format(Localization.t("en", "uv_done"), Localization.t("en", v.labelKey)),
		string.format(Localization.t("vi", "uv_done"), Localization.t("vi", v.labelKey))
	)
	syncPlayerState(player)
end

local function isIntroAuction(): boolean
	-- Chỉ giảm độ khó khi toàn bộ người chơi sẵn sàng trong phòng đều đang ở vòng nhập môn.
	local readyCount = 0
	for _, plr in ipairs(Players:GetPlayers()) do
		if DataProfileService.isReady(plr) then
			readyCount += 1
			local lastRound = introThrough[plr.UserId]
			if not lastRound or roundNumber > lastRound then
				return false
			end
		end
	end
	if readyCount > 0 then
		return true
	end
	return roundNumber <= GameConfig.AI_INTRO.rounds
end

local function botLimit(bot: GameConfig.AuctionBot, vault: AuctionVault, intro: boolean): number
	local limit = math.floor(vault.baseValue * bot.maxRatio)
	if bot.style == "bargain" then
		limit = math.min(limit, vault.baseValue - 1)
	elseif bot.style == "bluffer" and vault.trueRarity ~= "NORMAL" then
		limit = math.min(limit, vault.baseValue)
	end
	if intro then
		local rules = GameConfig.AI_INTRO
		limit = math.min(limit, math.floor(vault.baseValue * rules.maxRatio),
			vault.startingBid + rules.maxBids * GameConfig.BID_INCREMENTS[1])
	end
	return limit
end

local function trackBidders(vault: AuctionVault, previousWasPlayer: boolean)
	local intro = isIntroAuction()
	local reactions: { GameTypes.BotReaction } = {}
	for _, bot in ipairs(GameConfig.AI_BOTS) do
		if vault.leaderIsBot and vault.highestBidderId == bot.id then
			botBidCount += 1
			counteredPlayer = counteredPlayer or previousWasPlayer
			local key = bot.bidKey
			if participating[bot.id] then
				key = bot.returnKey or key
			elseif previousWasPlayer then
				key = bot.counterKey or key
			elseif bot.style == "bargain" and vault.currentBid >= 100 then
				key = "bot_bob_count"
			end
			participating[bot.id] = true
			table.insert(reactions, { key = key, name = bot.name })
		end
	end
	for _, bot in ipairs(GameConfig.AI_BOTS) do
		if participating[bot.id] and (not vault.leaderIsBot or bot.id ~= vault.highestBidderId) then
			local tooHigh = vault.currentBid + GameConfig.BID_INCREMENTS[1] > botLimit(bot, vault, intro)
			local stopEarly = intro and (botBidCount >= GameConfig.AI_INTRO.maxBids or counteredPlayer)
			if bot.style == "bargain" or tooHigh or stopEarly then
				participating[bot.id] = false
				local key = if bot.style == "bargain" and not intro then "bot_bob_enough" else bot.foldKey
				table.insert(reactions, { key = key, name = bot.name })
			end
		end
	end
	-- Khi người chơi vượt giá, đừng để lời của người dẫn cũ che mất giá mới.
	bidReactions = if #reactions > 0 then reactions else nil
	reactionTime = if #reactions > 0 then 2.4 else 0
end

local function acceptBid(vault: AuctionVault, amount: number, bidderId: number, bidderName: string, isBot: boolean)
	local previousLeader = vault.highestBidderId
	local previousWasPlayer = previousLeader ~= 0 and not vault.leaderIsBot
	if previousWasPlayer and (isBot or previousLeader ~= bidderId) then
		DataProfileService.releaseBid(previousLeader)
	end
	vault.currentBid = amount
	vault.highestBidderId = bidderId
	vault.leaderIsBot = isBot
	vault.highestBidderName = bidderName
	trackBidders(vault, previousWasPlayer)
	if phaseTimer > 0 and phaseTimer <= EXTENSION_SECONDS and bidExtensions < MAX_BID_EXTENSIONS then
		bidExtensions += 1
		phaseTimer += EXTENSION_SECONDS
		broadcastToast(Localization.t("en", "bid_extended"), Localization.t("vi", "bid_extended"))
	end
	syncAllPlayers()
end

function AuctionAndHauntService.handlePlaceBid(player: Player, vaultIndex: number, step: number)
	if phase ~= "BIDDING" then
		notify(player, Localization.t("en", "bid_closed"), Localization.t("vi", "bid_closed"))
		return
	end
	if DataProfileService.isPurifying(player) or vaultIndex ~= activeVaultIndex then
		return
	end
	local v = vaults[vaultIndex]
	if not v then
		return
	end
	if not v.leaderIsBot and v.highestBidderId == player.UserId then
		notify(player, Localization.t("en", "bid_self"), Localization.t("vi", "bid_self"))
		return
	end
	if not hasAuctionSpace(player) then
		return
	end
	local targetBid = v.currentBid + step
	if not DataProfileService.reserveBid(player, targetBid) then
		notify(player, Localization.t("en", "bid_insufficient"), Localization.t("vi", "bid_insufficient"))
		return
	end
	botBidCooldown = rng:NextNumber(1.6, 3.0)
	DataProfileService.advanceOnboarding(player, 2)
	acceptBid(v, targetBid, player.UserId, player.DisplayName, false)
end

function AuctionAndHauntService.handleNightAction(player: Player, actionKind: string, relicId: string)
	if DataProfileService.isPurifying(player) then
		return
	end
	local list = playerRelics[player.UserId]
	if not list then
		return
	end
	local targetIdx = 0
	for rIdx, rel in ipairs(list) do
		if rel.id == relicId and not rel.sold then
			targetIdx = rIdx
			break
		end
	end
	if targetIdx == 0 then
		return
	end
	local rel = list[targetIdx]
	local doublePass = MonetizationService.hasGamepass(player, "double_coins")

	if actionKind == "seal" then
		if phase ~= "NIGHT_HAUNT" then
			notify(player, Localization.t("en", "seal_night_only"), Localization.t("vi", "seal_night_only"))
			return
		end
		if rel.rarity ~= "CURSED" or rel.purified then
			return
		end
		local sealLvl = DataProfileService.get(player).upgrades.fast_seal or 0
		local cost = GameConfig.sealCost(sealLvl)
		if not DataProfileService.spendCoins(player, cost, "SealFee") then
			notify(player, string.format(Localization.t("en", "seal_cost"), cost), string.format(Localization.t("vi", "seal_cost"), cost))
			return
		end
		rel.purified = true
		rel.rarity = "PURIFIED"
		rel.curseLevel = 0
		local multiplier, bonus = sealRewards()
		rel.incomePerSec = math.floor(rel.incomePerSec * multiplier)
		DataProfileService.recordPurify(player, rel.nameKey, true)
		DataProfileService.addCoins(player, bonus, doublePass, "SealReward")
		local credited = if doublePass then bonus * 2 else bonus
		local finished = DataProfileService.advanceOnboarding(player, 3)
		lastHauntMsgEn = string.format(Localization.t("en", "seal_news"), player.DisplayName, Localization.t("en", rel.nameKey), multiplier)
		lastHauntMsgVi = string.format(Localization.t("vi", "seal_news"), player.DisplayName, Localization.t("vi", rel.nameKey), multiplier)
		notify(player,
			string.format(Localization.t("en", "seal_success"), Localization.t("en", rel.nameKey), multiplier, credited)
				.. (if finished then string.format(Localization.t("en", "guide_reward"), GameConfig.ONBOARDING_REWARD) else ""),
			string.format(Localization.t("vi", "seal_success"), Localization.t("vi", rel.nameKey), multiplier, credited)
				.. (if finished then string.format(Localization.t("vi", "guide_reward"), GameConfig.ONBOARDING_REWARD) else "")
		)
		updateGalleryVisuals()
		-- Chỉ gói StateSync xác nhận lần phong ấn này mới chứa tọa độ bệ.
		local slot = playerGallerySlot[player.UserId]
		sealSerial += 1
		DataProfileService.saveGallery(player, list)
		syncAllPlayers(if slot then {
			serial = sealSerial,
			galleryIndex = slot,
			pedestalIndex = rel.pedestalIndex,
			skinId = DataProfileService.get(player).equippedSkin,
		} else nil)
	elseif actionKind == "dump" then
		local credited = GameConfig.quickSaleValue(rel.baseValue, doublePass)
		rel.sold = true
		table.remove(list, targetIdx)
		DataProfileService.saveGallery(player, list)
		DataProfileService.addCoins(player, credited, false, "QuickSale")
		notify(player,
			string.format(Localization.t("en", "dump_paid"), Localization.t("en", rel.nameKey), credited),
			string.format(Localization.t("vi", "dump_paid"), Localization.t("vi", rel.nameKey), credited)
		)
		updateGalleryVisuals()
		syncAllPlayers()
	end
end

-- Chốt danh sách trước khi ghi receipt. Chỉ đổi vật phẩm sau khi ghi thành công.
function AuctionAndHauntService.preparePurify(player: Player): (number, () -> (), { string }, { GameTypes.SavedRelic })
	local targets: { RelicItem } = {}
	local keys: { string } = {}
	for _, rel in ipairs(playerRelics[player.UserId] or {}) do
		if rel.rarity == "CURSED" and not rel.purified and not rel.sold then
			table.insert(targets, rel)
			table.insert(keys, rel.nameKey)
		end
	end
	local mult = if isBloodMoon() then moon.incomeMult else GameConfig.PURIFY_INCOME_MULT
	return #targets, function()
		for _, rel in ipairs(targets) do
			rel.purified = true
			rel.rarity = "PURIFIED"
			rel.curseLevel = 0
			rel.incomePerSec = math.floor(rel.incomePerSec * mult)
		end
		DataProfileService.saveGallery(player, playerRelics[player.UserId] or {})
		updateGalleryVisuals()
		syncPlayerState(player)
	end, keys, DataProfileService.gallerySnapshot(playerRelics[player.UserId] or {}, mult)
end

function AuctionAndHauntService.handleRebirth(player: Player, quote: number): (boolean, string, number)
	if DataProfileService.isPurifying(player) then
		return false, "rebirth_funds", 0
	end
	local ok, key, count = DataProfileService.performRebirth(player, quote)
	if ok then
		playerRelics[player.UserId] = {}
		updateGalleryVisuals()
		syncAllPlayers()
	end
	return ok, key, count
end

function AuctionAndHauntService.purifyAllPlayerRelics(player: Player): number
	local count, apply, keys = AuctionAndHauntService.preparePurify(player)
	for _, key in ipairs(keys) do
		DataProfileService.recordPurify(player, key, false)
	end
	apply()
	return count
end

local function chooseBotBid(bot: GameConfig.AuctionBot, vault: AuctionVault, intro: boolean): number?
	if participating[bot.id] == false or (vault.leaderIsBot and vault.highestBidderId == bot.id) then
		return nil
	end
	if bot.style == "bargain" and vault.highestBidderId ~= 0 then
		return nil
	end

	local limit = botLimit(bot, vault, intro)
	local smallBid = vault.currentBid + GameConfig.BID_INCREMENTS[1]
	if smallBid > limit then
		return nil
	end
	local chance = bot.bidChance
	local raiseLarge = false
	if bot.style == "bluffer" then
		local bluff = vault.trueRarity == "NORMAL" and rng:NextNumber() < (bot.bluffChance or 0)
		if bluff then
			chance = 1
			raiseLarge = true
		elseif smallBid > vault.baseValue then
			return nil
		end
	elseif bot.style == "hunter" then
		if vault.trueRarity == "RARE" or vault.trueRarity == "CURSED" then
			raiseLarge = rng:NextNumber() < (bot.largeRaiseChance or 0)
		else
			chance = bot.normalChance or 0
		end
	end
	if rng:NextNumber() >= chance then
		return nil
	end
	local largeBid = vault.currentBid + GameConfig.BID_INCREMENTS[2]
	return if not intro and raiseLarge and largeBid <= limit then largeBid else smallBid
end

local function stepAiBidders(dt: number)
	if phase ~= "BIDDING" then
		return
	end
	if bidReactions then
		reactionTime -= dt
		if reactionTime <= 0 then
			bidReactions = nil
		end
	end
	botBidCooldown -= dt
	if botBidCooldown > 0 then
		return
	end
	botBidCooldown = rng:NextNumber(2.0, 3.8)
	local vault = vaults[activeVaultIndex]
	local bots = GameConfig.AI_BOTS
	if not vault or #bots == 0 then
		return
	end
	local intro = isIntroAuction()
	local rules = GameConfig.AI_INTRO
	if intro and (phaseTimer <= rules.quietSeconds or botBidCount >= rules.maxBids or counteredPlayer) then
		return
	end
	if phaseTimer <= EXTENSION_SECONDS and bidExtensions >= MAX_BID_EXTENSIONS then
		return
	end
	-- Mỗi nhịp xét tối đa một lượt qua danh sách và chỉ nhận một giá.
	local first = rng:NextInteger(1, #bots)
	for offset = 0, #bots - 1 do
		local bot = bots[(first + offset - 1) % #bots + 1]
		local amount = chooseBotBid(bot, vault, intro)
		if amount then
			acceptBid(vault, amount, bot.id, bot.name, true)
			return
		end
	end
end

local function stepNightHaunts(dt: number)
	if phase ~= "NIGHT_HAUNT" then
		return
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local list = playerRelics[plr.UserId]
		if not list or not DataProfileService.isReady(plr) or DataProfileService.isPurifying(plr) then
			continue
		end
		local profile = DataProfileService.get(plr)
		local shieldLvl = profile.upgrades.sanity_shield or 0
		local rateMult = math.max(0.45, 1.0 - shieldLvl * 0.1) * (if isBloodMoon() then moon.curseRateMult else 1)
		for _, rel in ipairs(list) do
			if rel.rarity == "CURSED" and not rel.purified and not rel.sold then
				rel.curseLevel = math.min(100, rel.curseLevel + GameConfig.CURSE_RATE_PER_SEC * rateMult * dt)
				if rel.curseLevel >= 100 then
					rel.curseLevel = 25
					local curSanity = playerSanity[plr.UserId] or GameConfig.STARTING_SANITY
					local nextSanity = math.max(0, curSanity - GameConfig.HAUNT_SANITY_PENALTY)
					if nextSanity <= 0 then
						bloodMoonSurvivors[plr.UserId] = nil
						-- Hậu quả thật khi tinh thần cạn kiệt: vỡ 1 cổ vật Ma Ám đang ám nặng nhất
						local worstIdx = 0
						local worstCurse = -1
						for rIdx, cand in ipairs(list) do
							if cand.rarity == "CURSED" and not cand.purified and not cand.sold and cand.curseLevel > worstCurse then
								worstCurse = cand.curseLevel
								worstIdx = rIdx
							end
						end
						if worstIdx > 0 then
							table.remove(list, worstIdx)
							DataProfileService.saveGallery(plr, list)
						end
						playerSanity[plr.UserId] = 50
						lastHauntMsgEn = string.format(Localization.t("en", "sanity_news"), plr.DisplayName)
						lastHauntMsgVi = string.format(Localization.t("vi", "sanity_news"), plr.DisplayName)
						notify(plr, Localization.t("en", "sanity_broken"), Localization.t("vi", "sanity_broken"))
						updateGalleryVisuals()
					else
						playerSanity[plr.UserId] = nextSanity
						lastHauntMsgEn = string.format(Localization.t("en", "drain_news"), plr.DisplayName)
						lastHauntMsgVi = string.format(Localization.t("vi", "drain_news"), plr.DisplayName)
						notify(plr, Localization.t("en", "curse_peak"), Localization.t("vi", "curse_peak"))
					end
				end
				DataProfileService.updateCurse(plr.UserId, rel.pedestalIndex, rel.curseLevel)
			end
		end
	end
end

local function beginLot(index: number)
	phase = "BIDDING"
	activeVaultIndex = index
	phaseTimer = GameConfig.DAY_BID_SEC
	bidExtensions = 0
	botBidCooldown = 2.0
	botBidCount = 0
	counteredPlayer = false
	participating = {}
	bidReactions = nil
	local key = if index == 1 then "lot_open" else "lot_next"
	local label = vaults[index].labelKey
	if index == #vaults and bloodMoonRound() then
		broadcastToast(
			string.format(Localization.t("en", "blood_moon_warning"), Localization.t("en", label), moon.curseRateMult),
			string.format(Localization.t("vi", "blood_moon_warning"), Localization.t("vi", label), moon.curseRateMult)
		)
		return
	end
	broadcastToast(
		string.format(Localization.t("en", key), Localization.t("en", label)),
		string.format(Localization.t("vi", key), Localization.t("vi", label))
	)
end

local function advancePhase()
	if phase == "PEEK" then
		beginLot(1)
	elseif phase == "BIDDING" then
		resolveCurrentVaultWinner()
		if activeVaultIndex < #vaults then
			beginLot(activeVaultIndex + 1)
		else
			phase = "NIGHT_HAUNT"
			phaseTimer = GameConfig.NIGHT_HAUNT_SEC
			if isBloodMoon() then
				for uid in pairs(playerRelics) do
					bloodMoonSurvivors[uid] = true
				end
			end
			MapBuilder.setPhaseLighting(true, isBloodMoon())
			updateGalleryVisuals()
			local multiplier, bonus = sealRewards()
			local key = if isBloodMoon() then "blood_moon_open" else "night_open"
			lastHauntMsgEn = string.format(Localization.t("en", key), multiplier, bonus)
			lastHauntMsgVi = string.format(Localization.t("vi", key), multiplier, bonus)
			broadcastToast(lastHauntMsgEn, lastHauntMsgVi)
		end
	elseif phase == "NIGHT_HAUNT" then
		phase = "SETTLEMENT"
		phaseTimer = GameConfig.SETTLEMENT_SEC
		MapBuilder.setPhaseLighting(false)
		lastHauntMsgEn = Localization.t("en", "no_haunts")
		lastHauntMsgVi = Localization.t("vi", "no_haunts")
		for _, plr in ipairs(Players:GetPlayers()) do
			if not DataProfileService.isReady(plr) then
				continue
			end
			if bloodMoonSurvivors[plr.UserId] then
				DataProfileService.recordBloodMoonSurvival(plr)
			end
			local bonus = 120 + computePassiveIncome(plr) * 2
			local doublePass = MonetizationService.hasGamepass(plr, "double_coins")
			DataProfileService.addCoins(plr, bonus, doublePass, "Dawn")
			local credited = if doublePass then bonus * 2 else bonus
			local lastIntroRound = introThrough[plr.UserId]
			if lastIntroRound and roundNumber == lastIntroRound - GameConfig.AI_INTRO.rounds + 1 then
				DataProfileService.recordMilestone(plr, 6)
			end
			playerSanity[plr.UserId] = math.min(100, (playerSanity[plr.UserId] or 80) + 25)
			notify(plr, string.format(Localization.t("en", "dawn_paid"), credited), string.format(Localization.t("vi", "dawn_paid"), credited))
		end
		table.clear(bloodMoonSurvivors)
		updateGalleryVisuals()
	else
		roundNumber += 1
		phase = "PEEK"
		phaseTimer = GameConfig.DAY_PEEK_SEC
		rollNewVaults()
		if grandGala then
			lastHauntMsgEn = Localization.t("en", "grand_gala_open")
			lastHauntMsgVi = Localization.t("vi", "grand_gala_open")
			broadcastToast(lastHauntMsgEn, lastHauntMsgVi)
		else
			lastHauntMsgEn = Localization.t("en", "new_vaults")
			lastHauntMsgVi = Localization.t("vi", "new_vaults")
		end
	end
	syncAllPlayers()
end

function AuctionAndHauntService.heartbeat(dt: number)
	local previousSecond = math.ceil(phaseTimer)
	phaseTimer -= dt
	if phaseTimer <= 0 then
		advancePhase()
		return
	end

	stepAiBidders(dt)
	stepNightHaunts(dt)

	incomeTickAccum += dt
	if incomeTickAccum >= 1.0 then
		incomeTickAccum -= 1.0
		incomeTick += 1
		for _, plr in ipairs(Players:GetPlayers()) do
			if not DataProfileService.isReady(plr) then
				continue
			end
			local passive = computePassiveIncome(plr)
			if passive > 0 then
				DataProfileService.addCoins(plr, passive, false, "Passive")
			end
		end
	end

	syncTickAccum += dt
	-- Gửi ngay khi chạm mốc 3, 2, 1 thay vì chờ nhịp StateSync kế tiếp.
	local strike = phase == "BIDDING" and phaseTimer <= 3 and math.ceil(phaseTimer) ~= previousSecond
	if strike or syncTickAccum >= 0.45 then
		syncTickAccum = 0
		syncAllPlayers()
	end
end

return AuctionAndHauntService
