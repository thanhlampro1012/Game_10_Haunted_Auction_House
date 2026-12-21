--!strict
-- src/client/WorldAnimator.luau
-- Hoạt ảnh búa đấu giá 3D, bảng đấu giá NPC Bot, tia thắng kho và ProximityPrompt song song với HUD

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local Localization = require(Shared:WaitForChild("Localization"))

local EffectsAndAudioController = require(script.Parent:WaitForChild("EffectsAndAudioController"))

export type WorldRemotes = {
	peekVault: RemoteEvent,
	placeBid: RemoteEvent,
	nightAction: RemoteEvent,
	tradeAction: RemoteEvent,
}

local WorldAnimator = {}

local gavelOrigins: { [BasePart]: CFrame } = {}
local gavelBusy = false
local paddleOrigins: { [string]: CFrame } = {}
local paddleBubbles: { [string]: { gui: BillboardGui, label: TextLabel } } = {}
local lastWinSerial = 0

local vaultPrompts: { [number]: ProximityPrompt } = {}
local altarPrompt: ProximityPrompt? = nil
local galleryPrompts: { [number]: ProximityPrompt } = {}
local galleryOwners: { [number]: number } = {}
local currentStateRef: GameTypes.StatePayload? = nil
local remotesRef: WorldRemotes? = nil

local function getMap(): Folder?
	local map = Workspace:FindFirstChild(GameConfig.MAP_FOLDER_NAME)
	if map and map:IsA("Folder") then
		return map
	end
	return nil
end

function WorldAnimator.playGavelStrike(finalStrike: boolean)
	if gavelBusy or EffectsAndAudioController.isReduceMotion() then
		return
	end
	local map = getMap()
	if not map then
		return
	end
	local names = { "AuctionGavel", "GavelBandTop", "GavelBandBase", "GavelHandle", "GavelGrip" }
	local parts: { BasePart } = {}
	for _, n in ipairs(names) do
		local p = map:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			if not gavelOrigins[p] then
				gavelOrigins[p] = p.CFrame
			end
			table.insert(parts, p)
		end
	end
	if #parts == 0 then
		return
	end
	local pivot = Vector3.new(9.2, 5.75, -16.8)
	gavelBusy = true
	task.defer(function()
		local dur = if finalStrike then 0.34 else 0.24
		local elapsed = 0
		while elapsed < dur do
			elapsed += RunService.Heartbeat:Wait()
			local t = math.clamp(elapsed / dur, 0, 1)
			local angle = if t < 0.55 then math.rad(28 * (t / 0.55)) else math.rad(28 * (1 - (t - 0.55) / 0.45))
			local rot = CFrame.new(pivot) * CFrame.Angles(0, 0, -angle) * CFrame.new(-pivot)
			for _, p in ipairs(parts) do
				local origin = gavelOrigins[p]
				if origin and p.Parent then
					p.CFrame = rot * origin
				end
			end
		end
		for _, p in ipairs(parts) do
			local origin = gavelOrigins[p]
			if origin and p.Parent then
				p.CFrame = origin
			end
		end
		gavelBusy = false
	end)
end

local function ensureBubble(map: Folder, botName: string): { gui: BillboardGui, label: TextLabel }?
	local existing = paddleBubbles[botName]
	if existing and existing.gui.Parent then
		return existing
	end
	local head = map:FindFirstChild("BotHead_" .. botName)
	if not head or not head:IsA("BasePart") then
		return nil
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "BotSpeech"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(170, 44)
	gui.StudsOffset = Vector3.new(0, 2.2, 0)
	gui.MaxDistance = 48
	gui.LightInfluence = 0
	gui.Enabled = false
	gui.Parent = head

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(22, 18, 38)
	lbl.BackgroundTransparency = 0.1
	lbl.TextColor3 = Color3.fromRGB(254, 240, 138)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextWrapped = true
	lbl.Text = ""
	lbl.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = lbl
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize, limit.MaxTextSize = 8, 12
	limit.Parent = lbl

	local pack = { gui = gui, label = lbl }
	paddleBubbles[botName] = pack
	return pack
end

