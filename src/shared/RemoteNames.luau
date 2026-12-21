--!strict
-- src/shared/RemoteNames.luau
-- Hợp đồng tên RemoteEvents đồng bộ giữa Server & Client

local RemoteNames = {
	FOLDER_NAME = "HauntedAuctionRemotes",
	PEEK_VAULT = "PeekVault",
	PLACE_BID = "PlaceBid",
	NIGHT_ACTION = "NightAction",
	TRADE_ACTION = "TradeAction",
	SHOP_ACTION = "ShopAction",
	MONETIZE_REQUEST = "MonetizeRequest",
	SET_LANGUAGE = "SetLanguage",
	STATE_SYNC = "StateSync",
	TOAST_NOTIFY = "ToastNotify",
}

return RemoteNames
