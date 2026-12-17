# Dashboard "văn phòng agent"

`bin/dashboard.sh` vẽ các agent (Main và subagent) của nhiều project thành một văn phòng 3D: mỗi project là một tầng, mỗi tầng có 4 phòng. Chi tiết cách tính `$`/token, cache và server live nằm ở [docs/cost.md](cost.md); trang này hướng dẫn cách dùng.

## Chạy nhanh

Bản tĩnh: một file HTML tự chứa, mở bằng trình duyệt, không cần mạng.

```bash
bin/dashboard.sh > dashboard.html                    # mọi project trong ~/.claude/logs/workflow-version.log
bin/dashboard.sh ~/code/my-app --since 2026-01-01 > dashboard.html   # chỉ project này, từ ngày này
```

Bản live: server cục bộ, tự cập nhật. Mỗi lượt cập nhật mất thời gian dựng trang cộng 5 giây nghỉ (đo được 17 giây với 10 project), không phải đúng 5 giây; chỉ định một project thì nhanh hơn.

```bash
bin/dashboard.sh --serve              # cổng mặc định 8765
bin/dashboard.sh --serve --port 9000
```

Script in ra URL dạng `http://127.0.0.1:<port>/?k=<token>`. Mở đúng URL đó, vì thiếu token thì server trả 403. Dừng bằng Ctrl+C.

## Đọc màn hình

Các ảnh chụp trong trang này là của phiên bản trước.

![Tổng quan: tầng shop-api, 4 phòng và danh sách nhân viên (dữ liệu mẫu)](images/dashboard-overview.png)

- **Tầng:** mỗi project là một tầng. Nút tầng ở đầu cột trái; bấm để đổi tầng.
- **Chỉ tầng hoạt động:** mặc định chỉ hiện tầng có người hoạt động trong 24 giờ qua. Nút `Hiện tất cả (n)` hiện thêm các tầng còn lại (ghi `không hoạt động 24h`); bấm `Chỉ tầng hoạt động (n)` để ẩn lại.
- **Số đếm:** mỗi nút tầng và mỗi chip session có `n làm` / `n chờ`; tiêu đề mỗi phòng có `n làm · n chờ · n xong`, thêm `· n dừng` khi có người dừng dở.
- **Trạng thái:** `đang làm` là vừa ghi log trong 2 phút qua; `đang chờ` là im từ 2 đến dưới 30 phút; `dừng dở` là im từ 30 phút trở lên mà chưa xong (nằm cùng mục thu gọn với `Đã xong`). Quản lý im từ 30 phút thì hiện `phiên đã kết thúc`.
- **Lọc theo session:** khi tầng có từ 2 session trở lên sẽ có hàng chip (`Tất cả` và từng phiên). Chọn một phiên thì danh sách và khung tin nhắn chỉ còn phiên đó, còn người của phiên khác bị làm mờ trong cảnh 3D.
- **Giới hạn:** mỗi project chỉ hiện 24 subagent mới nhất và cả trang tối đa 96 subagent mới nhất (trong 24 giờ); cuối danh sách ghi còn bao nhiêu người cũ hơn không hiển thị.
- **4 phòng:** `Quản lý` (mỗi session có một quản lý là agent chính: `★ Execute` với phiên headless, `★ Chat` với phiên chat), `Planning` (critic, architect, test-strategist, Plan, Explore…), `Implement` (implementer, runner), `Review` (reviewer, security-reviewer). Avatar đi lại trong phòng, phong bì bay giữa các agent khi chúng nhắn tin cho nhau.
- **Danh sách nhân viên** (cột trái): mỗi phòng liệt kê người đang làm (chấm trạng thái, thời gian chạy, mô tả), rồi mục `Đã xong (n)` thu gọn được, mới nhất ở trên, kèm `$ · thời gian`.
- **Panel chi tiết** (cột phải): bấm một người trong danh sách hoặc trong cảnh 3D để xem loại agent, model, trạng thái, `$` và bảng token (Input, Output, Cache read, Cache write 5m/1h, tổng). Agent đã xong có thêm thẻ **Kết quả** (verdict, tổng `$`, tổng thời gian, giờ bắt đầu/xong, số lượt gọi API và tool call).
- **Esc** đóng panel.

![Panel chi tiết của một reviewer đã xong, có thẻ Kết quả (dữ liệu mẫu)](images/dashboard-panel.png)

## Tĩnh và `--serve` khác nhau thế nào

| | Tĩnh (`> dashboard.html`) | `--serve` |
|---|---|---|
| Cập nhật | Chụp một lần lúc tạo | Dựng lại rồi nghỉ 5 giây (`DASH_INTERVAL`), không reload trang |
| Log từng bước, đoạn kết quả | Không có, chỉ hiện gợi ý chạy `--serve` | Có (đã che secret, không hiện lệnh Bash) |
| Cần | `jq` | `jq` và `python3` |
| Chia sẻ | Gửi được file, nhưng xem mục Riêng tư | Chỉ nghe `127.0.0.1`; xem từ máy khác theo mục dưới |

## Xem từ laptop hoặc iPhone

