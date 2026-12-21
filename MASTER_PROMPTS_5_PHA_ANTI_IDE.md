# MASTER PROMPTS 5 PHA — Game 10: Haunted Auction House (Anti IDE)

## Pha 0 — Khởi tạo & Đồng bộ Kiến trúc
- **Prompt 0.1:** Kiểm tra `default.project.json`, `rokit.toml` (`rojo@7.4.4`, `selene@0.27.1`), `.luaurc` strict và xác nhận chạy `python tools/verify_project.py` đạt PASS.
- **Prompt 0.2:** Mở `Game_10_Haunted_Auction_House_MVP.rbxlx` trong Roblox Studio, đối soát đủ 3 `Vault_1..3`, 4 `GalleryBase_1..4`, 12 `Pedestal`/`RelicOrb` và `SealingAltarRing`.

## Pha 1 — Lõi Đấu Giá & AI Bot
- **Prompt 1.1:** Nâng cấp `AuctionAndHauntService.luau` thêm hiệu ứng búa gõ `Gavel` khi chốt giá 3 giây cuối và camera pan về kho đang đấu giá.
- **Prompt 1.2:** Mở rộng tính cách 3 AI Bot (thêm Bot thích bluffs giá giả ở kho thường để đánh lừa người chơi).

## Pha 2 — Hiệu ứng Ma Ám 3D Ban Đêm
- **Prompt 2.1:** Thêm hiệu ứng búp bê/gương tự xoay `CFrame`, sương mù `Atmosphere`, tiếng nhịp tim khi Ám Quẻ `> 70%`.
- **Prompt 2.2:** Thêm tia sét xanh dương nối từ `SealingAltarRing` tới `RelicOrb` khi người chơi bấm Phong Ấn.

## Pha 3 — Chợ Giao Dịch Xã Hội & Bảng Xếp Hạng 3D
- **Prompt 3.1:** Dựng Bảng Xếp Hạng 3D Toàn Cầu (`OrderedDataStore`) hiển thị Top Thanh Tẩy & Top Tài Sản Xu.
- **Prompt 3.2:** Thêm sạp giao dịch cổ vật giữa người chơi (có xác nhận 2 bước chống lừa đảo).

## Pha 4 — UI/UX Mobile & Giữ Chân D7–D28
- **Prompt 4.1:** Tối ưu Device Emulator `iPhone SE / 392px`, kiểm tra nút `UV PEEK`, `+25/+100/+250`, `SEAL`, `DUMP` đủ lớn dễ chạm.
- **Prompt 4.2:** Bổ sung Sổ Tay Sưu Tầm 8/8 Cổ Vật, 6 Thành Tựu và BadgeService.

## Pha 5 — Bảo Mật, Analytics & Phát Hành LIVE
- **Prompt 5.1:** Fuzz-test toàn bộ 8 RemoteEvents với dữ liệu `NaN`, `math.huge`, chuỗi dài, spam 50 req/s.
- **Prompt 5.2:** Gắn `AnalyticsService` phễu tân thủ, điền 6 ID thật vào `MonetizationConfig.luau`, tắt `DEV_FREE_TEST_IN_STUDIO`, build & publish LIVE.
