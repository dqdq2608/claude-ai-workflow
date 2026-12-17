# Test case: dashboard tầng, lọc session, truy cập từ xa

Phạm vi: tính năng `feature-dashboard-floors-remote` (AC1–AC9 trong [feature plan](plans/features/feature-dashboard-floors-remote/feature-plan.md)) và các phần cũ của dashboard có thể bị ảnh hưởng. Cách dùng xem [dashboard.md](dashboard.md).

Cột **Loại**: `Tự động` = đã có assert trong `tests/dashboard.sh` / `tests/dashboard-serve.sh`; `Tay` = phải kiểm tra trên trình duyệt hoặc thiết bị thật.

## Smoke test (khoảng 5 phút, chạy sau mỗi lần sửa dashboard)

| Mã | Bước | Kết quả mong đợi | Loại |
|---|---|---|---|
| SM1 | `./tests/dashboard.sh && ./tests/dashboard-serve.sh` | Cả hai pass (hoặc in `SKIP` khi sandbox chặn bind loopback) | Tự động |
| SM2 | `bin/dashboard.sh --serve` | In URL `http://127.0.0.1:8765/?k=<token>`, không có traceback | Tay |
| SM3 | Mở URL có token (local hoặc qua `ssh -L 8765:127.0.0.1:8765 …`) | Trang tải, có nút tầng, danh sách và cảnh 3D | Tay |
| SM4 | Mở URL bỏ `?k=…` | 403 | Tự động + Tay |
| SM5 | Bấm một nút tầng khác | Cảnh và danh sách đổi sang project đó | Tay |
| SM6 | Bấm một người trong danh sách | Panel chi tiết mở, đúng người đó | Tay |
| SM7 | Chờ một lượt cập nhật (~15–20 giây) | Trang tự cập nhật, không reload | Tay |
| SM8 | `bin/dashboard.sh > /tmp/d.html`, mở file | Trang tĩnh mở được, không cần mạng | Tay |

## Regression test

### Tầng và số đếm

| Mã | AC | Bước | Kết quả mong đợi | Loại |
|---|---|---|---|---|
| RG1 | AC1 | Mở trang khi có project không hoạt động trong 24 giờ | Chỉ hiện tầng có người hoạt động; có nút `Hiện tất cả (n)` | Tự động + Tay |
| RG2 | AC1 | Bấm `Hiện tất cả (n)`, rồi `Chỉ tầng hoạt động (m)` | Hiện thêm tầng ghi `không hoạt động 24h`, rồi ẩn lại; số tầng của tầng hoạt động không đổi | Tự động + Tay |
| RG3 | AC2 | Không có tầng nào hoạt động | Danh sách hiện thông báo rỗng và nút hiện tất cả | Tự động |
| RG4 | AC3 | Xem nút tầng và tiêu đề phòng | Nút tầng có `n làm` / `n chờ`; tiêu đề phòng có `n làm · n chờ · n xong`, thêm `· n dừng` khi có | Tự động + Tay |
| RG5 | AC5 | Project có > 24 subagent trong 24 giờ | Chỉ hiện 24 người mới nhất; cuối danh sách ghi số người cũ hơn bị ẩn | Tự động |
| RG6 | AC5 | Project A có 26 subagent, project B có 3 subagent cũ hơn | A hiện 24 (còn 2), B vẫn hiện đủ 3: giới hạn tính riêng từng project | Tự động |
| RG7 | — | Project có tên thư mục chứa ký tự lạ (`x$(touch CANARY)`, dấu nháy) | Không tạo file canary; tên hiện như dữ liệu, không bị chạy | Tự động |

### Trạng thái

| Mã | AC | Bước | Kết quả mong đợi | Loại |
|---|---|---|---|---|
| RG8 | AC6 | Subagent chưa xong, im 119 / 120 / 1799 / 1800 giây | `đang làm` / `đang chờ` / `đang chờ` / `dừng dở` | Tự động |
| RG9 | AC6 | Xem người `dừng dở` | Nằm trong mục thu gọn cùng `Đã xong`; không tính vào số làm/chờ; panel ghi `dừng dở` | Tự động + Tay |
| RG10 | AC6 | Để trang mở đến khi một người chuyển sang `dừng dở` | Avatar rời bàn trong cảnh 3D; người đã dừng dở từ lúc mở trang thì không vẽ | Tay |
| RG11 | — | Quản lý im từ 30 phút | Hiện `phiên đã kết thúc` | Tay |

### Lọc theo session

