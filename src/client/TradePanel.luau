--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local Localization = require(Shared:WaitForChild("Localization"))

type Offer = GameTypes.TradeOffer
type Snapshot = GameTypes.TradeSnapshot
type Item = GameTypes.RelicItem
type Lang = Localization.Lang
local TradePanel = {}

local slate = Color3.fromRGB(51, 65, 85)
local teal = Color3.fromRGB(13, 115, 107)
local violet = Color3.fromRGB(101, 71, 184)
local gold = Color3.fromRGB(255, 217, 134)
local white = Color3.fromRGB(248, 250, 252)

local function style(obj: TextButton | TextLabel | TextBox, parent: Instance, name: string,
	x: number, y: number, w: number, h: number, color: Color3)
	obj.Name = name
	obj.Size = UDim2.new(w, -6, h, -4)
	obj.Position = UDim2.new(x, 3, y, 2)
	obj.BackgroundColor3 = color
	obj.Text = ""
	obj.TextScaled = true
	obj.Font = Enum.Font.GothamBold
	obj.TextColor3 = white
	obj.ZIndex = 13
	local cap = Instance.new("UITextSizeConstraint")
	cap.MinTextSize, cap.MaxTextSize = 9, 15
	cap.Parent = obj
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = obj
	obj.Parent = parent
end

local function digits(amount: number): string
	return string.format("%.0f", amount)
end

