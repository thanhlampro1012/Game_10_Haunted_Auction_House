--!strict
-- src/server/LeaderboardService.luau
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserService = game:GetService("UserService")

local DataProfileService = require(script.Parent:WaitForChild("DataProfileService"))

local LeaderboardService = {}
local LIMIT = 10
local medals = { Color3.fromRGB(255, 211, 96), Color3.fromRGB(214, 229, 250), Color3.fromRGB(255, 164, 109) }

type Score = { userId: number, value: number }
type Row = { name: TextLabel, value: TextLabel }
type Board = {
	surface: SurfaceGui,
	rows: { Row },
	storeName: string,
	stat: "coins" | "purifiedTotal",
	written: { [number]: number },
}
local boards: { Board } = {}
local names: { [number]: string } = {}
local busy = false

local function label(surface: SurfaceGui, name: string, x: number, y: number, width: number, height: number): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.Position = UDim2.fromOffset(x, y)
	item.Size = UDim2.fromOffset(width, height)
	item.BackgroundTransparency = 1
	item.Font = Enum.Font.GothamBold
	item.TextColor3 = Color3.fromRGB(245, 241, 255)
	item.TextScaled = true
	item.Text = ""
	item.Parent = surface
	return item
end

local function addBoard(map: Folder, partName: string, storeName: string, stat: "coins" | "purifiedTotal")
	local part = map:FindFirstChild(partName)
	local surface = part and part:FindFirstChild("Rankings")
	if not surface or not surface:IsA("SurfaceGui") then
		warn("[Leaderboard] Missing SurfaceGui", partName)
		return
	end
	-- Tiêu đề và phạm vi do HUD dịch riêng theo ngôn ngữ của từng người.
	label(surface, "Heading", 28, 16, 904, 58).TextColor3 = medals[1]
	label(surface, "Scope", 28, 82, 904, 32).TextColor3 = Color3.fromRGB(145, 233, 218)
	local rows: { Row } = {}
	for rank = 1, LIMIT do
		local y = 132 + (rank - 1) * 64
		local badge = label(surface, "Rank" .. rank, 30, y, 52, 52)
		badge.Text = tostring(rank)
		if rank <= 3 then
			badge.BackgroundColor3 = medals[rank]
			badge.BackgroundTransparency = 0
			badge.TextColor3 = Color3.fromRGB(35, 24, 53)
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = badge
		end
		local name = label(surface, "Name" .. rank, 110, y + 3, 509, 46)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local value = label(surface, "Value" .. rank, 635, y + 3, 295, 46)
		value.TextXAlignment = Enum.TextXAlignment.Right
		value.TextColor3 = medals[rank] or Color3.fromRGB(169, 239, 224)
		rows[rank] = { name = name, value = value }
	end
	local board: Board = { surface = surface, rows = rows, storeName = storeName, stat = stat, written = {} }
	table.insert(boards, board)
end

function LeaderboardService.init(map: Folder)
	local suffix = if RunService:IsStudio() then "_STUDIO" else ""
	addBoard(map, "Leaderboard_Coins", "HauntedAuction_LB_Coins_v1" .. suffix, "coins")
	addBoard(map, "Leaderboard_Purified", "HauntedAuction_LB_Purified_v1" .. suffix, "purifiedTotal")
end

local function display(board: Board, scores: { Score }, global: boolean)
	board.surface:SetAttribute("Global", global)
	for rank, row in ipairs(board.rows) do
		local score = scores[rank]
		if score then
			row.name.Text = names[score.userId] or ("#" .. tostring(score.userId))
			local digits = string.reverse(string.format("%.0f", score.value))
			row.value.Text = digits:gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", "")
		else
			row.name.Text = ""
			row.value.Text = ""
		end
	end
end

local function scoreFor(board: Board, player: Player): number
	local profile = DataProfileService.get(player)
	return if board.stat == "coins" then profile.coins else profile.purifiedTotal
end

local function roomScores(board: Board, leaving: Player?): { Score }
	local scores: { Score } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= leaving and DataProfileService.isReady(player) then
			names[player.UserId] = player.Name
			table.insert(scores, { userId = player.UserId, value = scoreFor(board, player) })
		end
	end
	table.sort(scores, function(a: Score, b: Score)
		if a.value == b.value then
			return a.userId < b.userId
		end
		return a.value > b.value
	end)
	return scores
end

-- Cập nhật bảng phòng khi có người vào/ra mà không truy cập dịch vụ mạng.
function LeaderboardService.refreshRoom(leaving: Player?)
	if leaving then
		names[leaving.UserId] = nil
	end
	for _, board in ipairs(boards) do
		if leaving then
			board.written[leaving.UserId] = nil
		end
		if not board.surface:GetAttribute("Global") then
			display(board, roomScores(board, leaving), false)
		end
	end
end

local function globalScores(board: Board): { Score }
	local store = DataStoreService:GetOrderedDataStore(board.storeName)
	for _, player in ipairs(Players:GetPlayers()) do
		if not DataProfileService.canPublishScore(player) then
			continue
		end
		local id = player.UserId
		local value = scoreFor(board, player)
		if board.written[id] ~= value then
			-- Số dư có thể giảm sau khi mua hàng hoặc thắng đấu giá.
			store:SetAsync(tostring(id), value)
			if DataProfileService.isReady(player) then
				board.written[id] = value
			end
		end
	end
	local scores: { Score } = {}
	for _, entry in ipairs(store:GetSortedAsync(false, LIMIT):GetCurrentPage()) do
		local id = tonumber(entry.key)
		if id and id > 0 and type(entry.value) == "number" then
			table.insert(scores, { userId = id, value = entry.value })
		end
	end
	return scores
end

local function refresh()
	local global = false
	local currentNames: { [number]: string } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if DataProfileService.canPublishScore(player) then
			global = true
			currentNames[player.UserId] = player.Name
		end
	end
	local results: { [Board]: { Score }? } = {}
	local missing: { number } = {}
	for _, board in ipairs(boards) do
		if global then
			local ok, scores = pcall(globalScores, board)
			if ok then
				results[board] = scores
				for _, score in ipairs(scores) do
					local id = score.userId
					currentNames[id] = currentNames[id] or names[id]
					if not currentNames[id] and not table.find(missing, id) then
						table.insert(missing, id)
					end
				end
			else
				warn("[Leaderboard]", board.storeName, scores)
			end
		end
	end
	if #missing > 0 then
		local ok, users = pcall(function()
			return UserService:GetUserInfosByUserIdsAsync(missing)
		end)
		if ok then
			for _, user in ipairs(users) do
				currentNames[user.Id] = user.Username
			end
		end
	end
	-- Chỉ cache tên của Top 10 toàn cầu, không giữ danh sách người chơi cũ của phòng.
	names = {}
	for _, scores in pairs(results) do
		if scores then
			for _, score in ipairs(scores) do
				names[score.userId] = currentNames[score.userId]
			end
		end
	end
	for _, board in ipairs(boards) do
		local scores = results[board]
		display(board, scores or roomScores(board, nil), scores ~= nil)
	end
end

function LeaderboardService.refresh()
	if busy then
		return
	end
	busy = true
	local ok, reason = pcall(refresh)
	busy = false
	if not ok then
		warn("[Leaderboard]", reason)
	end
end

return LeaderboardService
