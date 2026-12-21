# GAME 10: HAUNTED AUCTION HOUSE (Đấu Giá Kho Hàng & Tiệm Đồ Cổ Ma Ám)

Bộ mã nguồn Roblox chuẩn **Luau `--!strict` + Rojo `7.4.4` + Selene `0.27.1`**, đồng bộ 3 lớp (`src/` ↔ `*_MVP.rbxlx` ↔ `*_Package.rbxmx` ↔ `sourcemap.json`).

## 1. Chơi thử trong Roblox Studio
1. Mở thẳng tệp **`Game_10_Haunted_Auction_House_MVP.rbxlx`** bằng **Roblox Studio**.
2. Bấm **Play (F5)**. Ba bot cùng tham gia đấu giá. Profile mới nhận một cổ vật Ma Ám để tập phong ấn vào ban đêm. Quà này chỉ cấp một lần.
3. Hoặc đồng bộ trực tiếp bằng Rojo:
   ```powershell
   $env:PATH = "$env:USERPROFILE\.rokit\bin;$env:PATH"
   rojo serve default.project.json
   ```

## 2. Vòng lặp gameplay chính
- **Ban Ngày — Soi đèn UV (`PEEK`):** Bấm `UV PEEK` soi 3 kho hàng `Vault A/B/C` để đoán đồ Thường / Hiếm / Ma Ám.
- **Ban Ngày — Đấu giá trực tiếp (`BIDDING`):** Trả giá `+25 / +100 / +250` giành kho báu với Bot & người chơi thật. Cổ vật trưng bày tự sinh `Xu/giây`.
- **Ban Đêm — Ma Ám (`NIGHT_HAUNT`):** Cổ vật bị nguyền rủa thức giấc (Ám Quẻ tăng dần). Kịp bấm **`PHONG ẤN (x3)`** biến thành cổ vật Thanh Tẩy (`x3` thu nhập + thưởng `+140 Xu`) hoặc **`BÁN THÁO`** để giữ tinh thần.
- **Gallery và Codex** lưu tiến độ 24 cổ vật thuộc 5 bộ. Rebirth xóa vật trưng bày sau khi xác nhận. Kiểm tra các thay đổi dữ liệu và checklist thử Private trong [bàn giao v5](HANDOFF.md).
- **Giftcodes test nhanh:** `AUCTION10`, `GHOSTBID`, `CURSEFREE`.

## 3. Kiểm định & đóng gói lại
```powershell
python tools/build_roblox_artifacts.py
if ($LASTEXITCODE -eq 0) { python tools/verify_project.py }
```

## 4. Checklist Go LIVE

Xem [bàn giao](HANDOFF.md) để đóng gói riêng cho test và production. [Bộ phát hành](release/STORE.md) có 14 icon và ảnh minh họa kèm nội dung EN/VI.

Làm theo [GO_LIVE.md](GO_LIVE.md) để kiểm tra 6 assetId, 6 badgeId, API Services và hai client. Giữ `DEV_FREE_TEST_IN_STUDIO = false`. Chạy `python tools/verify_project.py --live` sau khi build với ID thật. Chỉ bật Studio Access to API Services trên experience thử riêng.
