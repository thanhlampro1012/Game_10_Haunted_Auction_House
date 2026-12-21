--!strict
-- src/server/init.server.luau
-- Khởi chạy Server cho Game 10: Haunted Auction House (có Maid cleanup theo UserId)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemoteNames = require(Shared:WaitForChild("RemoteNames"))
local Localization = require(Shared:WaitForChild("Localization"))

local AuctionAndHauntService = require(script:WaitForChild("AuctionAndHauntService"))
local DataProfileService = require(script:WaitForChild("DataProfileService"))
local LeaderboardService = require(script:WaitForChild("LeaderboardService"))
local MapBuilder = require(script:WaitForChild("MapBuilder"))
local MonetizationService = require(script:WaitForChild("MonetizationService"))
local SecurityGuard = require(script:WaitForChild("SecurityGuard"))
local TradeService = require(script:WaitForChild("TradeService"))

local oldFolder = ReplicatedStorage:FindFirstChild(RemoteNames.FOLDER_NAME)
if oldFolder then
	oldFolder:Destroy()
end
local remotesFolder = Instance.new("Folder")
remotesFolder.Name = RemoteNames.FOLDER_NAME
remotesFolder.Parent = ReplicatedStorage

local function makeRemote(name: string): RemoteEvent
	local ev = Instance.new("RemoteEvent")
	ev.Name = name
	ev.Parent = remotesFolder
	return ev
end

local peekRemote = makeRemote(RemoteNames.PEEK_VAULT)
local bidRemote = makeRemote(RemoteNames.PLACE_BID)
local nightRemote = makeRemote(RemoteNames.NIGHT_ACTION)
local tradeRemote = makeRemote(RemoteNames.TRADE_ACTION)
local shopRemote = makeRemote(RemoteNames.SHOP_ACTION)
local monetizeRemote = makeRemote(RemoteNames.MONETIZE_REQUEST)
local langRemote = makeRemote(RemoteNames.SET_LANGUAGE)
local stateSyncRemote = makeRemote(RemoteNames.STATE_SYNC)
local toastRemote = makeRemote(RemoteNames.TOAST_NOTIFY)

local mapFolder = MapBuilder.ensureMapBuilt()
DataProfileService.init()
LeaderboardService.init(mapFolder)
TradeService.init(tradeRemote, toastRemote)

MonetizationService.init({
	grantCoins = function(player: Player, amount: number)
		DataProfileService.addCoins(player, amount, false, "DevProduct")
	end,
	preparePurify = AuctionAndHauntService.preparePurify,
	getLanguage = AuctionAndHauntService.getLanguage,
	purifyAllPlayerRelics = function(player: Player): number
		return AuctionAndHauntService.purifyAllPlayerRelics(player)
	end,
	notify = function(player: Player, msg: string)
		toastRemote:FireClient(player, msg)
	end,
})

AuctionAndHauntService.init(mapFolder, {
	stateSync = stateSyncRemote,
	toastNotify = toastRemote,
})

local playerConnections: { [number]: { RBXScriptConnection } } = {}

local function disconnectPlayer(userId: number)
	local conns = playerConnections[userId]
	if conns then
		for _, conn in ipairs(conns) do
			conn:Disconnect()
		end
		playerConnections[userId] = nil
	end
end

local leaderboardElapsed: number? = nil

local function setupPlayer(player: Player)
	-- PlayerAdded và danh sách lúc khởi động có thể cùng thấy một Player trước khi GetAsync trả về.
	if player.Parent ~= Players or playerConnections[player.UserId] then
		return
	end
	playerConnections[player.UserId] = {}
	if not DataProfileService.loadPlayer(player) then
		if player.Parent == Players then
			player:Kick(Localization.t(Localization.detectLang(player.LocaleId), "profile_unavailable"))
		end
		return
	end
	TradeService.loadPolicy(player)
	MonetizationService.preloadPlayerPasses(player)
	AuctionAndHauntService.onPlayerAdded(player)
	LeaderboardService.refreshRoom(nil)
	if leaderboardElapsed == nil then
		leaderboardElapsed = 0
		task.defer(LeaderboardService.refresh)
	end
