--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local Localization = require(Shared:WaitForChild("Localization"))

local CodexPanel = {}
local gold = Color3.fromRGB(255, 213, 112)
local teal = Color3.fromRGB(115, 235, 202)
local muted = Color3.fromRGB(174, 189, 212)
local slate = Color3.fromRGB(36, 48, 71)

-- Hình bóng 11x11, mỗi dải liền nhau chỉ cần một Frame, không tải asset ngoài.
local shapes: { [string]: { string } } = {
	relic_vase = { "...#####...", "....###....", "....###....", "...#####...", "..#######..", ".#########.", ".#########.", ".#########.", "..#######..", "...#####...", "..#######.." },
	relic_clock = { "....###....", "..#######..", ".#########.", "####..#####", "####..#####", "#####...###", "###########", ".#########.", "..#######..", "..##...##..", ".###...###." },
	relic_musicbox = { "......####.", "......#.##.", "....###.##.", "....###....", ".#########.", "#.........#", ".#########.", ".####.####.", ".#########.", ".#########.", "..##...##.." },
	relic_crown = { ".....#.....", "....###....", "#....#....#", "##..###..##", "###.###.###", "###########", ".##.###.##.", ".#########.", ".#########.", "...........", ".#########." },
	relic_goblet = { ".#########.", ".#########.", ".#########.", "..#######..", "..#######..", "...#####...", "....###....", ".....#.....", ".....#.....", "....###....", "..#######.." },
	relic_mirror = { "....###....", "..#######..", "..##.####..", ".##.######.", ".#########.", "..#######..", "...#####...", ".....#.....", "....###....", "....###....", ".....#....." },
	relic_doll = { ".##.###.##.", ".#########.", "#.#######.#", "..##.#.##..", "...#####...", "....###....", ".#########.", "#..#####..#", "..#######..", ".#########.", "...##.##..." },
	relic_mask = { "#.........#", "###.....###", "###########", "###########", "#...###...#", "##..###..##", ".#########.", ".####.####.", "..#######..", "...#...#...", "....###...." },
}

local function silhouette(card: Frame, key: string): { Frame }
	local strips: { Frame } = {}
	for y, row in ipairs(shapes[key]) do
		local x = 1
		while x <= #row do
			local first, last = string.find(row, "#+", x)
			if not first or not last then
				break
			end
			local strip = Instance.new("Frame")
			strip.BorderSizePixel = 0
			strip.Position = UDim2.fromOffset(6 + (first - 1) * 3, 12 + (y - 1) * 3)
			strip.Size = UDim2.fromOffset((last - first + 1) * 3, 3)
			strip.Parent = card
			table.insert(strips, strip)
			x = last + 1
		end
	end
	return strips
end

local function label(parent: Instance, name: string, size: UDim2, pos: UDim2, maxSize: number): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.Size = size
	text.Position = pos
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.Text = ""
	text.TextColor3 = Color3.fromRGB(242, 246, 255)
	text.TextScaled = true
	text.TextWrapped = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize, limit.MaxTextSize = 9, maxSize
	limit.Parent = text
	text.Parent = parent
	return text
end

