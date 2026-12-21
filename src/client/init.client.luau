--!strict
-- src/client/init.client.luau
-- Điểm khởi chạy Client cho Game 10: Haunted Auction House

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemoteNames = require(Shared:WaitForChild("RemoteNames"))

local HudController = require(script:WaitForChild("HudController"))

local remotesFolder = ReplicatedStorage:WaitForChild(RemoteNames.FOLDER_NAME)

local function waitRemote(name: string): RemoteEvent
	return remotesFolder:WaitForChild(name) :: RemoteEvent
end

HudController.init({
	peekVault = waitRemote(RemoteNames.PEEK_VAULT),
	placeBid = waitRemote(RemoteNames.PLACE_BID),
	nightAction = waitRemote(RemoteNames.NIGHT_ACTION),
	tradeAction = waitRemote(RemoteNames.TRADE_ACTION),
	shopAction = waitRemote(RemoteNames.SHOP_ACTION),
	monetizeRequest = waitRemote(RemoteNames.MONETIZE_REQUEST),
	setLanguage = waitRemote(RemoteNames.SET_LANGUAGE),
	stateSync = waitRemote(RemoteNames.STATE_SYNC),
	toastNotify = waitRemote(RemoteNames.TOAST_NOTIFY),
})