local function syncBotPaddles(state: GameTypes.StatePayload, lang: Localization.Lang)
	local map = getMap()
	if not map then
		return
	end
	local activeVault = state.vaults[state.activeVaultIndex]
	local leaderId = if state.phase == "BIDDING" and activeVault and activeVault.leaderIsBot then activeVault.highestBidderId else nil
	local reactionMap: { [string]: string } = {}
	if state.bidReactions then
		for _, r in ipairs(state.bidReactions) do
			reactionMap[r.name] = string.format(Localization.t(lang, r.key), r.name)
		end
	end
	local reduced = EffectsAndAudioController.isReduceMotion()
	for _, bot in ipairs(GameConfig.AI_BOTS) do
		local paddle = map:FindFirstChild("BotPaddle_" .. bot.name)
		if paddle and paddle:IsA("BasePart") then
			if not paddleOrigins[bot.name] then
				paddleOrigins[bot.name] = paddle.CFrame
			end
			local raised = leaderId == bot.id
			paddle.Material = if raised then Enum.Material.Neon else Enum.Material.Marble
			paddle.Color = if raised then Color3.fromRGB(250, 204, 21) else Color3.fromRGB(122, 107, 106)
			local lift = if raised and not reduced then 1.35 else 0
			paddle.CFrame = paddleOrigins[bot.name] + Vector3.new(0, lift, 0)
		end
		local bubble = ensureBubble(map, bot.name)
		if bubble then
			local text = reactionMap[bot.name]
			bubble.gui.Enabled = state.phase == "BIDDING" and text ~= nil
			if text then
				bubble.label.Text = text
			end
		end
	end
end

local function playVaultWinBeam(effect: GameTypes.VaultWinEffect)
	if effect.serial <= lastWinSerial then
		return
	end
	lastWinSerial = effect.serial
	if EffectsAndAudioController.isReduceMotion() then
		return
	end
	local map = getMap()
	local beacon = map and map:FindFirstChild("VaultBeacon_" .. tostring(effect.vaultIndex))
	local gallery = map and map:FindFirstChild("GalleryBase_" .. tostring(effect.galleryIndex))
	if not beacon or not beacon:IsA("BasePart") or not gallery or not gallery:IsA("BasePart") then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Parent = beacon
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 2.5, 0)
	a1.Parent = gallery
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Width0, beam.Width1 = 0.4, 0.2
	beam.Color = ColorSequence.new(Color3.fromRGB(250, 204, 21), Color3.fromRGB(255, 255, 255))
	beam.Parent = a0
	Debris:AddItem(a0, 1.0)
	Debris:AddItem(a1, 1.0)
end

local function makePrompt(parent: BasePart, name: string, keyCode: Enum.KeyCode, maxDist: number): ProximityPrompt
	local old = parent:FindFirstChild(name)
	if old and old:IsA("ProximityPrompt") then
		return old
	end
	local pp = Instance.new("ProximityPrompt")
	pp.Name = name
	pp.KeyboardKeyCode = keyCode
	pp.MaxActivationDistance = maxDist
	pp.RequiresLineOfSight = false
	pp.HoldDuration = 0
	pp.Enabled = false
	pp.Parent = parent
	return pp
end

