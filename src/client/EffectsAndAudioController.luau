--!strict
-- src/client/EffectsAndAudioController.luau
-- Quản lý âm thanh SFX tổng hợp & cờ giảm chuyển động (ReduceMotion) cho Haunted Auction House

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local RelicModelBuilder = require(script.Parent:WaitForChild("RelicModelBuilder"))

local EffectsAndAudioController = {}

local sfxEnabled = true
local bgmEnabled = true
local bgmVolumeScale = 1.0
local sfxVolumeScale = 1.0
local currentMood = ""
local reduceMotion = false
local focusBinding = "HauntedAuctionLotFocus"
local focusing = false
local manualUntil = 0
local stickActive = false

-- Mỗi sự kiện giữ một Sound dùng lại suốt vòng đời client.
local preload: { Sound } = {}
local function sound(name: string, id: string, volume: number, looped: boolean?): Sound
	local audio = Instance.new("Sound")
	audio.Name = name
	audio.SoundId = "rbxassetid://" .. id
	audio.Volume = volume
	audio.Looped = looped == true
	audio.Parent = SoundService
	table.insert(preload, audio)
	return audio
end

-- Creator Store: DailySoundsFX (Heartbeat), Pro Sound Effects (các âm còn lại).
local sounds = {
	gavel = sound("Gavel", "9125573849", 0.72),
	bid = sound("Bid", "9119717523", 0.32),
	scan = sound("UVScan", "9118777437", 0.55),
	heartbeat = sound("Heartbeat", "132163421525060", 0.26, true),
	seal = sound("SealCast", "9116394545", 0.42),
	coins = sound("CoinGain", "9125509503", 0.28),
	shatter = sound("CurseBreak", "9114592102", 0.3),
}
local sfxList: { Sound } = {
	sounds.gavel,
	sounds.bid,
	sounds.scan,
	sounds.heartbeat,
	sounds.seal,
	sounds.coins,
	sounds.shatter,
}
local baseSfxVolumes: { [Sound]: number } = {}
for _, audio in ipairs(sfxList) do
	baseSfxVolumes[audio] = audio.Volume
end
-- Khi chưa upload nhạc riêng, giữ nền âm thanh cũ ở mức nhỏ.
local hasScore = GameConfig.BGM_ASSET_ID > 0
local bgm = sound("AuctionBGM", if hasScore then tostring(GameConfig.BGM_ASSET_ID) else "9116394545", 0, true)
local bgmTween: Tween? = nil
task.defer(function()
	pcall(function()
		ContentProvider:PreloadAsync(preload)
	end)
end)

local function syncBgmMood(state: GameTypes.StatePayload)
	local mood = if state.isBloodMoon then "BLOOD" elseif state.phase == "NIGHT_HAUNT" then "NIGHT" else "DAY"
	if mood == currentMood then
		return
	end
	currentMood = mood
	if not bgmEnabled or bgmVolumeScale <= 0 then
		bgm:Stop()
		return
	end
	local targetVol = if mood == "BLOOD" then 0.09 elseif mood == "NIGHT" then 0.07 else 0.04
	local targetSpeed = if mood == "BLOOD" then 0.24 elseif mood == "NIGHT" then 0.30 else 0.42
	if hasScore then
		targetVol = if mood == "BLOOD" then 0.18 elseif mood == "NIGHT" then 0.14 else 0.1
		targetSpeed = if mood == "BLOOD" then 0.84 elseif mood == "NIGHT" then 0.94 else 1
	end
	targetVol *= bgmVolumeScale
	if not bgm.IsPlaying then
		bgm.Volume = 0
		bgm.PlaybackSpeed = targetSpeed
		bgm:Play()
	end
	if bgmTween then
		bgmTween:Cancel()
	end
	bgmTween = TweenService:Create(bgm, TweenInfo.new(1.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
		Volume = targetVol,
		PlaybackSpeed = targetSpeed,
	})
	if bgmTween then
		bgmTween:Play()
	end