function TradePanel.mount(gui: ScreenGui, toolbar: Frame, remote: RemoteEvent, initial: Lang, toast: (string) -> (), onOpen: () -> ())
	local lang = initial
	local session: Snapshot? = nil
	local confirmPending = false
	local state: GameTypes.StatePayload? = nil
	local function t(key: string): string
		return Localization.t(lang, key)
	end

	local open = Instance.new("TextButton")
	style(open, toolbar, "TradeBtn", 0.69, 0, 0.31, 1, teal)
	open.Text = t("trade_open")
	open.ZIndex = 2

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "TradeOverlay"
	backdrop.Text = ""
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(4, 8, 20)
	backdrop.BackgroundTransparency = 0.36
	backdrop.AutoButtonColor = false
	backdrop.Visible = false
	backdrop.ZIndex = 10
	backdrop.Parent = gui
	local panel = Instance.new("Frame")
	panel.Name = "TradePanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.96, 0.96)
	panel.BackgroundColor3 = Color3.fromRGB(16, 23, 43)
	panel.ZIndex = 11
	panel.Parent = backdrop
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(560, 436)
	cap.Parent = panel
	local edge = Instance.new("UIStroke")
	edge.Color = gold
	edge.Parent = panel
	local rounded = Instance.new("UICorner")
	rounded.CornerRadius = UDim.new(0, 12)
	rounded.Parent = panel

	local function label(name: string, x: number, y: number, w: number, h: number): TextLabel
		local obj = Instance.new("TextLabel")
		style(obj, panel, name, x, y, w, h, slate)
		obj.BackgroundTransparency = 1
		return obj
	end
	local function button(name: string, x: number, y: number, w: number, h: number, color: Color3): TextButton
		local obj = Instance.new("TextButton")
		style(obj, panel, name, x, y, w, h, color)
		return obj
	end
	local title = label("Partner", 0, 0, 1, 0.09)
	title.TextColor3 = gold
	local hint = label("Review", 0, 0.09, 1, 0.08)
	local give = label("Give", 0, 0.17, 0.5, 0.08)
	local receive = label("Receive", 0.5, 0.17, 0.5, 0.08)
	give.TextColor3, receive.TextColor3 = gold, Color3.fromRGB(124, 245, 218)
	local mine = label("MyStatus", 0, 0.25, 0.5, 0.07)
	local theirs = label("PeerStatus", 0.5, 0.25, 0.5, 0.07)
	local balance = label("Balance", 0.5, 0.58, 0.5, 0.13)
	local input = Instance.new("TextBox")
	style(input, panel, "TradeCoins", 0, 0.71, 0.5, 0.13, slate)
	input.ClearTextOnFocus = true
	input.Text = "0"
	local apply = button("SetCoins", 0.5, 0.71, 0.5, 0.13, violet)
	local cancel = button("TradeCancel", 0, 0.85, 0.32, 0.15, Color3.fromRGB(146, 46, 66))
	local unlock = button("Unlock", 0.32, 0.85, 0.32, 0.15, slate)
	local lock = button("Lock", 0.32, 0.85, 0.68, 0.15, teal)
	local accept = button("TradeAccept", 0.32, 0.85, 0.68, 0.15, teal)
	local confirm = button("Confirm", 0.64, 0.85, 0.36, 0.15, teal)

	local function send(action: string, value: (string | number)?)
		local current = session
		if current then
			remote:FireServer(action, current.sessionId, current.revision, value)
		end
	end
	local choices: { TextButton } = {}
	local choiceIds: { [number]: string } = {}
	local incoming: { TextLabel } = {}
	for i = 1, GameConfig.MAX_RELICS_PER_PLAYER do
		local y = 0.32 + (i - 1) * 0.13
		local choice = button("Offer" .. i, 0, y, 0.5, 0.13, slate)
		choices[i] = choice
		choice.Activated:Connect(function()
			local current = session
			if current and not current.mine.locked and choiceIds[i] then
				send("item", choiceIds[i])
			end
		end)
		if i <= 2 then
			local item = label("Receive" .. i, 0.5, y, 0.5, 0.13)
			item.BackgroundTransparency = 0.32
			incoming[i] = item
		end
	end

	local picker = Instance.new("ScrollingFrame")
	picker.Name = "TradePlayers"
	picker.BackgroundTransparency = 1
	picker.Size = UDim2.fromScale(1, 0.65)
	picker.Position = UDim2.fromScale(0, 0.18)
	picker.ScrollBarThickness = 5
	picker.ZIndex = 12
	picker.Parent = panel
	local invites: { [Player]: TextButton } = {}
	local function roster()
		local n = 0
		for player, invite in pairs(invites) do
			if player.Parent ~= Players then
				invite:Destroy()
				invites[player] = nil
			end
		end
		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= Players.LocalPlayer then
				local invite = invites[player]
				if not invite then
					invite = Instance.new("TextButton")
					style(invite, picker, "Invite" .. player.UserId, 0, 0, 1, 1, teal)
					invite.Size = UDim2.new(1, -24, 0, 42)
					invite.Activated:Connect(function()
						remote:FireServer("invite", 0, 0, GameConfig.tradeTargetId(player.UserId))
					end)
					invites[player] = invite
				end
				invite.Text = string.format(t("trade_invite"), player.Name)
				invite.Position = UDim2.fromOffset(10, n * 48)
				n += 1
			end
		end
		picker.CanvasSize = UDim2.fromOffset(0, n * 48)
		hint.Text = if n == 0 then t("trade_alone") else ""
	end

	local function describe(item: Item): string
		local quality = if item.rarity == "CURSED" then string.format(t("trade_curse"), math.ceil(item.curseLevel))
			elseif item.purified then t("relic_purified") elseif item.rarity == "RARE" then t("uv_rare") else t("uv_normal")
		local mutPrefix = if item.mutation ~= nil and item.mutation ~= "NONE"
			then "[" .. t("mut_" .. item.mutation) .. "] " else ""
		return mutPrefix .. string.format(t("trade_item"), t(item.nameKey), string.sub(item.id, 5), quality, item.incomePerSec)
	end
	local function status(offer: Offer): string
		return t(if offer.confirmed then "trade_confirmed" elseif offer.locked then "trade_locked" else "trade_editing")
	end
	local function draw()
		local current = session
		local night = state ~= nil and state.phase == "NIGHT_HAUNT"
		open.Visible = not night and not backdrop.Visible
		if current and current.status == "incoming" then
			open.Text = string.format(t("trade_inbox"), current.partner)
			open.BackgroundColor3 = violet
		else
			open.Text = t("trade_open")
			open.BackgroundColor3 = teal
		end
		if not backdrop.Visible then
			return
		end
		local active = current ~= nil and current.status == "active"
		local locked = current ~= nil and current.mine.locked
		picker.Visible = current == nil
		cancel.Text = if current then t("trade_cancel") else t("btn_close")
		accept.Text = t("trade_accept")
		accept.Visible = current ~= nil and current.status == "incoming"
		lock.Visible = active and not locked
		unlock.Visible = active and locked
		confirm.Visible = active and locked and current ~= nil and current.countdown == 0 and not current.mine.confirmed
		input.Visible = active and not locked
		apply.Visible = input.Visible
		give.Visible, receive.Visible, mine.Visible, theirs.Visible, balance.Visible = active, active, active, active, active
		if not active then
			for _, obj in ipairs(choices) do
				obj.Visible = false
			end
			for _, obj in ipairs(incoming) do
				obj.Visible = false
			end
		end
		if not current then
			title.Text = t("trade_choose")
			roster()
			return
		end
		if not active then
			title.Text = string.format(t(if current.status == "incoming" then "trade_request" else "trade_wait"), current.partner)
			hint.Text = ""
			return
		end
		local own, peer = current.mine, current.theirs
		title.Text = t("trade_open") .. "  ·  @" .. current.partner
		local seconds = current.countdown
		hint.Text = if seconds and seconds > 0 then string.format(t("trade_review"), seconds)
			elseif locked then t("trade_ready") else t("trade_hint")
		give.Text = string.format(t("trade_give"), digits(own.coins))
		receive.Text = string.format(t("trade_get"), digits(peer.coins))
		mine.Text, theirs.Text = status(own), status(peer)
		lock.Text, unlock.Text, confirm.Text = t("trade_lock"), t("trade_unlock"), t("trade_confirm")
		local canClickConfirm = not own.confirmed and not confirmPending
		confirm.Active = canClickConfirm
		confirm.AutoButtonColor = canClickConfirm
		apply.Text = t("trade_set")
		local data = if state then state.playerData else nil
		balance.Text = string.format(t("trade_balance"), digits(if data then data.availableCoins else 0))
		local items = if locked or not data then own.items else data.relics
		table.clear(choiceIds)
		for i, obj in ipairs(choices) do
			local item = items[i]
			obj.Visible = item ~= nil or i == 1
			obj.AutoButtonColor = not locked and item ~= nil
			local selected = false
			if item then
				choiceIds[i] = item.id
				for _, offered in ipairs(own.items) do
					selected = selected or item.id == offered.id
				end
			end
			obj.BackgroundColor3 = if selected then teal else slate
			obj.Text = if item then (if selected then "✓ " else "") .. describe(item) else t("trade_no_items")
		end
		for i, obj in ipairs(incoming) do
			local item = peer.items[i]
			obj.Visible = item ~= nil or i == 1
			obj.Text = if item then describe(item) else t("trade_no_items")
		end
	end

	open.Activated:Connect(function()
		onOpen()
		backdrop.Visible = true
		draw()
	end)
	cancel.Activated:Connect(function()
		if session then
			send("cancel", nil)
		else
			backdrop.Visible = false
			draw()
		end
	end)
	accept.Activated:Connect(function()
		send("accept", nil)
	end)
	unlock.Activated:Connect(function()
		send("unlock", nil)
	end)
	confirm.Activated:Connect(function()
		if confirmPending or (session and session.mine.confirmed) then
			return
		end
		confirmPending = true
		confirm.Active = false
		confirm.AutoButtonColor = false
		send("confirm", nil)
	end)
	apply.Activated:Connect(function()
		local amount = tonumber(input.Text)
		if not amount or not string.match(input.Text, "^%d+$") or amount > 9007199254740991
			or not state or amount > state.playerData.availableCoins then
			toast(t("trade_funds"))
			return
		end
		input.Text = digits(amount)
		send("coins", amount)
	end)
	lock.Activated:Connect(function()
		if session and input.Text ~= digits(session.mine.coins) then
			toast(t("trade_apply_first"))
			return
		end
		send("lock", nil)
	end)
	remote.OnClientEvent:Connect(function(snapshot: Snapshot?)
		local old = session
		session = snapshot
		confirmPending = false
		if not snapshot then
			backdrop.Visible = false
		elseif not old or old.mine.coins ~= snapshot.mine.coins then
			input.Text = digits(snapshot.mine.coins)
		end
		if old and snapshot and old.mine.locked and not snapshot.mine.locked then
			toast(t("trade_changed"))
		end
		draw()
	end)
	return function(nextState: GameTypes.StatePayload, language: Lang)
		state, lang = nextState, language
		if nextState.phase == "NIGHT_HAUNT" then
			backdrop.Visible = false
		end
		draw()
	end
end

return TradePanel