local function ensurePrompts(map: Folder)
	for idx = 1, 3 do
		local vault = map:FindFirstChild("Vault_" .. tostring(idx))
		if vault and vault:IsA("BasePart") and (not vaultPrompts[idx] or vaultPrompts[idx].Parent ~= vault) then
			local pp = makePrompt(vault, "VaultPrompt", Enum.KeyCode.E, 14)
			vaultPrompts[idx] = pp
			pp.Triggered:Connect(function()
				local st = currentStateRef
				local rem = remotesRef
				if not st or not rem then
					return
				end
				if st.phase == "PEEK" then
					rem.peekVault:FireServer(idx)
					local beacon = map:FindFirstChild("VaultBeacon_" .. tostring(idx))
					EffectsAndAudioController.playUvScan(if beacon and beacon:IsA("BasePart") then beacon else nil, st.playerData.equippedSkin)
				elseif st.phase == "BIDDING" and st.activeVaultIndex == idx then
					rem.placeBid:FireServer(idx, GameConfig.BID_INCREMENTS[1])
				end
			end)
		end
	end

	local ring = map:FindFirstChild("SealingAltarRing")
	if ring and ring:IsA("BasePart") and (not altarPrompt or altarPrompt.Parent ~= ring) then
		local pp = makePrompt(ring, "AltarSealPrompt", Enum.KeyCode.E, 13)
		altarPrompt = pp
		pp.Triggered:Connect(function()
			local st = currentStateRef
			local rem = remotesRef
			if not st or not rem or st.phase ~= "NIGHT_HAUNT" then
				return
			end
			local worst: GameTypes.RelicItem? = nil
			for _, rel in ipairs(st.playerData.relics) do
				if rel.rarity == "CURSED" and not rel.purified and not rel.sold then
					if not worst or rel.curseLevel > worst.curseLevel then
						worst = rel
					end
				end
			end
			if worst then
				rem.nightAction:FireServer("seal", worst.id)
			end
		end)
	end

	for g = 1, GameConfig.GALLERY_SLOTS do
		local base = map:FindFirstChild("GalleryBase_" .. tostring(g))
		if base and base:IsA("BasePart") and (not galleryPrompts[g] or galleryPrompts[g].Parent ~= base) then
			local pp = makePrompt(base, "GalleryTradePrompt", Enum.KeyCode.E, 13)
			galleryPrompts[g] = pp
			pp.Triggered:Connect(function()
				local st = currentStateRef
				local rem = remotesRef
				local ownerId = galleryOwners[g]
				if not st or not rem or not ownerId or ownerId == Players.LocalPlayer.UserId then
					return
				end
				if st.phase ~= "NIGHT_HAUNT" then
					rem.tradeAction:FireServer("invite", 0, 0, GameConfig.tradeTargetId(ownerId))
				end
			end)
		end
	end
end

function WorldAnimator.init(remotes: WorldRemotes)
	remotesRef = remotes
	local map = getMap()
	if map then
		ensurePrompts(map)
	end
end

local function syncPrompts(state: GameTypes.StatePayload, lang: Localization.Lang)
	local map = getMap()
	if map then
		ensurePrompts(map)
	end
	for idx, pp in pairs(vaultPrompts) do
		if state.phase == "PEEK" then
			pp.Enabled = true
			pp.ActionText = Localization.t(lang, "prompt_peek")
			pp.ObjectText = Localization.t(lang, "vault_" .. tostring(idx))
		elseif state.phase == "BIDDING" and state.activeVaultIndex == idx then
			pp.Enabled = true
			pp.ActionText = string.format(Localization.t(lang, "prompt_bid"), GameConfig.BID_INCREMENTS[1])
			pp.ObjectText = Localization.t(lang, "vault_" .. tostring(idx))
		else
			pp.Enabled = false
		end
	end

	if altarPrompt then
		local hasCursed = false
		if state.phase == "NIGHT_HAUNT" then
			for _, rel in ipairs(state.playerData.relics) do
				if rel.rarity == "CURSED" and not rel.purified and not rel.sold then
					hasCursed = true
					break
				end
			end
		end
		altarPrompt.Enabled = hasCursed
		altarPrompt.ActionText = Localization.t(lang, "prompt_seal")
		altarPrompt.ObjectText = Localization.t(lang, "phase_night")
	end

	table.clear(galleryOwners)
	local localId = Players.LocalPlayer.UserId
	local ownerNameBySlot: { [number]: string } = {}
	for _, g in ipairs(state.galleries) do
		galleryOwners[g.slotIndex] = g.ownerId
		ownerNameBySlot[g.slotIndex] = g.ownerName
	end
	for g, pp in pairs(galleryPrompts) do
		local ownerId = galleryOwners[g]
		local canInvite = state.phase ~= "NIGHT_HAUNT" and ownerId ~= nil and ownerId ~= localId
		pp.Enabled = canInvite
		if canInvite then
			pp.ActionText = Localization.t(lang, "prompt_trade")
			pp.ObjectText = ownerNameBySlot[g] or ""
		end
	end
end

function WorldAnimator.syncState(state: GameTypes.StatePayload, lang: Localization.Lang)
	currentStateRef = state
	syncBotPaddles(state, lang)
	syncPrompts(state, lang)
	if state.lastAuctionWinner then
		playVaultWinBeam(state.lastAuctionWinner)
	end
end

return WorldAnimator