| Mã | AC | Bước | Kết quả mong đợi | Loại |
|---|---|---|---|---|
| RG12 | AC4 | Mở tầng có ≥ 2 session | Có hàng chip `Tất cả` và từng phiên; mỗi dòng có tag session | Tự động |
| RG13 | AC4 | Mở tầng chỉ có 1 session | Không có chip, không có tag | Tự động |
| RG14 | AC4 | Chọn một chip | Danh sách và khung tin nhắn chỉ còn phiên đó; người phiên khác mờ đi trong cảnh 3D | Tự động + Tay |
| RG15 | AC4 | Chọn `Tất cả` | Trở lại đầy đủ | Tự động + Tay |
| RG16 | AC8 | Chọn tầng, bật hiện tất cả, chọn chip, chờ một lượt cập nhật | Tầng, toggle, chip, màu session, người đang chọn, mục `Đã xong` đang mở, vị trí cuộn giữ nguyên | Tự động + Tay |
| RG17 | AC8 | Phiên đang lọc biến mất sau cập nhật | Bộ lọc tự về `Tất cả` | Tự động |

### Truy cập từ xa và bảo mật server

| Mã | AC | Bước | Kết quả mong đợi | Loại |
|---|---|---|---|---|
| RG18 | AC7 | Token sai hoặc thiếu | 403 | Tự động |
| RG19 | AC7 | Không có `--allow-host`, gửi `Host: box.tail0.ts.net` | 403; `localhost` và `127.0.0.1` vẫn 200 như trước | Tự động |
| RG20 | AC7 | `--allow-host box.tail0.ts.net`, Host đúng (kể cả viết hoa) + token đúng | 200 | Tự động |
| RG21 | AC7 | Host giả: `evil.box.tail0.ts.net`, `box.tail0.ts.net.evil.com`, sai cổng, Host rỗng, `X-Forwarded-Host` | 403 | Tự động |
| RG22 | AC7 | Request có header `Tailscale-Funnel-Request` | 403 dù Host và token đúng | Tự động |
| RG23 | AC7 | `--allow-host` không có giá trị hoặc giá trị sai | Thoát mã 2, báo lỗi nhắc `--allow-host` | Tự động |
| RG24 | AC7 | `ss -ltnp \| grep 8765` khi đang `--serve` | Chỉ nghe `127.0.0.1` | Tay |
| RG25 | — | Laptop: `ssh -L 8765:127.0.0.1:8765 <user>@<host>`, mở URL | Trang tải và tự cập nhật | Tay |
| RG26 | — | Máy chủ: `--serve --allow-host <machine>.<tailnet>.ts.net` + `tailscale serve 8765`; laptop (tắt tunnel SSH) mở `https://<machine>.<tailnet>.ts.net/?k=<token>` | Trang tải và tự cập nhật | Tay |
| RG27 | — | Như RG26 nhưng bỏ token | 403 | Tay |
| RG28 | — | Biến thể `tailscale serve --http=80 8765`, mở URL bằng `http://` | Trang tải | Tay |
| RG29 | — | Sau khi test: tắt `tailscale serve` (Ctrl+C hoặc `tailscale serve --https=443 off`) | `tailscale serve status` báo "No serve config" | Tay |

### Màn hình hẹp và iPhone

| Mã | AC | Bước | Kết quả mong đợi | Loại |
|---|---|---|---|---|
| RG30 | AC9 | Thu cửa sổ dưới 720px | Một cột: danh sách, cảnh, panel; không cuộn ngang cả trang | Tự động (CSS) + Tay |
| RG31 | AC9 | Dưới 600px | Khung tin nhắn ẩn | Tay |
| RG32 | AC9 | iPhone qua URL `ts.net` | Nút tầng và chip cuộn ngang; nút ≥ 44px, dễ chạm | Tay |
| RG33 | AC9 | iPhone: chạm một người | Trang cuộn tới panel chi tiết | Tự động + Tay |

### Tính năng cũ

| Mã | Bước | Kết quả mong đợi | Loại |
|---|---|---|---|
| RG34 | Kéo chuột xoay cảnh; cuộn chuột hoặc chụm 2 ngón | Xoay và zoom được | Tay |
| RG35 | Bấm avatar trong cảnh 3D | Đúng người được chọn trong danh sách, panel mở | Tay |
| RG36 | Nhấn Esc | Panel đóng | Tự động + Tay |
| RG37 | Agent đã xong | Panel có thẻ **Kết quả** (verdict, `$`, thời gian, số lượt gọi) và bảng token | Tay |
| RG38 | Tắt WebGL (Firefox `webgl.disabled = true`) | Cảnh 3D ẩn, hiện thông báo "Trình duyệt không bật WebGL…", danh sách và panel vẫn dùng được | Tự động + Tay |
| RG39 | Bản tĩnh: tìm token, log, text kết quả trong file HTML | Không có; mô tả đã che secret; có gợi ý chạy `--serve` | Tự động |
| RG40 | `--serve`: xem log từng bước của một agent | Có log, đã che secret, không hiện lệnh Bash | Tự động + Tay |
| RG41 | Server cũ còn chạy, chạy `--serve` lần nữa | Báo cổng đang bận; `--port N` khác chạy được | Tay |
