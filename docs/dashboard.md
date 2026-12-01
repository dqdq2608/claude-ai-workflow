# Dashboard "văn phòng agent"

`bin/dashboard.sh` vẽ các agent (Main và subagent) của nhiều project thành một văn phòng 3D: mỗi project là một tầng, mỗi tầng có 4 phòng. Chi tiết cách tính `$`/token, cache và server live nằm ở [docs/cost.md](cost.md); trang này hướng dẫn cách dùng.

## Chạy nhanh

Bản tĩnh: một file HTML tự chứa, mở bằng trình duyệt, không cần mạng.

```bash
bin/dashboard.sh > dashboard.html                    # mọi project trong ~/.claude/logs/workflow-version.log
bin/dashboard.sh ~/code/my-app --since 2026-01-01 > dashboard.html   # chỉ project này, từ ngày này
```

Bản live: server cục bộ, tự cập nhật mỗi 5 giây.

```bash
bin/dashboard.sh --serve              # cổng mặc định 8765
bin/dashboard.sh --serve --port 9000
```

Script in ra URL dạng `http://127.0.0.1:<port>/?k=<token>`. Mở đúng URL đó, vì thiếu token thì server trả 403. Dừng bằng Ctrl+C.

## Đọc màn hình

![Tổng quan: tầng shop-api, 4 phòng và danh sách nhân viên (dữ liệu mẫu)](images/dashboard-overview.png)

- **Tầng:** mỗi project là một tầng. Nút tầng ở đầu cột trái; bấm để đổi tầng.
- **4 phòng:** `Quản lý` (mỗi session có một quản lý là agent chính: `★ Execute` với phiên headless, `★ Chat` với phiên chat), `Planning` (critic, architect, test-strategist, Plan, Explore…), `Implement` (implementer, runner), `Review` (reviewer, security-reviewer). Avatar đi lại trong phòng, phong bì bay giữa các agent khi chúng nhắn tin cho nhau.
- **Danh sách nhân viên** (cột trái): mỗi phòng liệt kê người đang làm (chấm trạng thái, thời gian chạy, mô tả), rồi mục `Đã xong (n)` thu gọn được, mới nhất ở trên, kèm `$ · thời gian`.
- **Panel chi tiết** (cột phải): bấm một người trong danh sách hoặc trong cảnh 3D để xem loại agent, model, trạng thái, `$` và bảng token (Input, Output, Cache read, Cache write 5m/1h, tổng). Agent đã xong có thêm thẻ **Kết quả** (verdict, tổng `$`, tổng thời gian, giờ bắt đầu/xong, số lượt gọi API và tool call).
- **Esc** đóng panel.

![Panel chi tiết của một reviewer đã xong, có thẻ Kết quả (dữ liệu mẫu)](images/dashboard-panel.png)

## Tĩnh và `--serve` khác nhau thế nào

| | Tĩnh (`> dashboard.html`) | `--serve` |
|---|---|---|
| Cập nhật | Chụp một lần lúc tạo | Mỗi 5 giây (`DASH_INTERVAL`), không reload trang |
| Log từng bước, đoạn kết quả | Không có, chỉ hiện gợi ý chạy `--serve` | Có (đã che secret, không hiện lệnh Bash) |
| Cần | `jq` | `jq` và `python3` |
| Chia sẻ | Gửi được file, nhưng xem mục Riêng tư | Chỉ nghe `127.0.0.1` |

## Kiểm tra thủ công trên trình duyệt

- [ ] Kéo chuột xoay cảnh; cuộn chuột hoặc chụm 2 ngón để zoom.
- [ ] Bấm nút tầng: cảnh và danh sách đổi sang project khác.
- [ ] Bấm một avatar trong cảnh: đúng người đó được chọn trong danh sách và panel mở ra; bấm trong danh sách thì ngược lại.
- [ ] Với `--serve`: chờ một lượt cập nhật; tầng, người đang chọn, mục `Đã xong` đang mở và vị trí cuộn vẫn giữ nguyên.
- [ ] Tắt WebGL (Firefox: `about:config` → `webgl.disabled = true`): cảnh 3D ẩn, hiện thông báo "Trình duyệt không bật WebGL…", danh sách và panel vẫn dùng được.
- [ ] Thu cửa sổ còn dưới 600px: bố cục thành một cột (cảnh, danh sách, panel), khung tin nhắn ẩn.

![Không có WebGL: chỉ còn danh sách và panel](images/dashboard-nowebgl.png)

![Màn hình hẹp dưới 600px: một cột](images/dashboard-narrow.png)

## Xử lý sự cố

| Triệu chứng | Cách xử lý |
|---|---|
| Không thấy cảnh 3D, chỉ có danh sách | Trình duyệt tắt WebGL hoặc không có tăng tốc đồ hoạ. Bật WebGL (Firefox `webgl.disabled = false`, Chrome `chrome://gpu`) rồi tải lại. |
| `--serve` báo cổng đang bận | Server cũ còn sót (thường sau `kill -9`): `pkill -f dashboard-server.py` rồi chạy lại, hoặc dùng `--port N` khác. |
| `--serve` không chạy | Cần `python3`. Bản tĩnh không cần. |
| Trang 403 | Mở đúng URL có `?k=<token>` mà script in ra; token đổi mỗi lần chạy. |

## Riêng tư

File HTML tĩnh chứa **đường dẫn project trên máy bạn**, thường có cả tên user (vd. `/home/<user>/...`), cùng mô tả task của từng agent (đã che secret). Mở file và kiểm tra trước khi gửi cho người khác. Log và text kết quả không bao giờ nằm trong file tĩnh.
