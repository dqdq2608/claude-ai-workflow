# Chi phí: log, report, benchmark

## Theo dõi chi phí (tóm tắt)

- **Mỗi milestone/feature (miễn phí):** bước Finish của `feature-workflow` tự ghi `docs/<slug>-cost-report-<ngày>.md` (chỉ các session của milestone đó) và gợi ý `/cost-review <file>`. Verdict trong report chỉ mang tính tham khảo.
- **Cả project:** `/cost-review <project_dir>` (chế độ project): so các milestone với nhau và với report tổng, tự tạo report còn thiếu.
- **Mỗi thay đổi workflow (tốn tiền):** checkout từng phiên bản, chạy `bin/benchmark.sh run` cho từng bản, rồi `bin/benchmark.sh compare <A> <B>` (`A`, `B` là cột `wf` trong `bench.tsv`). Mỗi task·rep tốn khoảng $0.7–5.
- Artifact từng lần chạy (thư mục làm việc, JSON của session con) nằm ở `~/.claude/logs/bench/`, kết quả ở `~/.claude/logs/bench.tsv`.
- Trong lúc benchmark không dùng phiên Claude nào khác: file workflow đổi giữa chừng thì script dừng.

## Monitor agent (hook log)

`hooks/log-subagent.sh` chạy mỗi khi một subagent xong việc và ghi 1 dòng vào `~/.claude/logs/agents.log`:

```
2026-11-14 10:02:11  my-app         implementer        claude-sonnet-5-5  in=192    cw=76184    cr=4948791   out=22623   $0.912      420s  T3 — Add refund endpoint
```

| Cột | Ý nghĩa |
|---|---|
| `in` | Input mới, không có trong cache (giá đầy đủ) |
| `cw` | Ghi vào cache: ×1.25 giá input với TTL 5 phút, ×2 với TTL 1 giờ |
| `cr` | Đọc từ cache (rẻ: 0.05× trên Opus/Sonnet 5.5) |
| `out` | Token model viết ra (đắt nhất) |
| `$` | Chi phí ước tính theo bảng giá trong script, cập nhật ngày 2026-11-03. Ra `?` nếu gặp model không có trong bảng |

Cột thứ 2 là tên project (thư mục `cwd`). Lọc theo project: `grep my-app ~/.claude/logs/agents.log`. Agent nội bộ của Claude Code (không tên, không lưu transcript) hiện thành `internal (no transcript)`.

Cài: thêm vào `~/.claude/settings.json` (gộp vào mục `hooks` nếu đã có):
```json
"SubagentStop": [
  { "hooks": [ { "type": "command", "command": "~/claude-ai-workflow/hooks/log-subagent.sh", "timeout": 10 } ] }
]
```
Xem trực tiếp: `tail -f ~/.claude/logs/agents.log`. Payload thô của lần gần nhất nằm ở `~/.claude/logs/last-subagent-hook.json` (để debug). Cần có `jq`.

## Thống kê task và dọn tài nguyên

Mô hình chi phí tài nguyên đầy đủ: [cost-model.md](cost-model.md).

- **`tasks.tsv`** do `bin/task-stats.sh` dựng từ log và git của project. File lưu token; $ tính lúc truy vấn nên đổi bảng giá không cần dựng lại. Dùng: `bin/task-stats.sh <project_dir>... [--wf V]` (`--wf` lọc theo phiên bản workflow). `/cost-estimate` đọc file này để ước tính $/task theo lớp.
- **`bin/resource-cleanup.sh [project_dir] [--apply] [--include-pulled]`** dọn image/volume mà ledger ghi là do project tạo. Chỉ người dùng chạy, agent không chạy. Mặc định là dry-run, chỉ liệt kê; thêm `--apply` mới xoá. Không bao giờ xoá ref của project khác, image đang dùng, hay cache. `--include-pulled` thêm cả image `docker pull` (mặc định bỏ qua).

## Báo cáo chi phí và tối ưu

**1. Tạo report** khi xong project hoặc feature. Script không gọi API nên không tốn token:
```bash
~/claude-ai-workflow/bin/cost-report.sh ~/path/to/project > ~/path/to/project/docs/cost-report.md
```
Không có tham số thì report tính mọi session của project, tức report tổng. Report một milestone thêm `--since <T>` (và `--until <T>`): chỉ giữ các session **bắt đầu** trong khoảng [since, until) và các commit task trong khoảng đó; giờ không ghi múi giờ là giờ máy. Report lọc in thêm dòng `_Range: since … · until …_` ở cuối; milestone sau lấy `since` từ `until` của dòng này, không có thì từ dòng `Generated`. Finish tự làm việc này, tên file theo plan: `docs/milestone-2-cost-report-<ngày>.md`. Milestone cuối ghi thêm `docs/project-cost-report-<ngày>.md`.

