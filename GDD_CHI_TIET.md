# GDD CHI TIẾT — Game 10: Haunted Auction House

## 1. Thể loại & Định vị
- **Thể loại:** Social Economy + Collection + Micro-Horror (1–4+ người chơi, hỗ trợ chơi solo cùng 3 AI Bot).
- **Hook:** "Đấu giá mù ban ngày — Phong ấn cổ vật ma ám ban đêm."

## 2. Vòng lặp 4 pha (~54s/vòng)
1. `PEEK` (10s): Người chơi soi đèn UV 3 kho hàng `Vault A/B/C`. Nâng cấp `UV Lantern` mở rộng gợi ý chính xác.
2. `BIDDING` (18s/lô): Đấu giá lần lượt 3 kho với bước `+25 / +100 / +250`. AI Bot đặt giá có giới hạn dựa theo giá trị thật để giữ nhịp.
3. `NIGHT_HAUNT` (20s): Ánh sáng chuyển sang đêm (`ClockTime = 0.5`). Cổ vật `CURSED` tăng thanh Ám Quẻ `7.5%/s`. Phong ấn hóa `PURIFIED` (`x3` Xu/s + thưởng `+140 Xu`), hoặc bán tháo thu `55%` giá trị gốc.
4. `SETTLEMENT` (6s): Bình minh trả thưởng `120 + 2 × thu nhập thụ động`, hồi `+25%` tinh thần.

## 3. Kinh tế & Giữ chân (D1–D28)
- **Nâng cấp F2P (4 nhánh Lv.0–5):** `UV Lantern`, `Seal Talisman`, `Gilded Pedestal`, `Spirit Shield`.
- **Điểm danh 7 ngày:** `100 → 800 Xu`. **Nhiệm vụ ngày:** Phong ấn 3 cổ vật → `+320 Xu`.
- **Giftcodes:** `AUCTION10` (+250), `GHOSTBID` (+300), `CURSEFREE` (+400).

## 4. Monetization F2P-Friendly
- **GamePasses:** `VIP Collector` (149 R$), `2x Auction Coins` (199 R$), `Auto UV Scanner` (99 R$).
- **DevProducts:** `+600 Coins` (49 R$), `+2,500 Coins` (149 R$), `Purify All Relics` (39 R$).