end

Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(function(player: Player)
	TradeService.removePlayer(player)
	disconnectPlayer(player.UserId)
	LeaderboardService.refreshRoom(player)
	AuctionAndHauntService.onPlayerRemoving(player.UserId)
	MonetizationService.cleanupPlayer(player.UserId)
	SecurityGuard.cleanupPlayer(player.UserId)
	DataProfileService.cleanupPlayer(player)
end)

tradeRemote.OnServerEvent:Connect(function(player: Player, action: unknown, id: unknown, revision: unknown, value: unknown, ...: unknown)
	if not DataProfileService.isReady(player) or not SecurityGuard.checkRateLimit(player, "trade", 0.08, 8) or select("#", ...) ~= 0 then
		return
	end
	TradeService.handle(player, action, id, revision, value)
end)

peekRemote.OnServerEvent:Connect(function(player: Player, vaultIdxRaw: unknown, ...: unknown)
	if not DataProfileService.isReady(player) or not SecurityGuard.checkRateLimit(player, "peek", 0.2, 6) or select("#", ...) ~= 0 then
		return
	end
	if not SecurityGuard.isValidVaultIndex(vaultIdxRaw) then
		return
	end
	AuctionAndHauntService.handlePeekVault(player, vaultIdxRaw :: number)
end)

bidRemote.OnServerEvent:Connect(function(player: Player, vaultIdxRaw: unknown, stepRaw: unknown, ...: unknown)
	if not DataProfileService.isReady(player) or not SecurityGuard.checkRateLimit(player, "bid", 0.2, 6) or select("#", ...) ~= 0 then
		return
	end
	if not SecurityGuard.isValidVaultIndex(vaultIdxRaw) or not SecurityGuard.isValidBidStep(stepRaw) then
		return
	end
	AuctionAndHauntService.handlePlaceBid(player, vaultIdxRaw :: number, stepRaw :: number)
end)

nightRemote.OnServerEvent:Connect(function(player: Player, kindRaw: unknown, relicIdRaw: unknown, ...: unknown)
	if not DataProfileService.isReady(player) or not SecurityGuard.checkRateLimit(player, "night", 0.2, 6) or select("#", ...) ~= 0 then
		return
	end
	if not SecurityGuard.isSafeShortString(kindRaw, 16) or not SecurityGuard.isRelicId(relicIdRaw) then
		return
	end
	local kind = kindRaw :: string
	if kind ~= "seal" and kind ~= "dump" then
		return
	end
	AuctionAndHauntService.handleNightAction(player, kind, relicIdRaw :: string)
end)

