# Haunted Auction House · Checklist Go LIVE

**Chỉ mở Public sau khi điền ID thật, kiểm tra bản publish riêng và hoàn tất kiểm thử hai người.** Build 12/12 chỉ xác nhận mã nguồn và gói game.

## 1. Tạo bản thử riêng

- [ ] Trong Studio, mở `Game_10_Haunted_Auction_House_MVP.rbxlx`. Lưu bản sao của place đang dùng. Publish tới một experience thử riêng, giữ quyền truy cập ở Private. File `Game_10_Haunted_Auction_House_Package.rbxmx` là gói mã, tránh nhập chồng lên place đã có Server và Client.
- [ ] Trong **File → Experience Settings → Security** của bản thử, bật **Enable Studio Access to API Services** khi cần kiểm tra DataStore. Để tùy chọn này tắt trên experience thật vì Studio có thể ghi vào dữ liệu người chơi. [Hướng dẫn DataStore của Roblox](https://create.roblox.com/docs/cloud-services/data-stores)
- [ ] Thử lại khi tắt API. Kiểm tra fallback bảng xếp hạng và chơi trong RAM. Không dùng phiên này để xác nhận lưu lâu dài hay mua hàng.

## 2. Cấu hình đúng experience

- [ ] Trong Creator Dashboard, đối chiếu ID, tên, giá Robux và trạng thái bán của từng sản phẩm. Dùng ID của đúng experience cho từng bản phát hành. ID bằng 0 tắt tính năng tương ứng. Giữ `DEV_FREE_TEST_IN_STUDIO = false` trước khi publish.
- [ ] Điền 12 ID nguyên dương. Không dùng trùng ID cho hai phần thưởng cùng nhóm.

| Vị trí | Mục cần đối chiếu |
| --- | --- |
| `src/shared/MonetizationConfig.luau` → `GAMEPASSES` | `vip_collector`, `double_coins`, `auto_uv` |
| Cùng file → `DEV_PRODUCTS` | `coin_pack_s` (+600), `coin_pack_l` (+2.500), `instant_purify` |
| `src/shared/GameConfig.luau` → `ACHIEVEMENTS` | `first_win`, `first_seal`, `exorcist_10`, `blood_moon_survivor`, `coin_tycoon`, `master_collector` |

- [ ] Chạy trên Windows PowerShell 5.1 sau khi đổi cấu hình. Nếu có Luau CLI, đặt `LUAU_CLI` trỏ tới file thực thi để chạy cả fuzz test. Kiểm tra có dòng `ALL REMOTE TESTS PASSED`.

```powershell
python tools/build_roblox_artifacts.py
if ($LASTEXITCODE -eq 0) { python tools/verify_project.py --live }
```

- [ ] Yêu cầu 12/12 PASS và không còn cảnh báo ID. Lệnh này kiểm tra cấu hình cục bộ. Vẫn cần kiểm tra quyền sở hữu và trạng thái bán trên Roblox.

## 3. Studio Local Server · 2 người

- [ ] Chọn **Server & Clients**, 2 clients, chạy bằng F7. Theo dõi Output của server và cả hai client. [Hướng dẫn thử nhiều client](https://create.roblox.com/docs/studio/testing-modes)
- [ ] A soi UV và đặt giá. B vượt giá. Xác nhận Xu của A được giải phóng, B không thể dùng Xu giữ chỗ để mua nâng cấp. Chốt lô chỉ trừ một lần.
- [ ] Chạy qua đêm, phong ấn và bán tháo hai món khác nhau. Đối chiếu phí, thưởng, thu nhập và thưởng bình minh. Thử EN/VI, màn hình 392 px và ReduceMotion.
- [ ] Thử Trade, đổi món sau LOCK, chờ 3 giây, CONFIRM hai phía, sau đó thử rời phòng giữa phiên và thử mời vào ban đêm. Với UserId âm, xác nhận người chơi thắng lô vẫn bị trừ Xu đúng và có thể mời Trade. Kiểm tra badge bằng tài khoản thật trên bản thử đã publish.
- [ ] Với API bật trên bản thử, thoát và vào lại. Đối chiếu Xu, Codex, nâng cấp và thưởng tân thủ một lần. Không để server cũ tiếp tục ghi khi chuyển profile sang schema v3.

## 4. Kiểm tra bản đã publish trước khi mở Public

- [ ] Trên bản thử đã publish, vào bằng Roblox client. Studio bỏ qua AnalyticsService. Mở **Analytics → Funnels / Economy → View Events**. Dùng tài khoản mới để kiểm tra `Joined → FirstUV → FirstBid → FirstVaultWin → FirstSeal → FirstRoundComplete`. Nếu làm khác thứ tự, các mốc sau chờ đủ mốc trước. [Kiểm tra event](https://create.roblox.com/docs/production/analytics/event-types) và [quy tắc funnel](https://create.roblox.com/docs/production/analytics/funnel-events)
- [ ] Đối chiếu tiền tệ `Coins`, chiều Source/Sink, số Xu thực nhận kể cả x2, số dư và SKU. Thu nhập thụ động được gộp khoảng 30 giây hoặc chốt sớm khi có giao dịch khác. [Economy events](https://create.roblox.com/docs/production/analytics/economy-events)
- [ ] Kiểm tra quyền sở hữu 3 pass sau khi vào lại. Với phương thức kiểm thử mua hàng được phép, kiểm tra từng DevProduct, thử hủy mua và đổi server. Tránh phát sinh giao dịch Robux thật ngoài dự kiến.
- [ ] Với `instant_purify`, kiểm tra nút tắt khi không có cổ vật ma ám. Nếu bán món cuối trước khi receipt đến, lần xử lý đó phải trả `NotProcessedYet`. Khi Roblox gửi lại và có mục tiêu, chỉ thanh tẩy một lần.
- [ ] Chạy test offline với cùng PurchaseId và khi lỗi lưu. Kiểm tra 50 ID gần nhất trong `processedReceipts` và dấu ID cũ theo UserId ở `HauntedAuction_Receipts_v1`. Không xóa kho này. Không thể khôi phục ID đã bị loại khỏi profile trước khi nâng cấp. [ProcessReceipt](https://create.roblox.com/docs/reference/engine/classes/MarketplaceService#ProcessReceipt)
- [ ] Xác nhận đúng owner, start place, thiết bị, nội dung và điều kiện phát hành của tài khoản. Chạy lại build và `--live` với ID production trước khi publish bản cuối. Trong Creator Dashboard, vào **Publish settings → Manage Audience**, chọn **Public** khi sẵn sàng. [Hướng dẫn publish](https://create.roblox.com/docs/production/publishing/publish-games-and-places)
- [ ] Vào server mới, kiểm tra lỗi DataStore, receipt và số dư. Nếu cần dừng phát hành, giới hạn lại quyền truy cập và dùng bản tương thích schema v3.