Transcript là nguồn dữ liệu duy nhất. Claude Code xoá transcript cũ sau `cleanupPeriodDays` ngày, nên đặt giá trị lớn trong `~/.claude/settings.json` (ví dụ `"cleanupPeriodDays": 365`). Report milestone đã ghi ra file vẫn giữ số liệu khi transcript không còn.

Report gồm:
- tổng chi phí, tách Main Agent và subagent;
- bảng theo agent và theo model;
- top 10 lượt chạy đắt nhất;
- các dấu hiệu bất thường: tỉ lệ cache hit, tỉ trọng output, lượt chạy có hơn 50 lần gọi API, task lặp lại;
- chi phí theo từng session, kèm phiên bản workflow;
- **so sánh theo phiên bản workflow**: $/task, số lượt gọi của Main mỗi task, cache read mỗi lượt gọi, số lệnh Bash của Main, số lần compact, độ dài hand-back trung bình. So các số theo đơn vị này, không so tổng, vì khối lượng việc mỗi lần khác nhau.

Phiên bản workflow của mỗi session lấy từ `~/.claude/logs/workflow-version.log`, do hook `SessionStart` (`active-plan.sh`) ghi lại: commit HEAD của repo này, nhánh, có sửa chưa commit hay không. Session từ trước khi có hook thì lấy commit tại lúc session bắt đầu, hiện dạng `≈hash`. Cách suy ra này không thấy thay đổi chưa commit hay việc đổi nhánh.

**2. Nhờ Claude phân tích:** trong project, gõ
```
/cost-review docs/cost-report.md
```
Claude đọc report và transcript của các lượt chạy đắt nhất, rồi đề xuất thay đổi kèm bằng chứng, file cần sửa trong repo này và mức tiết kiệm ước tính. Claude chỉ sửa sau khi bạn duyệt.

**Chế độ project:** `/cost-review <project_dir>`. Claude đọc mọi report milestone và report tổng, dựng bảng xu hướng mỗi milestone một dòng ($, $/task, tỉ trọng Main, FPA, rework, lượt > 50 call), nối các thay đổi giữa hai milestone với commit workflow trong khoảng đó, và kiểm tổng các milestone khớp report tổng (±5%). Milestone (file `docs/plans/milestone-*-implementation-plan.md` hoặc plan feature đã Done) chưa có report thì: thiếu ở cuối → tự tạo; thiếu ở giữa → không tạo, vì report sau đã chứa các session đó (tạo nữa là đếm hai lần).

Bảng giá nằm ở `lib/prices.json`: mỗi dòng `{model, since, input, cw5m, cw1h, cache_read, output}` ($ cho 1M token), mỗi model có thể có nhiều dòng theo ngày `since` (giá tại thời điểm của từng message). `lib/pricing.jq` chỉ chứa logic tra giá; hook, report và dashboard đều đọc `prices.json`.

**Cập nhật giá.** `bin/update-prices.sh --check` so `prices.json` với trang giá chính thức (exit 0 = không đổi, 10 = có thay đổi, in diff); `--apply [--since YYYY-MM-DD]` ghi dòng giá mới. Hook `SessionStart` (`hooks/active-plan.sh`) chạy `--check` nền mỗi tuần một lần và ghi diff vào `~/.claude/logs/price-diff.txt`; session sau sẽ báo "Model price changes found". Lỗi kiểm tra thì thử lại mỗi ngày.

