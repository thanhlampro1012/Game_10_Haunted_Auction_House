--!strict
-- tests/run.luau · Unit test bo cuc HUD thuan cho Game 10 (chay: lune run tests/run.luau)

local HudLayout = require("../src/client/HudLayout")

local passed = 0
local failed = 0
local failures: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(err))
	end
end

local function expect(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local SIZES = {
	{ 320, 568 },
	{ 360, 740 },
	{ 392, 844 },
	{ 844, 390 },
	{ 740, 360 },
	{ 768, 1024 },
	{ 1024, 768 },
	{ 1366, 768 },
	{ 1920, 1080 },
}
local INSETS = { 0, 36, 58 }

local function inside(r: HudLayout.Rect, x0: number, y0: number, w: number, h: number): boolean
	return r.x >= x0 and r.y >= y0 and r.x + r.w <= w and r.y + r.h <= h
end

test("HudLayout: panel chinh nam gon trong man hinh (9 co x touch x 3 inset)", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			for _, inset in ipairs(INSETS) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d touch=%s inset=%d", w, h, tostring(touch), inset)
				expect(L.topBar.y >= inset, tag .. " topBar de Roblox topbar")
				for _, r in ipairs({ L.topBar, L.toast, L.deck }) do
					expect(inside(r, 0, inset, w, h), tag .. string.format(" panel tran (%d,%d,%d,%d)", r.x, r.y, r.w, r.h))
				end
			end
		end
	end
end)

test("HudLayout: topButtons du 5 nut >= 44px va khong chong nhau tren man rong", function()
	for _, sz in ipairs(SIZES) do
		for _, inset in ipairs(INSETS) do
			local w, h = sz[1], sz[2]
			local L = HudLayout.compute(w, h, false, inset)
			local tag = string.format("%dx%d inset=%d", w, h, inset)
			expect(#L.topButtons == 5, tag .. " phai co dung 5 topButtons")
			for _, b in ipairs(L.topButtons) do
				expect(b.w >= 44 and b.h >= 44, tag .. " nut topBar < 44px")
			end
			if w >= 768 then
				for i, b in ipairs(L.topButtons) do
					for j = i + 1, #L.topButtons do
						expect(not HudLayout.overlaps(b, L.topButtons[j]), tag .. " topButtons chong nhau")
					end
				end
			end
		end
	end
end)

test("HudLayout: topBar, toast, deck khong chong lan nhau", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			for _, inset in ipairs(INSETS) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d touch=%s inset=%d", w, h, tostring(touch), inset)
				local stack = { L.topBar, L.toast, L.deck }
				for i = 1, #stack do
					for j = i + 1, #stack do
						expect(not HudLayout.overlaps(stack[i], stack[j]), tag .. string.format(" stack[%d] de stack[%d]", i, j))
					end
				end
			end
		end
	end
end)

test("HudLayout: 4 modal nam gon trong [0..vw, insetTop..vh] va cao >= 180px", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			for _, inset in ipairs(INSETS) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d touch=%s inset=%d", w, h, tostring(touch), inset)
				for _, m in ipairs({ L.shopModal, L.settingsModal, L.helpModal, L.titleCard }) do
					expect(inside(m, 0, inset, w, h), tag .. string.format(" modal tran (%d,%d,%d,%d)", m.x, m.y, m.w, m.h))
					expect(m.h >= 180, tag .. string.format(" modal qua thap (%d)", m.h))
				end
			end
		end
	end
end)

print(string.format("Luau tests: %d passed, %d failed", passed, failed))
for _, f in ipairs(failures) do
	print("  FAIL " .. f)
end
if failed > 0 then
	error(string.format("%d test that bai", failed))
end
