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
	relic_lantern = { "....###....", "..#######..", ".#..###..#.", ".#.##.##.#.", ".#.#####.#.", ".#.#####.#.", ".#.##.##.#.", ".#..###..#.", "..#######..", "...#####...", "..#######.." },
	relic_locket = { "....###....", "...#...#...", "....###....", "..#######..", ".###...###.", ".##..#..##.", ".##.###.##.", ".###...###.", "..#######..", "...#####...", "....###...." },
	relic_portrait = { "###########", "#.........#", "#...###...#", "#..#####..#", "#...###...#", "#..#####..#", "#.#######.#", "#.#.###.#.#", "#.........#", "#.........#", "###########" },
	relic_brooch = { "....###....", "..##...##..", ".#..###..#.", "#..#####..#", "#.###.###.#", "#.#######.#", "#.###.###.#", "#..#####..#", ".#..###..#.", "..##...##..", "....###...." },
	relic_ushabti = { "...#####...", "..#######..", "..##.#.##..", "...#####...", "..#######..", "..#######..", "...#####...", "...#####...", "...#####...", "...#####...", "..#######.." },
	relic_scarab = { "....#.#....", "..##.#.##..", ".##.###.##.", "###.###.###", ".##.###.##.", "###.###.###", ".##.###.##.", "..##.#.##..", "...#####...", "..##...##..", ".#.......#." },
	relic_ankh = { "...#####...", "..##...##..", "..##...##..", "...#####...", ".#########.", ".#########.", "....###....", "....###....", "....###....", "....###....", "...#####..." },
	relic_canopic = { "...#####...", "..##.#.##..", "..#######..", "...#####...", "..#######..", ".#########.", ".#########.", ".##.###.##.", "..#######..", "...#####...", "..#######.." },
	relic_fan = { "....###....", "..#######..", ".##.#.#.##.", "###.#.#.###", "###########", ".##.#.#.##.", "..#######..", "...#####...", "....###....", "....###....", "....###...." },
	relic_netsuke = { "...#####...", "..##...##..", ".###.#.###.", ".#########.", "..#######..", ".####.####.", ".##.###.##.", "..#######..", "...#####...", "..###.###..", "..##...##.." },
	relic_kitsune = { ".#.......#.", ".##.....##.", ".###...###.", ".#########.", "##..###..##", ".##.###.##.", "..#######..", "..##.#.##..", "...#####...", "....###....", ".....#....." },
	relic_katana = { "........###", ".......###.", "......###..", ".....###...", "....###....", "...###.....", "..#####....", ".###.#.....", "###........", "##.........", "#.........." },
	relic_chalice = { "###########", ".#########.", ".###.#.###.", "..#######..", "...#####...", "....###....", "....###....", "...#####...", "...#####...", "..#######..", ".#########." },
	relic_grimoire = { "..########.", ".##......##", ".##.####.##", ".##.#..#.##", ".##.####.##", ".##......##", ".##.####.##", ".##......##", ".##......##", ".#########.", "..########." },
	relic_hourglass = { ".#########.", "..#######..", "...##.##...", "....###....", ".....#.....", "....###....", "...##.##...", "..##.#.##..", "..#######..", ".#########.", ".#########." },
	relic_scepter = { "....###....", "...#####...", "..##.#.##..", "...#####...", "....###....", "....###....", "....###....", "....###....", "....###....", "...#####...", "....###...." },
}

local function silhouette(card: Frame, key: string): { Frame }
	local strips: { Frame } = {}
	local grid = shapes[key] or shapes.relic_vase
	for y, row in ipairs(grid) do
		local x = 1
		while x <= #row do
			local first, last = string.find(row, "#+", x)
			if not first or not last then
				break
			end
			local strip = Instance.new("Frame")
			strip.BorderSizePixel = 0
			strip.Position = UDim2.fromOffset(6 + (first - 1) * 3, 3 + (y - 1) * 3)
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

