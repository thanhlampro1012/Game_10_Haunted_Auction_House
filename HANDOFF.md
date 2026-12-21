# Haunted Auction House · Bàn giao ngày 22/12/2026

**Trạng thái hiện tại — sẵn sàng thử Private. Chưa publish lên Roblox.** Bản gốc trong thư mục dự án vẫn để 12 ID bằng 0 và tắt cấp thử miễn phí. Chưa có phiên Roblox Studio kết nối để kiểm tra trong game. Chưa commit hoặc push các thay đổi của lần bàn giao này.

Dùng `dist/HauntedAuctionHouse-Private-v5.zip` nếu nhận bàn giao qua ZIP. Bản Private cũ không có hậu tố v5 đã lỗi thời. Không cho server v3/v4 ghi vào cùng DataStore sau khi chạy v5. Khi khôi phục cần dùng bản đọc được cả profile v5 và giao dịch dở dang trong `TradeJournal`.

## Phần cần chủ tài khoản thực hiện

1. **Đăng nhập và chọn chủ sở hữu.** Mở [bản chơi thử](Game_10_Haunted_Auction_House_MVP.rbxlx) trong Roblox Studio. Publish tới experience thử riêng ở chế độ Private. Tạo experience chính cũng ở Private trước khi tạo ID chính thức. Đề xuất giới hạn **8 người mỗi server** vì bản đồ hiện có 8 Gallery.
2. **Duyệt trang game, giá và quyền lợi.** Dùng [nội dung EN/VI và 14 hình PNG](release/STORE.md). Kiểm tra bản xem trước, nội dung, quyền sử dụng và trạng thái kiểm duyệt hình. Schema v5 lưu Gallery và mức Ám Quẻ. Món đã thanh tẩy hoặc có Mutation được bảo vệ khỏi tự bán. Khi cả 3 bệ đều được bảo vệ, người chơi cần tự bán hoặc Trade trước khi đấu giá tiếp.
3. **Tạo 3 GamePass, 3 DevProduct và 6 Badge trên đúng experience.** Dùng ID của từng mục, tránh nhầm với ID ảnh. Theo [quota Badge của Roblox](https://create.roblox.com/docs/production/publishing/badges), mỗi experience có 5 lượt miễn phí trong 24 giờ GMT. Đợi lượt miễn phí tiếp theo để tạo Badge thứ sáu nếu Dashboard báo phí. Chỉ chủ tài khoản quyết định chi Robux.
4. **Điền ID** vào `release/ids.production.json`. Khi kiểm thử đủ tính năng trên experience thử, dùng bộ ID riêng trong `release/ids.test.json`. Hai file đã có sẵn trên máy và được Git bỏ qua. Nếu lấy dự án từ GitHub, sao chép [file mẫu](release/ids.example.json) thành tên tương ứng. Chỉ nhập số nguyên dương. Không cần cung cấp mật khẩu, cookie hay API key.
5. **Thử trên Studio và thiết bị thật** theo [GO_LIVE.md](GO_LIVE.md). Ghi kết quả bên dưới. Chỉ bật Studio Access to API Services trên experience thử. Tránh dùng giao dịch Robux thật khi chưa duyệt chi phí.
6. **Xác nhận phát hành.** Kiểm tra owner, start place, ID và giá thật, trả lời Content Maturity theo trải nghiệm thực tế, chọn thiết bị và đối tượng. Publish bản production đúng đích ở chế độ Private. Chỉ chuyển Public sau khi đã kiểm tra thành công. Giữ bản trước để khôi phục.

Nhạc nền gốc [Midnight Gavel](release/audio/MidnightGavel.wav) dài 32 giây. Nếu sử dụng, xem hướng dẫn upload ở [GO_LIVE.md](GO_LIVE.md). Đây là ID âm thanh tùy chọn ngoài 12 ID thương mại và Badge.

## Tự động sau khi có ID

Nếu muốn Codex hỗ trợ thao tác trong Studio, cài plugin Roblox Studio, đăng nhập và kết nối đúng place thử. Bạn cũng có thể mở trực tiếp file trong Studio để kiểm thử. Các bước dưới đây chạy tại máy, không cần plugin.

Chạy lệnh tương ứng từ thư mục dự án bằng Windows PowerShell 5.1. Có thể giao lại cho Codex chạy khi đã điền ID.

```powershell
python tools/prepare_release.py test
```

```powershell
python tools/prepare_release.py production
```

Mỗi lệnh điền ID trong bản sao tạm, chạy build và `verify_project.py --live`. Khi thành công, mở file `*_MVP.rbxlx` trong **`dist/test/`** hoặc **`dist/production/`** tương ứng. So khớp file `ids.json` đi kèm với Dashboard. Nếu thư mục đích đã tồn tại, đổi tên bản cũ để lưu dự phòng trước khi build lần nữa.

**Không publish file ở thư mục gốc thay cho bản trong dist.** Quy trình trên giữ nguyên source gốc nên `verify_project.py --live` chạy tại gốc vẫn báo thiếu ID. Không đồng bộ Rojo từ source gốc vào bản đã gắn ID. Script không truy cập Roblox, không xác nhận ID thuộc experience nào và không tự publish.

## Điều kiện đề xuất để đánh giá 9+/10

Chỉ chấm sau khi có kết quả cho từng nhóm. Mục tiêu dưới đây dùng cho đợt thử Private. Ghi thiết bị, số người, phiên bản và ngày thử để có thể đối chiếu.

| Nhóm | Cách xác nhận | Hiện tại |
| --- | --- | --- |
| Gameplay | 8 vòng có đủ 24 lô, 2 Đêm Trăng Máu. Thử lại với 2 và 8 client, không kẹt pha hoặc mất lượt bấm. | Đạt mô phỏng, chờ Studio |
| Code | 12/12, Selene sạch, Rojo build, compile Luau và test offline đều qua. Kiểm tra thêm Script Analysis trong Studio. | Đạt cục bộ, chờ Studio |
| Dữ liệu | So sánh hai kho đồ sau ngắt Trade, mất kết nối lúc thanh tẩy và vào lại. Không có trường hợp mất món, nhân đôi Xu hay cấp trùng. | Đạt trên DataStore giả, chờ Private |
| Hình ảnh và âm thanh | Đo FPS trên điện thoại mục tiêu khi đầy 24 bệ. Mục tiêu 95% khung hình dưới 33,4 ms. Thử EN/VI ở 392 px, cả hai chiều, nghe đủ các hiệu ứng và thử tắt từng loại âm. | Chưa đo |
| Giữ chân | Thử với 10 người mới, mục tiêu 9 người tự soi UV và đặt giá trong vòng đầu. Ghi tỷ lệ phong ấn, vào vòng hai và quay lại sau 1 ngày, 7 ngày theo từng nhóm người chơi. | Chưa có người chơi thử |
| Phát hành | Cả 12 ID đúng chủ sở hữu, đúng experience, 2 gói qua kiểm định, quyền lợi khớp Shop và giao dịch thử thành công. | Chờ ID và tài khoản |

## Phiếu kiểm thử cần điền

| Hạng mục | Kết quả hoặc lỗi cần xử lý |
| --- | --- |
| Studio hai client, giữ chỗ Xu, đấu giá và Trade đủ hai bước | Chưa thử |
| Điện thoại 392 px và PC, EN/VI, ReduceMotion, âm thanh | Chưa thử |
| Vào lại, lưu Xu, Codex, thưởng một lần, bảng xếp hạng | Chưa thử |
| Giá trong Shop khớp hộp thoại Roblox, 3 pass và 3 product, hủy mua, đổi server | Chưa thử |
| Kho đang đấu hiện đúng món trước khi trả giá với gói Xu bật, quyền Trade của cả hai bên | Chưa thử |
| Badge, Analytics và Output trên bản Private với tài khoản thật | Chưa thử |
| Owner, start place, nội dung, ảnh, bộ ID, giá bán và quyết định Public | Chờ chủ tài khoản |

## Kết quả cục bộ

- Windows PowerShell 5.1. Build 24 script đồng bộ, 12/12 PASS, Selene 0.27.1 không lỗi hay cảnh báo, Rojo 7.4.4 build thành công. Kiểm tra 287 cặp bản dịch EN/VI.
- Luau CLI kiểm tra offline 79 ca, gồm 235 lời gọi sai dữ liệu, ngắt ở từng lần ghi trong 5 bước của TradeJournal, mất kết nối trước giao dịch, khôi phục receipt và mô phỏng 8 người trong 8 vòng. Dữ liệu giả và thời gian mô phỏng không đo được độ trễ thật của Roblox.
- `tools/test_release.py` loại 12 bộ cấu hình sai. Hai bộ ID mô phỏng độc lập qua kiểm định trong thư mục tạm. Đã đối chiếu 12 ID bên trong cả hai định dạng của mỗi bản. 14 PNG mở được và đúng kích thước.
- Bản gốc chạy `--live` trả mã 1 vì thiếu đủ 12 ID thật. Chưa kiểm chứng thu tiền, quyền sở hữu, dịch vụ Roblox thật hoặc điều kiện phát hành.
