--!strict
-- src/client/HudLayout.luau
-- Bo cuc HUD thuan theo kich thuoc man hinh (moi nut tren thanh cong cu >= 44px)

export type Rect = { x: number, y: number, w: number, h: number }

export type Layout = {
	compact: boolean,
	topBar: Rect,
	topButtons: { Rect },
	toast: Rect,
	deck: Rect,
	shopModal: Rect,
	settingsModal: Rect,
	helpModal: Rect,
	titleCard: Rect,
	minTap: number,
}

local HudLayout = {}

local MARGIN = 8
HudLayout.MIN_TAP = 44

local function rect(x: number, y: number, w: number, h: number): Rect
	return {
		x = math.floor(x + 0.5),
		y = math.floor(y + 0.5),
		w = math.floor(w + 0.5),
		h = math.floor(h + 0.5),
	}
end

local function centerModal(vw: number, vh: number, insetTop: number, maxW: number, maxH: number): Rect
	local minY = insetTop + 4
	local availH = math.max(180, vh - minY - 8)
	local w = math.min(vw - 16, maxW)
	local h = math.min(availH, maxH)
	local y = minY + math.floor((availH - h) / 2)
	return rect((vw - w) / 2, y, w, h)
end

function HudLayout.overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and a.x + a.w > b.x and a.y < b.y + b.h and a.y + a.h > b.y
end

function HudLayout.compute(vw: number, vh: number, _touch: boolean, insetTop: number): Layout
	local compact = vw < 520
	local topY = insetTop + 6
	local barW = math.min(vw - MARGIN * 2, 780)
	local barH = if compact then 82 else 52
	local topBar = rect((vw - barW) / 2, topY, barW, barH)

	local topButtons: { Rect } = {}
	local tbW = if compact then barW - 4 else math.floor(barW * 0.54) - 2
	local tbY = if compact then 34 else 4
	local btnSpecs = {
		{ x = 0.00, w = 0.15 },
		{ x = 0.15, w = 0.16 },
		{ x = 0.31, w = 0.14 },
		{ x = 0.45, w = 0.24 },
		{ x = 0.69, w = 0.31 },
	}
	for _, spec in ipairs(btnSpecs) do
		local bx = math.floor(tbW * spec.x) + 2
		local bw = math.max(44, math.floor(tbW * spec.w) - 4)
		table.insert(topButtons, rect(bx, tbY, bw, HudLayout.MIN_TAP))
	end

	local toastY = topY + barH + 6
	local toastW = math.min(vw - MARGIN * 2, 540)
	local toast = rect((vw - toastW) / 2, toastY, toastW, 30)

	local deckW = math.min(vw - MARGIN * 2, 760)
	local deckH = math.min(160, math.max(120, vh - (toastY + 36) - MARGIN))
	local deck = rect((vw - deckW) / 2, vh - deckH - MARGIN, deckW, deckH)

	local shopModal = centerModal(vw, vh, insetTop, 470, 560)
	local settingsModal = centerModal(vw, vh, insetTop, 390, 326)
	local helpModal = centerModal(vw, vh, insetTop, 430, 230)
	local titleCard = centerModal(vw, vh, insetTop, 420, 260)

	return {
		compact = compact,
		topBar = topBar,
		topButtons = topButtons,
		toast = toast,
		deck = deck,
		shopModal = shopModal,
		settingsModal = settingsModal,
		helpModal = helpModal,
		titleCard = titleCard,
		minTap = HudLayout.MIN_TAP,
	}
end

return HudLayout
