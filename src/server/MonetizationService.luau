--!strict
-- src/server/MonetizationService.luau
-- Cache GamePass bất đồng bộ (0 gọi UserOwnsGamePassAsync trong Heartbeat), ProcessReceipt & chặn assetId<=0 ở LIVE

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local Localization = require(Shared:WaitForChild("Localization"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local DataProfileService = require(script.Parent:WaitForChild("DataProfileService"))

type Pass = { assetId: number, nameEn: string, nameVi: string }
type Product = { assetId: number, nameEn: string, nameVi: string, coins: number }
local passes = MonetizationConfig.GAMEPASSES :: { [string]: Pass }
local products = MonetizationConfig.DEV_PRODUCTS :: { [string]: Product }

export type MonetizationHooks = {
	preparePurify: (player: Player) -> (number, () -> (), { string }, { GameTypes.SavedRelic }),
	getLanguage: (player: Player) -> Localization.Lang,
	grantCoins: (player: Player, amount: number) -> (),
	purifyAllPlayerRelics: (player: Player) -> number,
	notify: (player: Player, msg: string) -> (),
}

local MonetizationService = {}

-- Không ánh xạ một ID cho hai phần thưởng, kể cả khi cấu hình bị sửa sai.
local function configured(id: number): boolean
	if id <= 0 or id % 1 ~= 0 or id > 9007199254740991 then
		return false
	end
	local count = 0
	for _, spec in pairs(passes) do
		if spec.assetId == id then
			count += 1
		end
	end
	for _, spec in pairs(products) do
		if spec.assetId == id then
			count += 1
		end
	end
	return count == 1
end

local ownedPassCache: { [number]: { [string]: boolean } } = {}
local hooksRef: MonetizationHooks? = nil

function MonetizationService.init(hooks: MonetizationHooks)
	hooksRef = hooks

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		if not purchased or not DataProfileService.isReady(player) then
			return
		end
		local userCache = ownedPassCache[player.UserId]
		if not userCache then
			return
		end
		for passKey, passSpec in pairs(passes) do
			if passSpec.assetId == passId and configured(passId) then
				userCache[passKey] = true
				local lang = hooks.getLanguage(player)
				local name = if lang == "vi" then passSpec.nameVi else passSpec.nameEn
				hooks.notify(player, string.format(Localization.t(lang, "pass_unlocked"), name))
			end
		end
	end)

	MarketplaceService.ProcessReceipt = function(receiptInfo: { PlayerId: number, ProductId: number, PurchaseId: string }): Enum.ProductPurchaseDecision
		local buyer = Players:GetPlayerByUserId(receiptInfo.PlayerId)
		if not buyer or not configured(receiptInfo.ProductId) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		for prodKey, prodSpec in pairs(products) do
			if prodSpec.assetId == receiptInfo.ProductId and prodSpec.assetId > 0 then
				local prepare = if prodKey == "instant_purify" then hooks.preparePurify else nil
				local granted, fresh = DataProfileService.processReceipt(buyer, receiptInfo.PurchaseId, prodSpec.coins, prepare)
				if not granted then
					return Enum.ProductPurchaseDecision.NotProcessedYet
				end
				if fresh and DataProfileService.isReady(buyer) then
					local lang = hooks.getLanguage(buyer)
					local name = if lang == "vi" then prodSpec.nameVi else prodSpec.nameEn
					hooks.notify(buyer, string.format(Localization.t(lang, "purchase_complete"), name))
				end
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

function MonetizationService.preloadPlayerPasses(player: Player)
	local cache: { [string]: boolean } = {}
	ownedPassCache[player.UserId] = cache
	for passKey, passSpec in pairs(passes) do
		local id = passSpec.assetId
		if not configured(id) then
			continue
		end
		-- Mỗi pass tải độc lập. Chỉ thử lại khi API lỗi, không ghi đè pass vừa mua.
		task.defer(function()
			for attempt = 1, 3 do
				if ownedPassCache[player.UserId] ~= cache or cache[passKey] or not DataProfileService.isReady(player) then
					return
				end
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
				end)
				if ok then
					if owns == true and ownedPassCache[player.UserId] == cache then
						cache[passKey] = true
					end
					return
				end
				if attempt < 3 then
					local retryAt = os.clock() + 0.5 * attempt
					repeat
						RunService.Heartbeat:Wait()
					until os.clock() >= retryAt or ownedPassCache[player.UserId] ~= cache
				end
			end
		end)
	end
end

function MonetizationService.hasGamepass(player: Player, passKey: string): boolean
	local cache = ownedPassCache[player.UserId]
	return cache ~= nil and cache[passKey] == true
end

local function prompt(player: Player, open: () -> ())
	local ok = pcall(open)
	local hooks = hooksRef
	if not ok and hooks and DataProfileService.isReady(player) then
		hooks.notify(player, Localization.t(hooks.getLanguage(player), "purchase_prompt_failed"))
	end
end

function MonetizationService.handleRequest(player: Player, requestKind: string, itemKey: string)
	if not hooksRef then
		return
	end
	local lang = hooksRef.getLanguage(player)
	if requestKind == "gamepass" then
		local spec = passes[itemKey]
		if not spec then
			return
		end
		local name = if lang == "vi" then spec.nameVi else spec.nameEn
		if MonetizationService.hasGamepass(player, itemKey) then
			hooksRef.notify(player, string.format(Localization.t(lang, "pass_owned"), name))
			return
		end
		if not configured(spec.assetId) then
			if spec.assetId <= 0 and MonetizationConfig.canUseStudioFreeTest() then
				local userCache = ownedPassCache[player.UserId]
				if not userCache then
					userCache = {}
					ownedPassCache[player.UserId] = userCache
				end
				userCache[itemKey] = true
				hooksRef.notify(player, string.format(Localization.t(lang, "pass_test"), name))
			else
				hooksRef.notify(player, Localization.t(lang, "pass_unavailable"))
			end
			return
		end
		prompt(player, function()
			MarketplaceService:PromptGamePassPurchase(player, spec.assetId)
		end)
	elseif requestKind == "product" then
		local prod = products[itemKey]
		if not prod then
			return
		end
		if itemKey == "instant_purify" then
			if DataProfileService.availableCoins(player) < DataProfileService.get(player).coins then
				hooksRef.notify(player, Localization.t(lang, "purify_bid_hold"))
				return
			end
			local targets = hooksRef.preparePurify(player)
			if targets == 0 or DataProfileService.isPurifying(player) then
				hooksRef.notify(player, Localization.t(lang, "purify_no_target"))
				return
			end
		end
		if not configured(prod.assetId) then
			if prod.assetId <= 0 and MonetizationConfig.canUseStudioFreeTest() then
				if itemKey == "instant_purify" then
					local count = hooksRef.purifyAllPlayerRelics(player)
					hooksRef.notify(player, string.format(Localization.t(lang, "purify_test"), count))
				else
					hooksRef.grantCoins(player, prod.coins)
					hooksRef.notify(player, string.format(Localization.t(lang, "coins_test"), prod.coins))
				end
			else
				hooksRef.notify(player, Localization.t(lang, "product_unavailable"))
			end
			return
		end
		prompt(player, function()
			MarketplaceService:PromptProductPurchase(player, prod.assetId)
		end)
	end
end

function MonetizationService.cleanupPlayer(userId: number)
	ownedPassCache[userId] = nil
end

return MonetizationService
