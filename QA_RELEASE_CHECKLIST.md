# Release Checklist — Haunted Auction House

Danh sách kiểm tra kỹ thuật, playtest Studio và chuẩn bị media DevOrbit trước khi publish public.
*(Chi tiết quy trình build & phát hành riêng xem [GO_LIVE.md](GO_LIVE.md), [HANDOFF.md](HANDOFF.md), và [release/STORE.md](release/STORE.md).)*

## 1. Kiểm tra tự động
- [x] `Python 3.13`, `Rojo 7.4.4`, `Selene 0.27.1`, `luau-lsp`, `luau` CLI (`0.751` trên CI).
- [x] `python -X utf8 tools/build_roblox_artifacts.py` đồng bộ 3 lớp (`src/`, `_MVP.rbxlx`, `_Package.rbxmx`, `sourcemap.json`).
- [x] `python -X utf8 tools/verify_project.py` đạt **`12/12 CHECKS PASSED`** + `Extra: luau-lsp` (0 lỗi) + `Selene 0.27.1 (0/0)` + `Rojo 7.4.4 OK`.
- [x] `python -X utf8 tools/test_release.py` xác nhận 12 cấu hình lỗi bị từ chối và build tách biệt `test` / `production`.
- [x] CI `.github/workflows/ci.yml` tự cài Rokit `v1.2.0` + `luau-lsp` + `luau 0.751` và chạy cả `verify_project.py` (kèm remote fuzz) lẫn `test_release.py`.
- [x] Backend Optimistic Concurrency Control (`writeId` GUID CAS + conflict kick `profile_conflict`), `TradeJournal` atomic 2 pha, và `HauntedAuction_Receipts_v1` archive.

## 2. Playtest Matrix (Roblox Studio / Private Server)
- [ ] **Sảnh & Đấu giá (Day Peek / Bid):** Soi UV từng `Vault_1..3`, đặt giá vượt AI Bot, xác nhận giữ chỗ `bidHold` giải phóng đúng khi bị vượt giá hoặc rời phòng.
- [ ] **Đêm Ám Quẻ (Night Haunt & Blood Moon):** Phong ấn tại `SealingAltarBase`, bán tháo cổ vật nguyền rủa, hiệu ứng `HauntVignette` + `ReduceMotion`.
- [ ] **Trade 2 người, Codex & Rebirth:** Thử mời Trade ban ngày/ban đêm, đổi món sau LOCK (chờ 3s), CONFIRM 2 phía, kiểm tra `PolicyService.IsPaidItemTradingAllowed`, bảng Codex 24 cổ vật, Museum trophies, Rebirth confirmation.
- [ ] **Audio & BGM:** Kiểm tra độc lập BGM và SFX (kể cả khi tắt/bật lại giữa `NIGHT_HAUNT`).

### Device Emulator (bắt buộc kiểm cả **VI** và **EN**)
| Cỡ màn hình | Chế độ | Kiểm tra chính | VI | EN |
| :--- | :--- | :--- | :---: | :---: |
| `320×568` | Dọc · Touch | Nút đấu giá, Shop, Codex, Trade, Help gọn gàng không cắt chữ | [ ] | [ ] |
| `390×844` | Dọc · Touch | Thao tác `392px` không vướng thumbstick/jump | [ ] | [ ] |
| `844×390` | Ngang · Touch | Roblox topbar inset không che tiêu đề modal / nút đóng | [ ] | [ ] |
| `768×1024` | iPad | Quan sát rõ 3 hầm Vault & 8 Gallery | [ ] | [ ] |
| `1920×1080` | PC | Ánh sáng Blood Moon, Codex & Trade panel sắc nét | [ ] | [ ] |

## 3. Asset ID, Badge ID & BGM trước khi Publish LIVE
Hiện `DEV_FREE_TEST_IN_STUDIO = false`. Điền đủ **12 ID** (khuyến nghị qua `release/ids.production.json` + `tools/prepare_release.py`, hoặc sửa trực tiếp [MonetizationConfig.luau](src/shared/MonetizationConfig.luau) và [GameConfig.luau](src/shared/GameConfig.luau)):

| Loại | Key | Giá / Ghi chú | ID |
| :--- | :--- | :---: | :---: |
| GamePass | `vip_collector` | 149 R$ | `0` |
| GamePass | `double_coins` | 199 R$ | `0` |
| GamePass | `auto_uv` | 99 R$ | `0` |
| DevProduct | `coin_pack_s` (+600 Xu) | 49 R$ | `0` |
| DevProduct | `coin_pack_l` (+2,500 Xu) | 149 R$ | `0` |
| DevProduct | `instant_purify` | 39 R$ | `0` |
| Badge | `first_win`, `first_seal`, `exorcist_10`, `blood_moon_survivor`, `coin_tycoon`, `master_collector` | 6 `badgeId` | `0` |
| Audio | `BGM_ASSET_ID` ([MidnightGavel.wav](release/audio/MidnightGavel.wav)) | Tùy chọn | `0` |

Chạy cổng kiểm tra cuối trước khi mở public (`--live` và `--release` tương đương):
```powershell
python -X utf8 tools/build_roblox_artifacts.py; python -X utf8 tools/verify_project.py --release
```

## 4. Ảnh thật & Clip cho Roblox / DevOrbit
- [ ] Đối chiếu/cập nhật Icon `512×512` và 3 ảnh in-game thật (`16:9`):
  1. Phòng đấu giá 3 `Vault` & soi tia UV lộ đột biến cổ vật.
  2. Cảnh `Blood Moon` + vòng tròn phong ấn `SealingAltarRing`.
  3. Gallery trưng bày cổ vật + giao diện Trade / Codex.
- [ ] Quay 1 clip `10–15s` cảnh đấu giá phút chót & phong ấn cổ vật.
- [ ] Thay ảnh `D:\GITHUB\DevOrbit\media\covers\haunted-auction-house.jpg`, sau đó chạy trong `D:\GITHUB\DevOrbit`:
```powershell
python scripts/media_variants.py; python scripts/media_variants.py --check
```
- [ ] Kiểm thử bản Private với API bật, xác nhận Analytics funnel/economy, mở Public theo [GO_LIVE.md](GO_LIVE.md).