shopRemote.OnServerEvent:Connect(function(player: Player, actionRaw: unknown, ...: unknown)
	if not DataProfileService.isReady(player) or not SecurityGuard.checkRateLimit(player, "shop", 0.25, 5) or select("#", ...) > 1 then
		return
	end
	if not SecurityGuard.isSafeShortString(actionRaw, 24) then
		return
	end
	local act = actionRaw :: string
	local argRaw: unknown = ...
	local lang = AuctionAndHauntService.getLanguage(player)
	local noArg = select("#", ...) == 0
	if act == "upgrade" and SecurityGuard.isSafeShortString(argRaw, 32) then
		local _, key = DataProfileService.buyUpgrade(player, argRaw :: string)
		toastRemote:FireClient(player, Localization.t(lang, key))
	elseif act == "daily" and noArg then
		local ok, reward = DataProfileService.claimDaily(player)
		toastRemote:FireClient(player, string.format(Localization.t(lang, if ok then "daily_paid" else "daily_used"), reward))
	elseif act == "quest" and noArg then
		local ok, reward = DataProfileService.claimDailyQuest(player)
		toastRemote:FireClient(player, string.format(Localization.t(lang, if ok then "quest_paid" else "quest_pending"), reward))
	elseif act == "code" and SecurityGuard.isSafeShortString(argRaw, 24) then
		local ok, reward = DataProfileService.redeemCode(player, argRaw :: string)
		toastRemote:FireClient(player, string.format(Localization.t(lang, if ok then "code_paid" else "code_invalid"), reward))
	elseif act == "weekly" and noArg then
		local ok, reward = DataProfileService.claimWeeklyQuest(player, MonetizationService.hasGamepass(player, "double_coins"))
		toastRemote:FireClient(player, string.format(Localization.t(lang, if ok then "weekly_paid" else "weekly_pending"), reward))
		AuctionAndHauntService.syncPlayer(player)
	elseif act == "rebirth" and noArg then
		local message = DataProfileService.previewRebirth(player)
		if message then
			toastRemote:FireClient(player, Localization.t(lang, message))
		end
		AuctionAndHauntService.syncPlayer(player)
	elseif act == "rebirth_confirm" and SecurityGuard.isInteger(argRaw) then
		local ok, key, count = AuctionAndHauntService.handleRebirth(player, argRaw :: number)
		if ok then
			toastRemote:FireClient(player, string.format(Localization.t(lang, key), count))
		else
			toastRemote:FireClient(player, Localization.t(lang, key))
		end
	elseif act == "skin" and SecurityGuard.isSafeShortString(argRaw, 32) then
		local _, key = DataProfileService.buyOrEquipSkin(player, argRaw :: string)
		toastRemote:FireClient(player, Localization.t(lang, key))
		AuctionAndHauntService.syncPlayer(player)
	elseif act == "museum_pin" and SecurityGuard.isSafeShortString(argRaw, 32) then
		local _, key = DataProfileService.toggleMuseumTrophy(player, argRaw :: string)
		toastRemote:FireClient(player, Localization.t(lang, key))
		AuctionAndHauntService.syncPlayer(player)
	end
end)

monetizeRemote.OnServerEvent:Connect(function(player: Player, kindRaw: unknown, keyRaw: unknown, ...: unknown)
	if not DataProfileService.isReady(player) or not SecurityGuard.checkRateLimit(player, "monetize", 0.5, 3) or select("#", ...) ~= 0 then
		return
	end
	if not SecurityGuard.isSafeShortString(kindRaw, 16) or not SecurityGuard.isSafeShortString(keyRaw, 32) then
		return
	end
	if kindRaw == "product" or kindRaw == "gamepass" then
		MonetizationService.handleRequest(player, kindRaw, keyRaw :: string)
	end
end)

langRemote.OnServerEvent:Connect(function(player: Player, langRaw: unknown, ...: unknown)
	if not DataProfileService.isReady(player) or not SecurityGuard.checkRateLimit(player, "lang", 0.3, 4) or select("#", ...) ~= 0 then
		return
	end
	if langRaw == "vi" or langRaw == "en" then
		AuctionAndHauntService.setLanguage(player, langRaw :: "en" | "vi")
	end
end)

for _, existingPlayer in ipairs(Players:GetPlayers()) do
	task.defer(setupPlayer, existingPlayer)
end

local autosaveElapsed = 0
local heartbeat = RunService.Heartbeat:Connect(function(dt: number)
	-- Heartbeat chỉ đếm thời gian, worker riêng thực hiện I/O.
	if leaderboardElapsed then
		leaderboardElapsed += dt
		if leaderboardElapsed >= 60 then
			leaderboardElapsed = 0
			task.defer(LeaderboardService.refresh)
		end
	end
	autosaveElapsed += dt
	if autosaveElapsed >= 60 then
		autosaveElapsed = 0
		task.defer(DataProfileService.autosave)
	end
	AuctionAndHauntService.heartbeat(dt)
	TradeService.step()
end)

game:BindToClose(function()
	heartbeat:Disconnect()
	DataProfileService.saveAllActive()
end)