function CodexPanel.mount(parent: Frame, onPin: ((string) -> ())?)
	local function page(name: string, height: number): ScrollingFrame
		local frame = Instance.new("ScrollingFrame")
		frame.Name = name
		frame.Position = UDim2.fromOffset(6, 52)
		frame.Size = UDim2.new(1, -12, 1, -58)
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.ScrollBarThickness = 4
		frame.CanvasSize = UDim2.fromOffset(0, height)
		frame.Visible = false
		frame.Parent = parent
		return frame
	end
	local book = page("RelicCodex", 0)
	local awards = page("Achievements", 352)
	local bookTitle = label(book, "Collected", UDim2.new(0.56, 0, 0, 27), UDim2.fromOffset(0, 0), 15)
	bookTitle.TextXAlignment = Enum.TextXAlignment.Left
	local museumTitle = label(book, "MuseumBonus", UDim2.new(0.44, -4, 0, 27), UDim2.new(0.56, 0, 0, 0), 13)
	museumTitle.TextXAlignment = Enum.TextXAlignment.Right
	museumTitle.TextColor3 = teal
	local awardTitle = label(awards, "Unlocked", UDim2.new(1, 0, 0, 25), UDim2.fromOffset(0, 0), 15)
	local seasonTitle = label(awards, "SeasonBanner", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 25), 12)
	seasonTitle.TextColor3 = teal
	bookTitle.TextColor3, awardTitle.TextColor3 = gold, gold
	local tiers: { TextLabel } = {}
	for i, tier in ipairs(GameConfig.CODEX_REWARDS) do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		tiers[i] = label(book, "Tier" .. tier.required, UDim2.new(0.5, -8, 0, 22), UDim2.new(col * 0.5, 4, 0, 28 + row * 22), 12)
	end
	local relics: { { title: TextLabel, state: TextLabel, border: UIStroke, icon: { Frame }, color: Color3, pin: TextButton } } = {}
	local headings: { [string]: TextLabel } = {}
	local totals: { [string]: number } = {}
	local top = 78
	local column = 0
	for i, spec in ipairs(GameConfig.RELIC_CATALOG) do
		local group = spec.collection
		if not headings[group] then
			if column == 1 then
				top += 94
				column = 0
			end
			local heading = label(book, group, UDim2.new(1, -16, 0, 27), UDim2.fromOffset(8, top), 14)
			heading.TextXAlignment = Enum.TextXAlignment.Left
			headings[group] = heading
			totals[group] = 0
			top += 30
		end
		totals[group] += 1
		local pos = UDim2.new(column * 0.5, 5, 0, top)
		local tile = card(book, spec.nameKey, UDim2.new(0.5, -12, 0, 86), pos)
		column = 1 - column
		if column == 0 then
			top += 94
		end
		local border = Instance.new("UIStroke")
		border.Thickness = 2
		border.Parent = tile
		local pinBtn = Instance.new("TextButton")
		pinBtn.Name = "Pin_" .. spec.nameKey
		pinBtn.Size = UDim2.new(1, -10, 0, 44)
		pinBtn.Position = UDim2.fromOffset(5, 38)
		pinBtn.BackgroundColor3 = Color3.fromRGB(48, 60, 86)
		pinBtn.TextColor3 = gold
		pinBtn.Font = Enum.Font.GothamBold
		pinBtn.TextScaled = true
		pinBtn.Text = ""
		pinBtn.Visible = false
		pinBtn.Parent = tile
		local pCorner = Instance.new("UICorner")
		pCorner.CornerRadius = UDim.new(0, 5)
		pCorner.Parent = pinBtn
		local pLimit = Instance.new("UITextSizeConstraint")
		pLimit.MinTextSize, pLimit.MaxTextSize = 10, 13
		pLimit.Parent = pinBtn
		local keyCopy = spec.nameKey
		pinBtn.MouseButton1Click:Connect(function()
			if onPin then
				onPin(keyCopy)
			end
		end)
		relics[i] = {
			title = label(tile, "RelicTitle", UDim2.new(1, -48, 0, 18), UDim2.fromOffset(43, 2), 12),
			state = label(tile, "RelicState", UDim2.new(1, -48, 0, 15), UDim2.fromOffset(43, 20), 10),
			border = border,
			icon = silhouette(tile, spec.nameKey),
			color = Color3.fromRGB(spec.color[1], spec.color[2], spec.color[3]),
			pin = pinBtn,
		}
	end
	book.CanvasSize = UDim2.fromOffset(0, top + (if column == 1 then 94 else 0) + 8)
	local rows: { { title: TextLabel, status: TextLabel } } = {}
	for i, spec in ipairs(GameConfig.ACHIEVEMENTS) do
		local row = card(awards, spec.key, UDim2.new(1, -14, 0, 42), UDim2.fromOffset(5, 50 + 48 * (i - 1)))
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
		local flags = { lang, tostring(math.min(10, data.purifiedTotal)), tostring(data.seasonHoursLeft), tostring(data.seasonPurified) }
		for _, key in ipairs(data.museumTrophies) do
			table.insert(flags, "M:" .. key)
		end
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
		local pinnedSet: { [string]: boolean } = {}
		for _, k in ipairs(data.museumTrophies) do
			pinnedSet[k] = true
		end
		local count = 0
		local found: { [string]: number } = {}
		for i, spec in ipairs(GameConfig.RELIC_CATALOG) do
			local entry = data.codexUnlocked[spec.nameKey]
			local seen = entry ~= nil and entry.seen
			local purified = entry ~= nil and entry.purified
			if seen then
				count += 1
				found[spec.collection] = (found[spec.collection] or 0) + 1
			end
			local tile = relics[i]
			tile.title.Text = Localization.t(lang, if seen then spec.nameKey else "codex_locked")
			local key = if purified then "codex_purified" elseif seen then "codex_seen" else "codex_missing"
			tile.state.Text = Localization.t(lang, key)
			tile.state.TextColor3 = if purified then gold elseif seen then teal else muted
			tile.border.Color = if pinnedSet[spec.nameKey] then teal elseif purified then gold else Color3.fromRGB(67, 81, 105)
			local isPinned = pinnedSet[spec.nameKey] == true
			tile.pin.Visible = seen
			tile.pin.Text = Localization.t(lang, if isPinned then "museum_pinned" else "museum_pin")
			tile.pin.BackgroundColor3 = if isPinned then Color3.fromRGB(13, 115, 107) else Color3.fromRGB(48, 60, 86)
			local color = if seen then tile.color else Color3.fromRGB(10, 15, 30)
			for _, strip in ipairs(tile.icon) do
				strip.BackgroundColor3 = color
			end
		end
		for group, heading in pairs(headings) do
			local n = found[group] or 0
			local name = Localization.t(lang, "collection_" .. group)
			heading.Text = if n == totals[group] then string.format(Localization.t(lang, "collection_complete"), name)
				else string.format(Localization.t(lang, "collection_progress"), name, n, totals[group])
			heading.TextColor3 = if n == totals[group] then gold else teal
		end
		bookTitle.Text = string.format(Localization.t(lang, "codex_progress"), count, #relics)
		museumTitle.Text = string.format(Localization.t(lang, "museum_bonus"), #data.museumTrophies, GameConfig.MUSEUM_MAX_TROPHIES, data.museumBonusPct)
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
		seasonTitle.Text = string.format(Localization.t(lang, "season_banner"), data.seasonPurified, data.seasonHoursLeft)
	end
end

return CodexPanel