local function card(parent: ScrollingFrame, name: string, size: UDim2, pos: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = size
	frame.Position = pos
	frame.BackgroundColor3 = slate
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

function CodexPanel.amount(lang: Localization.Lang, coins: number): string
	local separator = if lang == "vi" then "." else ","
	local grouped = tostring(coins):reverse():gsub("(%d%d%d)", "%1" .. separator)
	return (grouped:reverse():gsub("^[.,]", ""))
end

function CodexPanel.mount(parent: Frame)
	local function page(name: string, height: number): ScrollingFrame
		local frame = Instance.new("ScrollingFrame")
		frame.Name = name
		frame.Position = UDim2.fromOffset(6, 44)
		frame.Size = UDim2.new(1, -12, 1, -50)
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.ScrollBarThickness = 4
		frame.CanvasSize = UDim2.fromOffset(0, height)
		frame.Visible = false
		frame.Parent = parent
		return frame
	end
	local book = page("RelicCodex", 326)
	local awards = page("Achievements", 324)
	local bookTitle = label(book, "Collected", UDim2.new(1, 0, 0, 27), UDim2.fromOffset(0, 0), 16)
	local awardTitle = label(awards, "Unlocked", UDim2.new(1, 0, 0, 29), UDim2.fromOffset(0, 0), 16)
	bookTitle.TextColor3, awardTitle.TextColor3 = gold, gold
	local tiers: { TextLabel } = {}
	for i, tier in ipairs(GameConfig.CODEX_REWARDS) do
		tiers[i] = label(book, "Tier" .. tier.required, UDim2.new(0.5, -8, 0, 28), UDim2.new((i - 1) / 2, 4, 0, 29), 13)
	end
	local relics: { { title: TextLabel, state: TextLabel, border: UIStroke, icon: { Frame }, color: Color3 } } = {}
	for i, spec in ipairs(GameConfig.RELIC_CATALOG) do
		local pos = UDim2.new((i - 1) % 2 * 0.5, 5, 0, 64 + 66 * math.floor((i - 1) / 2))
		local tile = card(book, spec.nameKey, UDim2.new(0.5, -12, 0, 57), pos)
		local border = Instance.new("UIStroke")
		border.Thickness = 2
		border.Parent = tile
		relics[i] = {
			title = label(tile, "RelicTitle", UDim2.new(1, -48, 0, 27), UDim2.fromOffset(43, 4), 13),
			state = label(tile, "RelicState", UDim2.new(1, -48, 0, 20), UDim2.fromOffset(43, 32), 11),
			border = border,
			icon = silhouette(tile, spec.nameKey),
			color = Color3.fromRGB(spec.color[1], spec.color[2], spec.color[3]),
		}
	end
	local rows: { { title: TextLabel, status: TextLabel } } = {}
	for i, spec in ipairs(GameConfig.ACHIEVEMENTS) do
		local row = card(awards, spec.key, UDim2.new(1, -14, 0, 42), UDim2.fromOffset(5, 34 + 48 * (i - 1)))
		local title = label(row, "Goal", UDim2.new(0.72, -12, 1, -6), UDim2.fromOffset(9, 3), 13)
		title.TextXAlignment = Enum.TextXAlignment.Left
		rows[i] = { title = title, status = label(row, "Status", UDim2.new(0.28, -6, 1, -6), UDim2.new(0.72, 0, 0, 3), 12) }
	end

	local lastSignature = ""
	return function(data: GameTypes.PlayerSnapshot, lang: Localization.Lang, tab: string)
		book.Visible = tab == "codex"
		awards.Visible = tab == "achievements"
		if not book.Visible and not awards.Visible then
			return
		end
		local flags = { lang, tostring(math.min(10, data.purifiedTotal)) }
		for _, item in ipairs(GameConfig.RELIC_CATALOG) do
			local entry = data.codexUnlocked[item.nameKey]
			table.insert(flags, if entry and entry.purified then "P" elseif entry and entry.seen then "S" else "-")
		end
		for _, spec in ipairs(GameConfig.ACHIEVEMENTS) do
			table.insert(flags, if data.achievements[spec.key] then "1" else "0")
		end
		for _, tier in ipairs(GameConfig.CODEX_REWARDS) do
			table.insert(flags, if data.codexRewards[tostring(tier.required)] then "1" else "0")
		end
		local signature = table.concat(flags, "|")
		if signature == lastSignature then
			return
		end
		lastSignature = signature
		local count = 0
		for i, spec in ipairs(GameConfig.RELIC_CATALOG) do
			local entry = data.codexUnlocked[spec.nameKey]
			local seen = entry ~= nil and entry.seen
			local purified = entry ~= nil and entry.purified
			if seen then
				count += 1
			end
			local tile = relics[i]
			tile.title.Text = Localization.t(lang, if seen then spec.nameKey else "codex_locked")
			local key = if purified then "codex_purified" elseif seen then "codex_seen" else "codex_missing"
			tile.state.Text = Localization.t(lang, key)
			tile.state.TextColor3 = if purified then gold elseif seen then teal else muted
			tile.border.Color = if purified then gold else Color3.fromRGB(67, 81, 105)
			local color = if seen then tile.color else Color3.fromRGB(10, 15, 30)
			for _, strip in ipairs(tile.icon) do
				strip.BackgroundColor3 = color
			end
		end
		bookTitle.Text = string.format(Localization.t(lang, "codex_progress"), count, #relics)
		for i, tier in ipairs(GameConfig.CODEX_REWARDS) do
			local paid = data.codexRewards[tostring(tier.required)]
			local caption = Localization.t(lang, if paid then "codex_paid" else "codex_tier")
			tiers[i].Text = string.format(caption, tier.required, #relics, CodexPanel.amount(lang, tier.coins))
			tiers[i].TextColor3 = if paid then teal else muted
		end
		local unlocked = 0
		for i, spec in ipairs(GameConfig.ACHIEVEMENTS) do
			local earned = data.achievements[spec.key]
			if earned then
				unlocked += 1
			end
			local goal = Localization.t(lang, "ach_" .. spec.key)
			if spec.key == "master_collector" then
				goal = string.format(goal, count)
			elseif spec.key == "exorcist_10" then
				goal = string.format(goal, math.min(10, data.purifiedTotal))
			end
			rows[i].title.Text = goal
			rows[i].status.Text = Localization.t(lang, if earned then "ach_unlocked" else "ach_locked")
			rows[i].status.TextColor3 = if earned then gold else muted
		end
		awardTitle.Text = string.format(Localization.t(lang, "ach_progress"), unlocked, #rows)
	end
end

return CodexPanel
