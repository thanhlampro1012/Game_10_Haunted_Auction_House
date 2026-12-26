--!strict
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local Localization = require(Shared:WaitForChild("Localization"))
local Auction = require(script.Parent:WaitForChild("AuctionAndHauntService"))
local Profiles = require(script.Parent:WaitForChild("DataProfileService"))
local SecurityGuard = require(script.Parent:WaitForChild("SecurityGuard"))

type Item = GameTypes.RelicItem
type Offer = GameTypes.TradeOffer
type Session = {
	id: number, revision: number, active: boolean, committing: boolean?,
	a: Player, b: Player, left: Offer, right: Offer,
	expires: number, readyAt: number?, countdown: number?,
}

local TradeService = {}
local sessions: { [Player]: Session } = {}
local inviteAfter: { [Player]: number } = {}
local tradingAllowed: { [Player]: boolean } = {}
local serial = 0
local remote: RemoteEvent
local toast: RemoteEvent
local integer = SecurityGuard.isInteger

function TradeService.init(tradeRemote: RemoteEvent, toastRemote: RemoteEvent)
	remote, toast = tradeRemote, toastRemote
end

local function notify(player: Player, key: string)
	toast:FireClient(player, Localization.t(Auction.getLanguage(player), key))
end

local function publish(s: Session)
	local function send(player: Player, partner: Player, mine: Offer, theirs: Offer)
		local snapshot: GameTypes.TradeSnapshot = {
			sessionId = s.id, revision = s.revision, partner = partner.Name,
			status = if s.active then "active" elseif player == s.a then "outgoing" else "incoming",
			mine = mine, theirs = theirs, countdown = s.countdown,
		}
		remote:FireClient(player, snapshot)
	end
	send(s.a, s.b, s.left, s.right)
	send(s.b, s.a, s.right, s.left)
end

local function close(s: Session, reason: string, leaving: Player?)
	sessions[s.a], sessions[s.b] = nil, nil
	for _, player in ipairs({ s.a, s.b }) do
		if player ~= leaving and player.Parent == Players then
			remote:FireClient(player, nil)
			notify(player, reason)
		end
	end
end

-- Xu kiếm được và Xu mua dùng chung số dư. Cả hai bên phải có quyền giao dịch.
function TradeService.loadPolicy(player: Player)
	tradingAllowed[player] = false
	if RunService:IsStudio() and player.UserId <= 0 then
		tradingAllowed[player] = true
		return
	end
	task.defer(function()
		for attempt = 1, 3 do
			if tradingAllowed[player] == nil then
				return
			end
			local ok, policy = pcall(function()
				return PolicyService:GetPolicyInfoForPlayerAsync(player)
			end)
			if tradingAllowed[player] == nil then
				return
			end
			if ok and type(policy) == "table" and type(policy.IsPaidItemTradingAllowed) == "boolean" then
				tradingAllowed[player] = policy.IsPaidItemTradingAllowed
				return
			end
			if attempt < 3 then
				local retryAt = os.clock() + attempt
				while tradingAllowed[player] ~= nil and os.clock() < retryAt do
					RunService.Heartbeat:Wait()
				end
			end
		end
	end)
end

function TradeService.removePlayer(player: Player)
	tradingAllowed[player] = nil
	inviteAfter[player] = nil
	local s = sessions[player]
	if s and not s.committing then
		close(s, "trade_left", player)
	end
end

local function available(player: Player): boolean
	return player.Parent == Players and Profiles.isReady(player) and not Profiles.isPurifying(player)
		and Auction.tradeInventory(player) ~= nil
end

local function findItem(items: { Item }, id: string): (Item?, number?)
	for index, item in ipairs(items) do
		if item.id == id and not item.sold then
			return item, index
		end
	end
	return nil, nil
end

local function valid(player: Player, offer: Offer): boolean
	if not available(player) or Profiles.availableCoins(player) < offer.coins then
		return false
	end
	local inventory = Auction.tradeInventory(player)
	if not inventory then
		return false
	end
	-- So sánh với bản chụp khi chọn, kể cả khi thanh tẩy bằng DevProduct.
	for _, item in ipairs(offer.items) do
		local actual = findItem(inventory, item.id)
		if not actual or actual.nameKey ~= item.nameKey or actual.rarity ~= item.rarity
			or actual.mutation ~= item.mutation
			or actual.incomePerSec ~= item.incomePerSec or actual.curseLevel ~= item.curseLevel
			or actual.purified ~= item.purified or actual.baseValue ~= item.baseValue then
			return false
		end
	end
	return true
end

local function check(s: Session, now: number): boolean
	if not Auction.isTradeOpen() then
		close(s, "trade_night", nil)
	elseif not tradingAllowed[s.a] or not tradingAllowed[s.b] then
		close(s, "trade_policy", nil)
	elseif now >= s.expires then
		close(s, "trade_timeout", nil)
	elseif not valid(s.a, s.left) or not valid(s.b, s.right) then
		close(s, "trade_invalid", nil)
	else
		return true
	end
	return false
end

local function newOffer(): Offer
	return { items = {}, coins = 0, locked = false, confirmed = false }
end

local function invite(player: Player, targetId: number, now: number)
	if sessions[player] or now < (inviteAfter[player] or 0) then
		notify(player, "trade_busy")
		return
	end
	local target: Player? = nil
	for _, candidate in ipairs(Players:GetPlayers()) do
		if GameConfig.tradeTargetId(candidate.UserId) == targetId then
			if target then
				return
			end
			target = candidate
		end
	end
	if not target or target == player or sessions[target] or not available(target) then
		notify(player, "trade_busy")
		return
	end
	if not tradingAllowed[player] or not tradingAllowed[target] then
		notify(player, "trade_policy")
		return
	end
	inviteAfter[player] = now + 5
	serial += 1
	local s: Session = {
		id = serial, revision = 0, active = false, a = player, b = target,
		left = newOffer(), right = newOffer(), expires = now + 20,
	}
	sessions[player], sessions[target] = s, s
	publish(s)
