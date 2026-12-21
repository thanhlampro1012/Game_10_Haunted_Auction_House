--!strict
-- Chỉ nhận các thay đổi đã được server chấp nhận. Lỗi Analytics không ảnh hưởng gameplay.
local RunService = game:GetService("RunService")
local TelemetryService = {}

local analytics: AnalyticsService? = nil
if not RunService:IsStudio() then
	local ok, service = pcall(function()
		return game:GetService("AnalyticsService")
	end)
	if ok then
		analytics = service
	end
end

local steps = { "Joined", "FirstUV", "FirstBid", "FirstVaultWin", "FirstSeal", "FirstRoundComplete" }

-- Roblox tự tính các bước bị bỏ qua. Giữ mốc đến sớm cho tới khi đủ các bước trước.
function TelemetryService.milestone(player: Player, flags: { [string]: boolean }, step: number): boolean
	local service = analytics
	local name = steps[step]
	if not service or not name or flags[name] or flags.legacy then
		return false
	end
	flags[name] = true
	for index, key in ipairs(steps) do
		if not flags[key] then
			break
		end
		if index >= step then
			task.defer(function()
				pcall(function()
					service:LogOnboardingFunnelStepEvent(player, index, key)
				end)
			end)
		end
	end
	return true
end

export type Source = "Passive" | "Dawn" | "SealReward" | "QuickSale" | "Daily" | "Quest" | "GiftCode"
	| "Onboarding" | "Codex" | "DevProduct" | "Trade"
export type Sink = "Auction" | "SealFee" | "Upgrade" | "Trade"

local categories: { [string]: string } = {
	Daily = "TimedReward", Onboarding = "Onboarding", Upgrade = "Shop", DevProduct = "IAP",
}
type Income = { total: number, balance: number, started: number }
local income: { [Player]: Income } = {}

local function emit(player: Player, delta: number, balance: number, reason: Source | Sink)
	local service = analytics
	if not service then
		return
	end
	task.defer(function()
		pcall(function()
			local flow = if delta > 0 then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink
			service:LogEconomyEvent(player, flow, "Coins", math.abs(delta), balance, categories[reason] or "Gameplay", reason)
		end)
	end)
end

function TelemetryService.flush(player: Player)
	local batch = income[player]
	if batch then
		income[player] = nil
		emit(player, batch.total, batch.balance, "Passive")
	end
end

function TelemetryService.economy(player: Player, delta: number, balance: number, reason: Source | Sink)
	if not analytics or delta == 0 then
		return
	end
	-- Gộp các tick thu nhập liên tiếp, chốt trước mỗi giao dịch khác.
	if reason == "Passive" then
		local batch = income[player] or { total = 0, balance = balance, started = os.clock() }
		batch.total += delta
		batch.balance = balance
		income[player] = batch
		if os.clock() - batch.started >= 30 then
			TelemetryService.flush(player)
		end
	else
		TelemetryService.flush(player)
		emit(player, delta, balance, reason)
	end
end

return TelemetryService
