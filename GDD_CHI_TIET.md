# GDD CHI TIẾT — Game 10: Haunted Auction House

## 1. Thể loại & Định vị
- **Thể loại:** Social Economy + Collection + Micro-Horror (1–8 người chơi, hỗ trợ chơi solo cùng 3 AI Bot 3D: *BaronVex*, *LadyMira*, *CheapBob*).
- **Hook:** "Đấu giá mù ban ngày — Phong ấn cổ vật ma ám ban đêm."

## 2. Vòng lặp 4 pha (90–102 giây mỗi vòng, gồm 3 lô)
1. `PEEK` (10s): Người chơi soi đèn UV 3 kho hàng `Vault A/B/C`. Nâng cấp `UV Lantern` mở rộng gợi ý chính xác + **chiết khấu thẩm định UV 5%–20%** khi thắng kho đã soi và làm yếu Ám Quẻ khởi đầu (`5%` thay vì `20%`).
2. `BIDDING` (18s/lô): Đấu giá lần lượt 3 kho với bước `+25 / +100 / +250` (chặn tự đấu giá chính mình, chống snipe `+2s` tối đa 2 lần/lô). Hoạt ảnh búa gõ `AuctionGavel` 3D và 3 NPC AI Bot giơ bảng đấu giá.
3. `NIGHT_HAUNT` (20s): Ánh sáng chuyển sang đêm (`ClockTime = 0.5`) kèm sương mù `Atmosphere`, nhạc nền thích ứng và cổ vật 3D tự xoay nhìn người chơi. Phong ấn hóa `PURIFIED` (`x3` Xu/s + `+140 Xu`; **Đêm Trăng Máu** mỗi 4 vòng: `x4` Xu/s + `+250 Xu`). Bán tháo thu `55%` giá trị gốc.
4. `SETTLEMENT` (6s): Bình minh trả thưởng `120 + 2 × thu nhập thụ động`, hồi `+25%` tinh thần.

## 3. Kinh tế, Sưu tầm & Giữ chân (D1–D28)
- **24 cổ vật × 5 bộ sưu tập:** `Classic`, `Victorian`, `Egypt`, `Edo`, `Mythic` (kèm **Grand Gala** cuối tuần hoặc mỗi 8 vòng).
- **4 Mutation:** `NONE (1.0x)`, `GILDED (1.35x)`, `SPECTRAL (1.60x)`, `BLOODFORGED (2.00x)`.
- **Gallery lưu theo schema v5** giữ tối đa 3 cổ vật, gồm mức Ám Quẻ. Khi đầy, chỉ món chưa thanh tẩy và không có Mutation mới có thể tự bán. Nếu cả 3 món được bảo vệ, cần bán thủ công ban đêm hoặc Trade trước khi đặt giá. Rebirth cần xác nhận trong 15 giây và giữ nguyên danh sách món từ lúc mở xác nhận.
- **Coin Sinks & Prestige:** **Rebirth** (`Lv.0–10`, mỗi cấp `+25%` thu nhập vĩnh viễn), **Tủ Bảo Tàng (Museum)** ghim tối đa 3 cổ vật đã mở trong Codex (`+5%`/món), và **4 Skin tia UV/Phong Ấn** mua bằng Xu.
- **Nâng cấp F2P (4 nhánh Lv.0–5):** `UV Lantern`, `Seal Talisman`, `Gilded Pedestal`, `Spirit Shield`.
- **Điểm danh 7 ngày:** `100 → 800 Xu`. **Nhiệm vụ ngày:** Phong ấn 3 → `+320 Xu`. **Nhiệm vụ tuần:** Phong ấn 15 → `+1,500 Xu`.
- **Mốc Codex:** `4 (+300)`, `8 (+1,000)`, `16 (+2,500)`, `24 (+6,000)`.
- **Giftcodes:** `AUCTION10` (+250), `GHOSTBID` (+300), `CURSEFREE` (+400).

## 4. Monetization F2P-Friendly
- **GamePasses:** `VIP Collector` (149 R$), `2x Auction Coins` (199 R$), `Auto UV Scanner` (99 R$).
- **DevProducts:** `+600 Coins` (49 R$), `+2,500 Coins` (149 R$), `Purify All Relics` (39 R$).