end

local function resetLocks(s: Session)
	s.revision += 1
	s.left.locked, s.right.locked = false, false
	s.left.confirmed, s.right.confirmed = false, false
	s.readyAt, s.countdown = nil, nil
end

-- Dựng kết quả riêng, giữ nguyên bệ cũ và không tự bán món nào khi hết chỗ.
local function stage(inventory: { Item }, give: Offer, receive: Offer): { Item }?
	local result: { Item } = {}
	local used: { [number]: boolean } = {}
	for _, item in ipairs(inventory) do
		if not findItem(give.items, item.id) then
			table.insert(result, item)
			used[item.pedestalIndex] = true
		end
	end
	if #result + #receive.items > GameConfig.MAX_RELICS_PER_PLAYER then
		return nil
	end
	for _, item in ipairs(receive.items) do
		local incoming = table.clone(item)
		local slot = 1
		while used[slot] do
			slot += 1
		end
		used[slot] = true
		incoming.pedestalIndex = slot
		table.insert(result, incoming)
	end
	return result
end

local function review(s: Session, mine: Offer, confirm: boolean, now: number)
	local left, right = s.left, s.right
	if #left.items + #right.items + left.coins + right.coins == 0 then
		notify(if mine == left then s.a else s.b, "trade_empty")
		return
	end
	if confirm then
		local readyAt = s.readyAt
		if not left.locked or not right.locked or not readyAt or now < readyAt or mine.confirmed then
			return
		end
	elseif mine.locked then
		return
	end

	-- Dựng hai kho trước khi khóa phiên để ghi giao dịch.
	local a = stage(assert(Auction.tradeInventory(s.a)), left, right)
	local b = stage(assert(Auction.tradeInventory(s.b)), right, left)
	if not a or not b then
		resetLocks(s)
		publish(s)
		notify(s.a, "trade_full")
		notify(s.b, "trade_full")
		return
	end
	if not confirm then
		mine.locked = true
		if left.locked and right.locked then
			s.readyAt, s.countdown = now + 3, 3
		end
	else
		mine.confirmed = true
		if left.confirmed and right.confirmed then
			if Profiles.availableCoins(s.a) < Profiles.get(s.a).coins or Profiles.availableCoins(s.b) < Profiles.get(s.b).coins then
				close(s, "trade_hold", nil)
				return
			end
			s.committing = true
			publish(s)
			notify(s.a, "trade_saving")
			notify(s.b, "trade_saving")
			local committed = Auction.commitTrade(s.a, s.b, a, b, left.coins, right.coins)
			if sessions[s.a] == s and sessions[s.b] == s then
				close(s, if committed then "trade_done" else "trade_invalid", nil)
			end
			return
		end
	end
	publish(s)
end


function TradeService.handle(player: Player, action: unknown, id: unknown, revision: unknown, value: unknown)
	if not SecurityGuard.isSafeShortString(action, 10) or not integer(id) or not integer(revision) then
		return
	end
	local now = os.clock()
	local s = sessions[player]
	if not s then
		if action == "invite" and id == 0 and revision == 0 and integer(value) and value ~= 0 and available(player) then
			if Auction.isTradeOpen() then
				invite(player, value :: number, now)
			else
				notify(player, "trade_night")
			end
		end
		return
	end
	if s.committing or id ~= s.id or not check(s, now) then
		return
	end
	if action == "cancel" and value == nil then
		close(s, "trade_cancelled", nil)
		return
	end
	if revision ~= s.revision then
		notify(player, "trade_changed")
		return
	end
	if not s.active then
		if action == "accept" and player == s.b and value == nil then
			s.active, s.expires = true, now + 120
			resetLocks(s)
			publish(s)
		end
		return
	end

	local mine = if player == s.a then s.left else s.right
	if action == "item" and SecurityGuard.isRelicId(value) then
		local item = findItem(assert(Auction.tradeInventory(player)), value :: string)
		if not item then
			notify(player, "trade_invalid_item")
			return
		end
		local _, index = findItem(mine.items, item.id)
		if index then
			table.remove(mine.items, index)
		elseif #mine.items < 2 then
			table.insert(mine.items, table.clone(item))
		else
			notify(player, "trade_limit")
			return
		end
	elseif action == "coins" and integer(value) then
		local amount = value :: number
		if amount > Profiles.availableCoins(player) then
			notify(player, "trade_funds")
			return
		end
		if amount == mine.coins then
			return
		end
		mine.coins = amount
	elseif (action == "lock" or action == "confirm") and value == nil then
		review(s, mine, action == "confirm", now)
		return
	elseif action ~= "unlock" or not mine.locked or value ~= nil then
		return
	end
	resetLocks(s)
	publish(s)
end

local nextCheck = 0
function TradeService.step()
	local now = os.clock()
	if now < nextCheck and Auction.isTradeOpen() then
		return
	end
	nextCheck = now + 0.15
	for player, s in pairs(sessions) do
		if player == s.a and not s.committing and check(s, now) and s.readyAt then
			local remaining = math.max(0, math.ceil(s.readyAt - now))
			if remaining ~= s.countdown then
				s.countdown = remaining
				publish(s)
			end
		end
	end
end

return TradeService