Hai cách này dành cho `--serve`. Bản tĩnh thì phải copy file HTML sang máy kia. Nên chạy các lệnh trên máy chủ trong `tmux` để chúng không tắt khi đóng phiên SSH. Token đổi mỗi lần khởi động `--serve`, nên phải mở lại URL mới.

### 1. Không cần cài đặt gì thêm: SSH port forwarding

Chạy `bin/dashboard.sh --serve` trên máy chủ, rồi trên laptop:

```bash
ssh -L 8765:127.0.0.1:8765 <user>@<host>
```

Trên iPhone, tạo local port forwarding trong Termius (cổng 8765 tới `127.0.0.1:8765`). Sau đó mở đúng URL `http://127.0.0.1:8765/?k=<token>` mà script in ra.

### 2. Truy cập trực tiếp qua Tailscale

Bật HTTPS cho tailnet một lần (lưu ý: tên máy sẽ nằm trong log chứng chỉ công khai). Sau đó chạy ở hai terminal:

```bash
bin/dashboard.sh --serve --allow-host <machine>.<tailnet>.ts.net   # terminal 1
tailscale serve 8765                                               # terminal 2, tắt bằng Ctrl+C
```

Mở URL `https://<machine>.<tailnet>.ts.net/?k=<token>` mà script in ra. Với HTTPS mặc định, truyền tên không kèm cổng, vì trình duyệt bỏ `:443` khỏi header `Host`.

Biến thể:

- Chạy nền: `tailscale serve --bg 8765`, tắt bằng `tailscale serve --https=443 off`. Nhớ tắt: proxy `--bg` để quên sẽ phơi ra bất cứ thứ gì dùng cổng 8765 sau đó.
- Không dùng HTTPS: `tailscale serve --http=80 8765` (kèm `--bg` thì tắt bằng `tailscale serve --http=80 off`). Script vẫn in URL bắt đầu bằng `https://`, phải đổi thành `http://`. HTTP chỉ được bảo vệ khi Tailscale đang kết nối.

Không bao giờ dùng `tailscale funnel` (đưa trang ra internet công khai); server từ chối request đến qua Funnel.

## Kiểm tra thủ công trên trình duyệt

Danh sách đầy đủ test case smoke và regression: [dashboard-test-cases.md](dashboard-test-cases.md).

- [ ] Kéo chuột xoay cảnh; cuộn chuột hoặc chụm 2 ngón để zoom.
- [ ] Bấm nút tầng: cảnh và danh sách đổi sang project khác.
- [ ] Bấm một avatar trong cảnh: đúng người đó được chọn trong danh sách và panel mở ra; bấm trong danh sách thì ngược lại.
- [ ] Với `--serve`: chờ một lượt cập nhật; tầng, người đang chọn, mục `Đã xong` đang mở và vị trí cuộn vẫn giữ nguyên.
- [ ] Tắt WebGL (Firefox: `about:config` → `webgl.disabled = true`): cảnh 3D ẩn, hiện thông báo "Trình duyệt không bật WebGL…", danh sách và panel vẫn dùng được.
- [ ] Thu cửa sổ còn dưới 720px: bố cục thành một cột (danh sách, cảnh, panel); dưới 600px khung tin nhắn ẩn.
- [ ] Chọn một chip session: người của phiên khác mờ đi trong cảnh 3D, khung tin nhắn chỉ còn phiên đó; chọn `Tất cả` thì trở lại.
- [ ] iPhone: hàng nút tầng và chip session cuộn ngang, nút đủ to để chạm; chạm một người thì cuộn tới panel.
- [ ] Tailscale: mở URL `ts.net` từ thiết bị khác trong tailnet, trang tải và tự cập nhật.

![Không có WebGL: chỉ còn danh sách và panel](images/dashboard-nowebgl.png)

![Màn hình hẹp: một cột](images/dashboard-narrow.png)

## Xử lý sự cố

| Triệu chứng | Cách xử lý |
|---|---|
| Không thấy cảnh 3D, chỉ có danh sách | Trình duyệt tắt WebGL hoặc không có tăng tốc đồ hoạ. Bật WebGL (Firefox `webgl.disabled = false`, Chrome `chrome://gpu`) rồi tải lại. |
| `--serve` báo cổng đang bận | Server cũ còn sót (thường sau `kill -9`): `pkill -f dashboard-server.py` rồi chạy lại, hoặc dùng `--port N` khác. |
| `--serve` không chạy | Cần `python3`. Bản tĩnh không cần. |
| Trang 403 | Mở đúng URL có `?k=<token>` mà script in ra; token đổi mỗi lần chạy. Nếu truy cập qua tên máy khác `127.0.0.1`/`localhost` thì chạy lại với `--allow-host <tên>`. |

## Riêng tư

File HTML tĩnh chứa **đường dẫn project trên máy bạn**, thường có cả tên user (vd. `/home/<user>/...`), cùng mô tả task của từng agent (đã che secret). Mở file và kiểm tra trước khi gửi cho người khác. Log và text kết quả không bao giờ nằm trong file tĩnh.