end

function EffectsAndAudioController.setBgmEnabled(enabled: boolean)
	bgmEnabled = enabled
	currentMood = ""
	if bgmTween then
		bgmTween:Cancel()
	end
	if not enabled then
		bgm:Stop()
	end
end

function EffectsAndAudioController.isBgmEnabled(): boolean
	return bgmEnabled
end

function EffectsAndAudioController.getBgmVolume(): number
	return bgmVolumeScale
end

function EffectsAndAudioController.setBgmVolume(vol: number)
	bgmVolumeScale = math.clamp(vol, 0, 1)
	bgmEnabled = bgmVolumeScale > 0
	if bgmTween then
		bgmTween:Cancel()
	end
	if not bgmEnabled then
		bgm:Stop()
		currentMood = ""
	else
		local baseVol = if currentMood == "BLOOD" then 0.09 elseif currentMood == "NIGHT" then 0.07 else 0.04
		if hasScore then
			baseVol = if currentMood == "BLOOD" then 0.18 elseif currentMood == "NIGHT" then 0.14 else 0.1
		end
		bgm.Volume = baseVol * bgmVolumeScale
		if not bgm.IsPlaying then
			bgm:Play()
		end
	end
end

function EffectsAndAudioController.getSfxVolume(): number
	return sfxVolumeScale
end

function EffectsAndAudioController.setSfxVolume(vol: number)
	sfxVolumeScale = math.clamp(vol, 0, 1)
	sfxEnabled = sfxVolumeScale > 0
	if not sfxEnabled then
		for _, audio in ipairs(sfxList) do
			audio:Stop()
		end
	else
		for _, audio in ipairs(sfxList) do
			audio.Volume = (baseSfxVolumes[audio] or 0.3) * sfxVolumeScale
		end
	end
end

local function play(audio: Sound, speed: number?)
	if not sfxEnabled or sfxVolumeScale <= 0 then
		return
	end
	audio.Volume = (baseSfxVolumes[audio] or 0.3) * sfxVolumeScale
	audio.PlaybackSpeed = speed or 1
	audio.TimePosition = 0
	audio:Play()
end

local danger = false

function EffectsAndAudioController.playHeartbeat(active: boolean)
	local beat = sounds.heartbeat
	if not active or not sfxEnabled then
		beat:Stop()
	elseif not beat.IsPlaying then
		play(beat, 1.08)
	end
end

function EffectsAndAudioController.playGavel(final: boolean)
	baseSfxVolumes[sounds.gavel] = if final then 0.95 else 0.72
	play(sounds.gavel, if final then 1 else 1.12)
end

function EffectsAndAudioController.playBid()
	play(sounds.bid)
end

function EffectsAndAudioController.playSealCast()
	play(sounds.seal)
end

function EffectsAndAudioController.playCoinGain()
	play(sounds.coins, 1.22)
end

function EffectsAndAudioController.playCurseBreak()
	play(sounds.shatter, 0.92)
end

function EffectsAndAudioController.playClick()
	play(sounds.bid, 1.25)
end

local function stopFocus()
	if focusing then
		RunService:UnbindFromRenderStep(focusBinding)
		focusing = false
	end
end

local function manualCamera()
	manualUntil = os.clock() + 0.45
	stopFocus()
end

UserInputService.InputBegan:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		manualCamera()
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
	if input.KeyCode == Enum.KeyCode.Thumbstick2 then
		stickActive = input.Position.Magnitude > 0.16
		if stickActive then
			manualCamera()
		end
	elseif input.Delta.Magnitude > 0 then
		local swipe = input.UserInputType == Enum.UserInputType.Touch and not processed
		local mouseLook = input.UserInputType == Enum.UserInputType.MouseMovement
			and UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default
		if swipe or mouseLook then
			manualCamera()
		end
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.Thumbstick2 then
		stickActive = false
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		manualCamera()
	end
end)

