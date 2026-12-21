# AGENTS.md — Quy Tắc Kiến Trúc `Game_10_Haunted_Auction_House`

- **Ngôn ngữ:** 100% Luau `--!strict`. Tuyệt đối không dùng `any`, `wait()`, `spawn()`, `delay()`, `BodyVelocity`, `BodyGyro`.
- **Tên Instance 3D hợp đồng:** `Workspace.HauntedAuctionMap` chứa `Vault_1..3`, `VaultBeacon_1..3`, `SealingAltarBase`, `SealingAltarRing`, `GalleryBase_1..4`, `Pedestal_<g>_<p>`, `RelicOrb_<g>_<p>`, `AuctionSpawn`.
- **RemoteEvents (`ReplicatedStorage.HauntedAuctionRemotes`):** `PeekVault`, `PlaceBid`, `NightAction`, `ShopAction`, `MonetizeRequest`, `SetLanguage`, `StateSync`, `ToastNotify`.
- **Bảo mật:** Mọi `OnServerEvent` phải đi qua `SecurityGuard.checkRateLimit` và kiểm tra kiểu dữ liệu nghiêm ngặt. Không cấp miễn phí GamePass/DevProduct khi `assetId <= 0` ở chế độ LIVE.
- **Đồng bộ 3 lớp:** Sau mỗi lần sửa `src/`, chạy `python tools/build_roblox_artifacts.py && python tools/verify_project.py`.
