--!strict
-- src/client/WaypointController.luau
-- Diem danh dau 3D (BillboardGui kem khoang cach) cho Kho dau gia, Ban tho phong an & Phong trung bay

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local Localization = require(Shared:WaitForChild("Localization"))
local EffectsAndAudioController = require(script.Parent:WaitForChild("EffectsAndAudioController"))

type StatePayload = GameTypes.StatePayload
type Lang = Localization.Lang

local WaypointController = {}

local cachedMap: Instance? = nil
local vaultLabels: { [number]: TextLabel } = {}
local altarLabel: TextLabel? = nil
local galleryLabel: TextLabel? = nil
local gallerySlotAttached = 0

local function makeBeacon(part: BasePart, name: string, offsetY: number, width: number, col: Color3): TextLabel
	local old = part:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = name
	bb.Size = UDim2.new(0, width, 0, 28)
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 140
	bb.Enabled = false
	bb.Parent = part

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	lbl.BackgroundTransparency = 0.22
	lbl.TextColor3 = col
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Text = ""
	lbl.Parent = bb

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = lbl
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = 1.5
	s.Parent = lbl
	local cap = Instance.new("UITextSizeConstraint")
	cap.MinTextSize = 9
	cap.MaxTextSize = 13
	cap.Parent = lbl
	return lbl
end

local function destroyBeacon(lbl: TextLabel?)
	if lbl and lbl.Parent then
		lbl.Parent:Destroy()
	end
end

local function setBeaconState(lbl: TextLabel?, visible: boolean, text: string?, color: Color3?)
	if not lbl or not lbl.Parent then
		return
	end
	local bb = lbl.Parent
	if bb and bb:IsA("BillboardGui") then
		bb.Enabled = visible
	end
	if visible and text then
		lbl.Text = text
	end
	if color then
		lbl.TextColor3 = color
		local st = lbl:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = color
		end
	end
end

local function getPlayerPos(): Vector3?
	local char = Players.LocalPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	return nil
end

local function withDist(lbl: TextLabel?, text: string, myPos: Vector3?): string
	if not (lbl and myPos) then
		return text
	end
	local bb = lbl.Parent
	local part = if bb then bb.Parent else nil
	if part and part:IsA("BasePart") then
		local dist = math.floor((part.Position - myPos).Magnitude + 0.5)
		return text .. " · " .. tostring(dist) .. "m"
	end
	return text
end

function WaypointController.cleanup()
	for i, lbl in pairs(vaultLabels) do
		destroyBeacon(lbl)
		vaultLabels[i] = nil
	end
	destroyBeacon(altarLabel)
	destroyBeacon(galleryLabel)
	altarLabel = nil
	galleryLabel = nil
	gallerySlotAttached = 0
	cachedMap = nil
end

function WaypointController.update(state: StatePayload, lang: Lang)
	local map = Workspace:FindFirstChild(GameConfig.MAP_FOLDER_NAME)
	if not map then
		return
	end
	if cachedMap ~= map then
		WaypointController.cleanup()
		cachedMap = map
	end

	local reduced = EffectsAndAudioController.isReduceMotion()
	if reduced then
		for _, lbl in pairs(vaultLabels) do
			setBeaconState(lbl, false, nil, nil)
		end
		setBeaconState(altarLabel, false, nil, nil)
		setBeaconState(galleryLabel, false, nil, nil)
		return
	end

	local myPos = getPlayerPos()
	for i = 1, 3 do
		local existing = vaultLabels[i]
		if not existing or not existing.Parent then
			local vaultPart = map:FindFirstChild("Vault_" .. tostring(i))
			if vaultPart and vaultPart:IsA("BasePart") then
				vaultLabels[i] = makeBeacon(vaultPart, "WpVault", 6.2, 134, Color3.fromRGB(250, 204, 21))
			end
		end
		local vSnap = state.vaults[i]
		local showPeek = state.phase == "PEEK" and vSnap ~= nil and not vSnap.scanned
		local showBid = state.phase == "BIDDING" and state.activeVaultIndex == i
		if showBid then
			setBeaconState(vaultLabels[i], true, withDist(vaultLabels[i], Localization.t(lang, "wp_vault_bid"), myPos), Color3.fromRGB(250, 204, 21))
		elseif showPeek then
			setBeaconState(vaultLabels[i], true, withDist(vaultLabels[i], Localization.t(lang, "wp_vault_peek"), myPos), Color3.fromRGB(192, 132, 252))
		else
			setBeaconState(vaultLabels[i], false, nil, nil)
		end
	end

	if not altarLabel or not altarLabel.Parent then
		local altar = map:FindFirstChild("SealingAltarRing")
		if altar and altar:IsA("BasePart") then
			altarLabel = makeBeacon(altar, "WpAltar", 4.4, 140, Color3.fromRGB(56, 189, 248))
		end
	end
	local hasUnpurifiedCurse = false
	for _, rel in ipairs(state.playerData.relics) do
		if rel.rarity == "CURSED" and not rel.purified and not rel.sold then
			hasUnpurifiedCurse = true
			break
		end
	end
	setBeaconState(
		altarLabel,
		state.phase == "NIGHT_HAUNT" and hasUnpurifiedCurse,
		withDist(altarLabel, Localization.t(lang, "wp_altar_seal"), myPos),
		Color3.fromRGB(56, 189, 248)
	)

	local mySlot = 0
	local myUserId = Players.LocalPlayer.UserId
	for _, g in ipairs(state.galleries) do
		if g.ownerId == myUserId then
			mySlot = g.slotIndex
			break
		end
	end
	if mySlot ~= gallerySlotAttached or not galleryLabel or not galleryLabel.Parent then
		destroyBeacon(galleryLabel)
		galleryLabel = nil
		gallerySlotAttached = mySlot
		if mySlot > 0 then
			local gBase = map:FindFirstChild("GalleryBase_" .. tostring(mySlot))
			if gBase and gBase:IsA("BasePart") then
				galleryLabel = makeBeacon(gBase, "WpGallery", 4.8, 136, Color3.fromRGB(74, 222, 128))
			end
		end
	end
	setBeaconState(
		galleryLabel,
		state.phase == "SETTLEMENT" and mySlot > 0,
		withDist(galleryLabel, Localization.t(lang, "wp_gallery_home"), myPos),
		Color3.fromRGB(74, 222, 128)
	)
end

return WaypointController