**Dashboard.** `bin/dashboard.sh [project_dir...] [--since T] > dashboard.html` tạo một file HTML tự chứa (không script/style ngoài) dạng "văn phòng agent" cho nhiều project; three.js r149 (`lib/vendor/three.min.js`) được nhúng inline một lần. Không có tham số thì lấy các cwd trong `~/.claude/logs/workflow-version.log` (bỏ thư mục benchmark và thư mục không còn). Trang mặc định chỉ hiện tầng có người hoạt động trong 24 giờ qua (nút `Hiện tất cả` để xem hết), đếm `n làm`/`n chờ` theo tầng và phòng, hiện `dừng dở` cho agent im từ 30 phút mà chưa xong, lọc được theo session khi tầng có từ 2 session, chỉ giữ 24 subagent mới nhất mỗi project (ghi số người cũ hơn) và xếp một cột dưới 720px. Mỗi project là một tầng trong cảnh 3D: 2×2 phòng, mỗi phòng có góc nghỉ riêng, avatar đi lại, phong bì bay khi có tin nhắn giữa các agent; trình duyệt không có WebGL thì chỉ còn danh sách và panel. Cột trái là danh sách nhân viên theo phòng: Quản lý (mỗi session một quản lý, tức agent chính: `★ Execute` nếu là phiên headless trong `~/.claude/logs/exec/`, không thì `★ Chat`), Planning (requirements-critic, architect-reviewer, test-strategist, Plan, Explore, web-fetch, general-purpose, claude-code-guide và mọi loại lạ), Implement (implementer, runner), Review (reviewer, security-reviewer). Mỗi phòng liệt kê người đang làm (chấm trạng thái, thời gian chạy, mô tả), rồi mục `Đã xong (n)` thu gọn được (mới nhất trước, `$ · thời gian`). Chọn một người thì panel bên phải hiện loại, model, trạng thái, `$` và bảng token (Input, Output gồm thinking, Cache read, Cache write 5m/1h, tổng) lấy từ run record của đúng transcript đó (nối theo id; quản lý dùng run của agent chính trong session); xong rồi thì có thẻ **Kết quả** (verdict, đoạn kết quả, tổng `$`, tổng thời gian, giờ bắt đầu/xong, số lượt gọi API và tool call). Esc đóng panel. Mọi `$` tính từ token tại lúc tạo report, không đọc cột `$` của `agents.log`. Log từng bước (giờ bắt đầu, thời gian bước, token của lượt gọi API, đã che secret, không bao giờ hiện lệnh Bash, chỉ `description` của nó) và đoạn kết quả chỉ có khi chạy `--serve`; file HTML tĩnh không bao giờ chứa log hay text kết quả mà hiện gợi ý chạy `--serve`. Đặt `DASH_NOW` để cố định giờ tạo (output xác định).

**3. Kết quả theo phiên bản workflow (mục Outcomes by workflow version).** Report đọc `git log --all --no-merges` của project, nối commit task (trailer `Task:`) với session qua trailer `Session:`, rồi in N, L, C, Cn, FPA, R, M, E, T cho từng phiên bản và một dòng verdict. Verdict chỉ mang tính tham khảo: khối lượng việc mỗi lần khác nhau, squash-merge làm mất trailer, task bị bỏ làm FPA lệch. Muốn chắc thì xác nhận bằng `bin/benchmark.sh`. `/cost-review` đọc bảng này và áp dụng cùng quy tắc.

**Dashboard live (`--serve`).** `bin/dashboard.sh --serve [--port N] [--allow-host NAME[:PORT]]... [project_dir...]` (mặc định cổng 8765) mở server cục bộ và in URL có token ngẫu nhiên mỗi lần chạy: `http://127.0.0.1:<port>/?k=<token>`. Token chỉ truyền qua biến môi trường (không nằm trong argv) và bị che trong access log; script chỉ in URL khi server đã trả lời, không thì thoát mã 1. Mở đúng URL đó; request thiếu/sai token, sai `Host` (chấp nhận thêm tên khai bằng `--allow-host`, xem [dashboard.md](dashboard.md)) hoặc đến qua Tailscale Funnel bị 403, server chỉ nghe `127.0.0.1` và chỉ phục vụ `index.html`/`version.json` trong `~/.claude/logs/dashboard-live/` (thư mục 0700, file 0600). Script tính lại liên tục, nghỉ 5 giây (`DASH_INTERVAL`) giữa hai lượt (một lượt = thời gian dựng + 5 giây; đo được 17 giây với 10 project), chỉ tóm tắt lại transcript đã đổi (cache ở `~/.claude/logs/dashboard-cache`, `stats` ghi hit/miss của lượt vừa rồi; entry không dùng trong lượt vừa rồi bị xoá; lượt tính lỗi thì giữ nguyên `index.html`/`version.json` cũ và báo ra stderr); trang tự cập nhật không reload (chỉ thay khối dữ liệu), giữ tầng và nhân viên đang chọn, các mục `Đã xong` đang mở và vị trí cuộn, hiện "live"/"offline" và giờ dữ liệu; server tắt thì trang giữ số liệu cuối. Cần `python3` (chế độ tĩnh không cần). Dừng: Ctrl+C hoặc đóng terminal (server, vòng lặp và jq đều tắt cùng). Nếu tiến trình bị `kill -9` thì server còn sót giữ cổng: `pkill -f dashboard-server.py` (hoặc `ss -ltnp "sport = :8765"` rồi `kill <pid>`), rồi chạy lại.