function EffectsAndAudioController.setSfxEnabled(enabled: boolean)
	sfxEnabled = enabled
	if not enabled then
		for _, audio in ipairs(sfxList) do
			audio:Stop()
		end
	elseif danger then
		EffectsAndAudioController.playHeartbeat(true)
	end
end

function EffectsAndAudioController.isSfxEnabled(): boolean
	return sfxEnabled
end

function EffectsAndAudioController.isReduceMotion(): boolean
	return reduceMotion or GuiService.ReducedMotionEnabled
end

type OrbMotion = { origin: CFrame, offset: number, face: SurfaceGui, lastFrame: number }
local moving: { [BasePart]: OrbMotion } = {}
local night = false
local motionConnection: RBXScriptConnection? = nil
local lamp: PointLight? = nil
local lampBrightness = 0
local vignette: ScreenGui? = nil

local function makeVignette(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "HauntVignette"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = -1
	local function edge(x: number, y: number, w: number, h: number, angle: number)
		local strip = Instance.new("Frame")
		strip.Active = false
		strip.BorderSizePixel = 0
		strip.Position = UDim2.fromScale(x, y)
		strip.Size = UDim2.fromScale(w, h)
		strip.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		strip.BackgroundTransparency = 0.79
		local fade = Instance.new("UIGradient")
		fade.Rotation = angle
		fade.Color = ColorSequence.new(Color3.fromRGB(176, 15, 57), Color3.fromRGB(95, 23, 160))
		fade.Transparency = NumberSequence.new(0, 1)
		fade.Parent = strip
		strip.Parent = gui
	end
	edge(0, 0, 0.12, 1, 0)
	edge(0.88, 0, 0.12, 1, 180)
	edge(0, 0, 1, 0.15, 90)
	edge(0, 0.85, 1, 0.15, -90)
	gui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	return gui
end

-- Hai đốm sáng cho thấy hướng nhìn của quả cầu, không cần thêm Part.
local function makeEyes(orb: BasePart): SurfaceGui
	local face = Instance.new("SurfaceGui")
	face.Name = "HauntEyes"
	face.Face = Enum.NormalId.Front
	face.CanvasSize = Vector2.new(128, 128)
	face.LightInfluence = 0
	face.MaxDistance = 42
	face.Active = false
	for _, side in ipairs({ -1, 1 }) do
		local eye = Instance.new("Frame")
		eye.AnchorPoint = Vector2.new(0.5, 0.5)
		eye.Position = UDim2.fromScale(0.5 + side * 0.17, 0.47)
		eye.Size = UDim2.fromScale(0.19, 0.07)
		eye.Rotation = -side * 18
		eye.BackgroundColor3 = Color3.fromRGB(255, 226, 174)
		eye.BorderSizePixel = 0
		eye.Parent = face
	end
	face.Parent = orb
	return face
end

local function releaseOrb(orb: BasePart, motion: OrbMotion)
	if orb.Parent then
		orb.CFrame = motion.origin
		RelicModelBuilder.syncTransform(orb)
	end
	motion.face:Destroy()
	moving[orb] = nil
end

local function resetLamp()
	local light = lamp
	if light and light.Parent then
		light.Brightness = lampBrightness
	end
	lamp = nil
end

local function stopNightMotion()
	if motionConnection then
		motionConnection:Disconnect()
		motionConnection = nil
	end
	for orb, motion in pairs(moving) do
		releaseOrb(orb, motion)
	end
	resetLamp()
end

local function animateNight()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	for orb, motion in pairs(moving) do
		if not orb.Parent or orb:GetAttribute("RelicState") ~= "CURSED" then
			releaseOrb(orb, motion)
			continue
		end
		if camera then
			local delta = motion.origin.Position - camera.CFrame.Position
			if camera.CFrame.LookVector:Dot(delta) < -2 or (delta.Magnitude > 32 and now - motion.lastFrame < 1 / 15) then
				continue
			end
		end
		motion.lastFrame = now
		local t = now + motion.offset
		local pos = motion.origin.Position + Vector3.new(
			0.12 * math.sin(t * 1.37), 0.42 + 0.22 * math.sin(t * 2.05) + 0.07 * math.sin(t * 3.31),
			0.09 * math.cos(t * 1.1)
		)
		if root and root:IsA("BasePart") then
			local target = root.Position + Vector3.new(0, 1, 0)
			local delta = target - pos
			if delta.X * delta.X + delta.Z * delta.Z > 0.001 then
				orb.CFrame = CFrame.lookAt(pos, target)
				RelicModelBuilder.syncTransform(orb)
				continue
			end
		end
		orb.CFrame = motion.origin + (pos - motion.origin.Position)
		RelicModelBuilder.syncTransform(orb)
	end
	local light = lamp
	if light and light.Parent then
		-- Chỉ hạ độ sáng cục bộ tối đa 16%, không bật/tắt đột ngột.
		local dip = 0.5 + 0.5 * math.sin(now * 4.2 + 0.65 * math.sin(now * 1.9))
		light.Brightness = lampBrightness * (1 - 0.16 * dip * dip)
	end
end

function EffectsAndAudioController.trackOrb(orb: BasePart, cursed: boolean, slot: number)
	local motion = moving[orb]
	if not night or not cursed or EffectsAndAudioController.isReduceMotion() then
		if motion then
			releaseOrb(orb, motion)
		end
	elseif not motion then
		moving[orb] = { origin = orb.CFrame, offset = slot * 1.71, face = makeEyes(orb), lastFrame = 0 }
	end
end

local function updateNight(state: GameTypes.StatePayload)
	night = state.phase == "NIGHT_HAUNT"
	local alert = false
	if night then
		for _, relic in ipairs(state.playerData.relics) do
			if relic.rarity == "CURSED" and not relic.sold and not relic.purified and relic.curseLevel > 70 then
				alert = true
				break
			end
		end
	end
	if danger ~= alert then
		danger = alert
		EffectsAndAudioController.playHeartbeat(alert)
		if alert and not vignette then
			vignette = makeVignette()
		end
		if vignette then
			vignette.Enabled = alert
		end
	end
	if not night or EffectsAndAudioController.isReduceMotion() then
		stopNightMotion()
		return
	end
	if not motionConnection then
		motionConnection = RunService.PreRender:Connect(animateNight)
	end
	if not alert then
		resetLamp()
	elseif not lamp or not lamp.Parent then
		local map = Workspace:FindFirstChild(GameConfig.MAP_FOLDER_NAME)
		local fixture = map and map:FindFirstChild("Chandelier")
		local light = fixture and fixture:FindFirstChild("WarmLight")
		if light and light:IsA("PointLight") then
			lamp = light
			lampBrightness = light.Brightness
		end
	end
end

local lastSealSerial = 0
local SEAL_DURATION = 1.2

local function playSealEffect(effect: GameTypes.SealEffect)
	if effect.serial <= lastSealSerial then
		return
	end
	lastSealSerial = effect.serial
	local map = Workspace:FindFirstChild(GameConfig.MAP_FOLDER_NAME)
	local ring = map and map:FindFirstChild("SealingAltarRing")
	local orbName = string.format("RelicOrb_%d_%d", effect.galleryIndex, effect.pedestalIndex)
	local orb = map and map:FindFirstChild(orbName)
	if not ring or not ring:IsA("BasePart") or not orb or not orb:IsA("BasePart") then
		return
	end

	local reduced = EffectsAndAudioController.isReduceMotion()
	local source = Instance.new("Attachment")
	source.Name = "SealOrigin"
	source.CFrame = CFrame.Angles(0, 0, math.pi / 2)
	source.Position = Vector3.new(0, ring.Size.Y / 2, 0)
	source.Parent = ring
	local target = Instance.new("Attachment")
	target.Name = "SealTarget"
	target.CFrame = CFrame.Angles(0, 0, math.pi / 2)
	target.Parent = orb
	-- Beam và ParticleEmitter được dọn cùng hai Attachment, kể cả khi map biến mất.
	Debris:AddItem(source, SEAL_DURATION)
	Debris:AddItem(target, SEAL_DURATION)

	local skin = GameConfig.getSkinSpec(effect.skinId)
	local c0 = Color3.fromRGB(skin.sealA[1], skin.sealA[2], skin.sealA[3])
	local c1 = Color3.fromRGB(skin.sealB[1], skin.sealB[2], skin.sealB[3])
	local beam = Instance.new("Beam")
	beam.Name = "SealEnergy"
	beam.Attachment0 = source
	beam.Attachment1 = target
	beam.FaceCamera = true
	beam.LightInfluence = 0
	beam.LightEmission = 0.85
	beam.Segments = 12
	beam.CurveSize0 = 3.5
	beam.CurveSize1 = -2.5
	beam.Width0 = if reduced then 0.11 else 0.35
	beam.Width1 = if reduced then 0.11 else 0.18
	beam.Color = ColorSequence.new(c0, c1)
	beam.Transparency = NumberSequence.new(if reduced then 0.48 else 0.06)
	beam.Parent = source
	if reduced then
		return
	end

	local burst = Instance.new("ParticleEmitter")
	burst.Name = "SealBurst"
	burst.Enabled = false
	burst.Rate = 0
	burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	burst.Color = ColorSequence.new(c1, c0)
	burst.Size = NumberSequence.new(0.48, 0)
	burst.Transparency = NumberSequence.new(0.05, 1)
	burst.LightEmission = 1
	burst.Lifetime = NumberRange.new(0.38, 0.8)
	burst.Speed = NumberRange.new(2, 6)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Parent = target
	burst:Emit(18)

	task.defer(function()
		local elapsed = 0
		while elapsed < SEAL_DURATION do
			elapsed += RunService.Heartbeat:Wait()
			if not source.Parent or not target.Parent then
				break
			end
			if EffectsAndAudioController.isReduceMotion() then
				burst:Clear()
				break
			end
			local fade = math.clamp((SEAL_DURATION - elapsed) / 0.55, 0, 1)
			beam.Width0 = 0.35 * fade
			beam.Width1 = 0.18 * fade
		end
		source:Destroy()
		target:Destroy()
	end)
end

function EffectsAndAudioController.syncState(state: GameTypes.StatePayload, previous: GameTypes.StatePayload?)
	syncBgmMood(state)
	updateNight(state)
	if state.phase == "NIGHT_HAUNT" and state.sealEffect then
		playSealEffect(state.sealEffect)
	end
	if not previous then
		return
	end
	local current = state.playerData
	local old = previous.playerData
	if state.phase == "BIDDING" and previous.phase == "BIDDING" and state.activeVaultIndex == previous.activeVaultIndex then
		local index = state.activeVaultIndex
		local vault = state.vaults[index]
		local prior = previous.vaults[index]
		if vault and prior and vault.highestBidderId == Players.LocalPlayer.UserId and vault.currentBid > prior.currentBid then
			EffectsAndAudioController.playBid()
		end
	end
	if current.purifiedTotal > old.purifiedTotal then
		EffectsAndAudioController.playSealCast()
	elseif state.phase == "NIGHT_HAUNT" and previous.phase == "NIGHT_HAUNT"
		and (current.sanity < old.sanity or (current.sanity == 50 and old.sanity <= GameConfig.HAUNT_SANITY_PENALTY
			and #current.relics < #old.relics)) then
		EffectsAndAudioController.playCurseBreak()
	elseif current.coins - old.coins > math.max(old.passiveIncome, current.passiveIncome) then
		-- Bỏ qua khoản thu nhập thụ động mỗi giây.
		EffectsAndAudioController.playCoinGain()
	end
end

local function applyMotionPreference()
	if EffectsAndAudioController.isReduceMotion() then
		stopFocus()
		stopNightMotion()
	end
end

function EffectsAndAudioController.setReduceMotion(enabled: boolean)
	reduceMotion = enabled
	applyMotionPreference()
end

GuiService:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(applyMotionPreference)

local function canFocus(camera: Camera): boolean
	return not EffectsAndAudioController.isReduceMotion()
		and not UserInputService.VREnabled
		and not stickActive
		and os.clock() >= manualUntil
		and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter
		and camera.CameraType == Enum.CameraType.Custom
		and (camera.Focus.Position - camera.CFrame.Position).Magnitude > 1
end

function EffectsAndAudioController.focusVault(vault: BasePart?)
	stopFocus()
	local camera = Workspace.CurrentCamera
	if not vault or not camera or not canFocus(camera) then
		return
	end
	local start = camera.CFrame
	local offset = vault.Position - start.Position
	if offset.Magnitude < 1 then
		return
	end
	local angle = math.acos(math.clamp(start.LookVector:Dot(offset.Unit), -1, 1))
	if angle < math.rad(1) then
		return
	end
	local target = CFrame.lookAt(start.Position, vault.Position)
	local fraction = math.min(1, math.rad(22) / angle)
	local elapsed = 0
	focusing = true
	RunService:BindToRenderStep(focusBinding, Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		if Workspace.CurrentCamera ~= camera or not canFocus(camera) then
			stopFocus()
			return
		end
		elapsed += dt
		local t = math.min(elapsed / 0.6, 1)
		local eased = t * t * (3 - 2 * t)
		local direction = start:Lerp(target, fraction * eased).LookVector
		-- Giữ vị trí do camera mặc định tính theo nhân vật, chỉ chỉnh hướng nhìn.
		local position = camera.CFrame.Position
		camera.CFrame = CFrame.lookAt(position, position + direction)
		if t >= 1 then
			stopFocus()
		end
	end)
end

function EffectsAndAudioController.playUvScan(beacon: BasePart?, skinId: string?)
	play(sounds.scan)
	if not beacon or EffectsAndAudioController.isReduceMotion() then
		return
	end

	-- Hai đầu tia cùng nằm trên mặt trước kho, di chuyển trong hệ tọa độ beacon.
	local left = Instance.new("Attachment")
	local right = Instance.new("Attachment")
	local halfWidth = beacon.Size.X * 0.76
	local depth = beacon.Size.Z / 2 + 0.12
	left.Position = Vector3.new(-halfWidth, 0, depth)
	right.Position = Vector3.new(halfWidth, 0, depth)
	left.Parent = beacon
	right.Parent = beacon

	local skin = GameConfig.getSkinSpec(skinId)
	local beam = Instance.new("Beam")
	beam.Name = "UVSweep"
	beam.Attachment0 = left
	beam.Attachment1 = right
	beam.FaceCamera = true
	beam.LightEmission = 0.85
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(
		Color3.fromRGB(skin.uvA[1], skin.uvA[2], skin.uvA[3]),
		Color3.fromRGB(skin.uvB[1], skin.uvB[2], skin.uvB[3])
	)
	beam.Transparency = NumberSequence.new(0.06)
	beam.Width0 = 0.24
	beam.Width1 = 0.24
	beam.Parent = left
	Debris:AddItem(left, 1)
	Debris:AddItem(right, 1)

	task.defer(function()
		local elapsed = 0
		repeat
			elapsed += RunService.Heartbeat:Wait()
			if not left.Parent or not right.Parent or EffectsAndAudioController.isReduceMotion() then
				break
			end
			local t = math.min(elapsed / 0.48, 1)
			local y = -7 * t
			left.Position = Vector3.new(-halfWidth, y, depth)
			right.Position = Vector3.new(halfWidth, y, depth)
			beam.Width0 = 0.24 * math.min(1, (1 - t) * 4)
			beam.Width1 = beam.Width0
		until elapsed >= 0.48
		left:Destroy()
		right:Destroy()
	end)
end

return EffectsAndAudioController
