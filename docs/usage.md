# Sử dụng

Luôn mở Claude Code ở **thư mục gốc của project**. Project phải là **git repo**, vì reviewer dùng `git diff`.

## A. Project mới

```bash
mkdir my-app && cd my-app && git init
claude
```
```
/project-init Tôi muốn xây <sản phẩm, người dùng, mục tiêu>
```

1. Claude hỏi yêu cầu lần lượt từng mảng: mục tiêu, người dùng, ràng buộc, stack.
2. Claude đề xuất kiến trúc, tự chạy `/cost-estimate` (project estimate) để điền `Resource budget`. Mỗi lựa chọn có ≥ 2 phương án được so sánh theo Options format (PROTOCOL §10: bảng ưu/nhược/chi phí/rủi ro, khuyến nghị, vì sao thắng phương án kế, khi nào đổi). `architect-reviewer`, `test-strategist` và `requirements-critic` (Opus ở profile project) phản biện song song (Round 1). Chỉ khi có bất đồng, blocker hoặc xung đột thì Main mới mở Round 2 qua SendMessage; không có Round 3.
3. Claude viết `plan.md` và **chờ bạn duyệt**. Đến bước này chưa có code. Plan có mục "Assumptions to confirm" và "Unresolved disagreements".
4. Sau khi duyệt, Claude tách milestone đầu thành `docs/plans/implementation-plan.md` để bạn xác nhận.
5. Main mở một session headless Sonnet (`claude -p --model sonnet`) để Execute theo Stage 2 của `feature-workflow`. Mỗi milestone là một session mới.

## Vào một codebase cũ lần đầu
```bash
cd old-repo && claude
```
```
/code-map
```
1. Claude đọc README, manifest, config và cây thư mục 2 cấp (rẻ, chưa đọc source).
2. `Explore` (Haiku) quét ở mức Container: thứ gì chạy/deploy được, entry point, test, hệ thống bên ngoài, lệnh build/test. Mỗi dòng phải có file làm bằng chứng.
3. Claude tự mở lại các entry point để kiểm tra; dòng nào không xác nhận được thì ghi là Assumption.
4. Claude cho bạn xem diagram, code map và danh sách assumption. Bạn sửa/duyệt rồi Claude mới ghi `docs/architecture.md`. Nên commit file này.

Sau đó dùng `/feature-workflow` như mục B. Mọi agent đọc bản đồ này trước khi tìm file, và `feature-workflow` cập nhật nó khi thêm/đổi thành phần.

## B. Tính năng mới trong project cũ

```bash
cd existing-project && claude
```
```
/feature-workflow Thêm <tính năng>: <hành vi mong muốn, tiêu chí chấp nhận>
```

1. **Explore:** Claude đọc code liên quan. Điểm lạ không hỏi bạn ngay mà ghi vào "Assumptions to confirm".
   - **Prototype (tuỳ chọn):** chỉ chạy khi feature có UI/kết quả hiển thị cho người dùng, hoặc yêu cầu hiểu được theo ≥ 2 cách về UX; nếu không, plan ghi `Prototype: skipped (<lý do>)`. Main gọi `prototyper` (Sonnet, không có Bash) tạo một file tự chứa `docs/plans/features/feature-<slug>/prototype.html`. Bạn xem và góp ý (đây là câu hỏi được phép giữa lúc lập plan), tối đa 3 vòng; Main không tự sửa prototype. Khi chốt, tiêu chí chấp nhận ghi `matches prototype.html: <section>`.
2. **Plan:** Claude đưa ra thiết kế (Options format như mục A; feature thêm Docker/GPU/deps/dịch vụ trả phí thì tự chạy `/cost-estimate` budget) rồi chia task. `requirements-critic` báo `missing-tradeoff` khi quyết định thiếu so sánh. Các reviewer phản biện theo 2 vòng như mục A. Cần dependency mới, migration, thay đổi gây break API hoặc việc ngoài yêu cầu cũng vào "Assumptions to confirm" và được nêu lại trong câu trả lời cuối.

   Ai review ở từng giai đoạn (team matrix):

   | Giai đoạn | Luôn chạy | Khi có trigger |
   |---|---|---|
   | Prototype | chỉ góp ý của bạn, không reviewer | — |
   | Planning | Explore (Haiku) + `requirements-critic` | `architect-reviewer`, `test-strategist`, `security-reviewer` (mở port/HTTP, chạy lệnh từ input không tin cậy, input qua ranh giới tin cậy, secret/auth, lộ dữ liệu như log/transcript) |
   | Execute | như cũ: theo Risk của task | `reviewer`, `security-reviewer` |
   | Amendment (đổi plan ở Checkpoint C) | `requirements-critic` trên task bị sửa, trước khi hỏi bạn | `security-reviewer`; không bao giờ chạy cả team |

   Finding bảo mật ≥ medium được chấp nhận ghi là `S<n>` trong acceptance của task. Mỗi task UI chỉ làm một view/component.
3. Claude viết 2 file và **chờ bạn duyệt**:
   - `docs/plans/features/feature-<slug>/feature-plan.md`
   - `docs/plans/features/feature-<slug>/implementation-plan.md`
4. **Execute:** mặc định sau khi duyệt, Main commit plan rồi nhắc bạn `/clear` → `/model sonnet` → `tiếp tục — headless Execute` (chạy trực tiếp, xem mục "Làm tiếp sau khi dừng"). Muốn chạy nền thì Main chạy `claude -p --model sonnet --permission-mode auto --session-id <uuid> --output-format stream-json --verbose "tiếp tục — headless Execute ..." < /dev/null`. Log ở `~/.claude/logs/exec/`. Dòng cuối của session con là `HANDOFF: done|checkpoint|blocked|failed`. Main chuyển checkpoint cho bạn rồi cho session con chạy tiếp bằng `--resume`. Mỗi milestone là một session mới. Nếu không chạy được headless: `/clear`, `/model sonnet`, rồi `tiếp tục — headless Execute`.
   - Các implementer chạy song song theo phase.
   - Task rủi ro cao qua reviewer, thêm security-reviewer khi liên quan bảo mật.
   - Task bị reject 2 lần thì Main chạy triage: chỉ finding `plan-change` hỏi bạn, còn lại tự xử lý; lần 3 implementer vẫn chạy Sonnet.
   - Cuối mỗi phase chạy build và toàn bộ test (phase gate).
   - **Checkpoint C:** gặp sự cố thì hỏi bạn.
5. Claude báo cáo kết quả kèm bằng chứng. Khi Finish, Main tự cập nhật roadmap trong `plan.md` (tick bước đã xong, thêm follow-up, chỉnh bước sau) và liệt kê mọi thay đổi trong báo cáo; bạn xem lại trong diff của PR. Sau `gh pr create`, Main theo dõi CI và tự sửa lỗi CI/conflict (tối đa 2 lần, rồi hỏi bạn); không bao giờ merge.

## Vừa làm vừa học
- **Task của bạn (`owner: human`):** khi lập plan, Claude đề xuất 1 task Core Domain nhỏ (≤ ~3 file) để bạn tự làm. Lúc duyệt plan bạn có thể đổi task khác hoặc từ chối. Đến task đó, Claude đưa task packet kèm gợi ý file nên đọc (không đưa lời giải) và chạy tiếp các task độc lập khác. Bạn code xong thì nói "xong T3"; `reviewer` sẽ chấm như với implementer. Bị `rejected` thì bạn làm lại hoặc giao cho `implementer`.
- **Ghi chú học tập:** khi xong feature, Claude viết `docs/plans/features/feature-<slug>/learning.md` (≤ 1 trang): quyết định chính và lý do, khái niệm kèm vị trí trong code, những gì review bắt được, các file nên đọc tiếp.

Việc nhỏ (bug cục bộ, typo, config đơn giản) không cần workflow, cứ yêu cầu bình thường.

## Làm tiếp sau khi dừng

Mở phiên mới (hoặc gõ `/clear`) rồi nói:
```
tiếp tục
```
Hook `active-plan.sh` báo cho Claude plan nào đang ở trạng thái `Approved`/`In Progress`; hook chỉ đọc dòng `Status:` đầu tiên (header) của mỗi implementation-plan, nên plan đã Done có trích "Status: Approved" trong nội dung sẽ không bị báo. Trạng thái từng task nằm trong file, nên Claude chạy tiếp từ chỗ dừng theo bước Resume. Có nhiều plan đang chạy thì Claude hỏi bạn chọn plan nào.

**Nên `/clear` ở các mốc này.** Mỗi lượt gọi API gửi lại toàn bộ hội thoại, nên lịch sử lập plan làm mọi lượt sau đắt lên (trong word2vec context từng phình tới ~245k token):
- sau khi duyệt plan (mặc định, chạy trực tiếp): `/clear` → `/model sonnet` → `tiếp tục — headless Execute`. Phiên này tự Execute và hỏi bạn ở checkpoint; bạn thấy mọi bước, không có tầng chuyển tiếp.
- muốn Execute chạy nền (plan dài, bạn dùng chat việc khác): `/clear` → `/model sonnet` → `tiếp tục`. Phiên chat làm session cha, mở session con headless và chuyển checkpoint cho bạn.
- sau khi Execute xong hoặc giữa các milestone: `/clear` trước khi hỏi việc khác.

Quyết định quan trọng phải nằm trong file plan, vì `/clear` xoá lịch sử chat. `CLAUDE.md`, skill, agent và hook vẫn được nạp lại tự động.

## Quy mô và giai đoạn (Profile)

Project nhỏ không cần đủ bộ phản biện như project chạm tiền thật. Profile cho Claude biết project của bạn thuộc loại nào để thêm hoặc bớt review cho hợp. Luật chi tiết nằm ở `skills/planning-team/PROTOCOL.md` §2a (PROTOCOL §2a).

Khai báo một dòng:
```
Profile: criticality=<C|D|E|L> stage=<explore|mvp|production|maintenance> [team=<n>]
```
- **criticality** = thiệt hại khi hỏng.
- **team** = số người làm, lấy từ git trong 90 ngày gần nhất (tuỳ chọn).
- **stage** = code đã ổn định đến đâu.

| criticality | Ý nghĩa | Ví dụ |
|---|---|---|
| C | chỉ phiền, không mất gì | script cá nhân đổi tên file ảnh |
| D | mất ít tiền hoặc dữ liệu khôi phục được | tool nội bộ của team xem báo cáo |
| E | mất tiền thật, dữ liệu không khôi phục, rủi ro pháp lý | web bán hàng có thanh toán |
| L | ảnh hưởng an toàn, sức khoẻ | phần mềm điều khiển thiết bị y tế |

| stage | Ý nghĩa | Ví dụ |
|---|---|---|
| explore | thử nghiệm, có thể bỏ code | spike thử một API mới |
| mvp | đang mở rộng, cấu trúc còn đổi nhiều | app mới ra bản đầu cho vài user |
| production | ổn định, đang dùng thường xuyên | hệ thống đã deploy cho khách |
| maintenance | như production, chỉ sửa lỗi và nâng cấp nhỏ | tool nội bộ chạy nhiều năm |

Quy mô (small/medium/large) lấy theo cái cao hơn của criticality và team: C hoặc 1 người = small; D hoặc 2–6 người = medium; E, L, hoặc trên 6 người = large.

Bạn sẽ thấy:
- small: `architect-reviewer` và `test-strategist` chỉ chạy khi có trigger; `/code-map` không được gợi ý. large: hai agent này luôn chạy, thêm review cho thay đổi dữ liệu người dùng hoặc contract bên ngoài, và gate yêu cầu `/code-map` trước.
- explore: bỏ `architect-reviewer`, chỉ 1 vòng (vòng 2 chỉ khi có blocker bảo mật), phần NFR chỉ cần hành vi khi lỗi. production: bắt buộc đủ NFR (rollback, tương thích ngược, observability, migrate dữ liệu cũ).
- Không bao giờ nới: cổng duyệt plan, `requirements-critic`, `security-reviewer`, `verify` cho từng task, review độc lập cho task high-risk.

Ví dụ:
```
Profile: criticality=C stage=explore team=1        # script cá nhân
Profile: criticality=D stage=mvp team=4            # tool nội bộ của team
Profile: criticality=E stage=production team=8     # sản phẩm xử lý thanh toán
```

- Không khai báo gì: Claude suy ra D/mvp và chỉ áp các kiểm tra chặt hơn; không bao giờ tự suy ra C hay explore.
- Có người thứ hai commit: số người từ git tăng quy mô, kể cả khi bạn khai `team=` thấp hơn. Một người dùng nhiều tên/email thì thêm `.mailmap` để git đếm là một.
- Khai báo ở `plan.md` ngay dưới tiêu đề, nếu không có thì ở `docs/architecture.md`.
- Chỉ Profile đã được duyệt (bạn nêu trong yêu cầu hoặc duyệt ở gate) mới được nới; Profile suy ra không nới gì.
- Nâng lên production = một plan hardening qua `/feature-workflow` (rollback, observability, regression test), task cuối sửa dòng Profile.
- Commit mang trailer `Profile: <criticality>/<stage>/team=<n> (declared|inferred)`.

## Phân bổ model
| Vai trò | Model |
|---|---|
| Main: lập plan, điều phối phản biện | Opus (mặc định của bạn) |
| Execute plan đã duyệt | Sonnet, session headless do Main mở (`claude -p --model sonnet`) |
| Explore quét code ban đầu | Haiku. Main tự đọc lại file quan trọng trước khi quyết định |
| `runner`: nhiều lệnh lặt vặt hoặc output dài thay Main (git check khi Resume, env/data check) | Haiku |
| `implementer` | Sonnet ở mọi lần thử (kể cả lần 3 và docs sync ở Finish); `tests/model-policy.sh` giữ quy tắc này |
| `reviewer`, `security-reviewer` | Opus cho Core Domain/high-risk |
| `architect-reviewer` | Opus |
| `test-strategist` | Sonnet |
| `prototyper`: tạo `prototype.html` ở bước Prototype | Sonnet |
| `requirements-critic` | Sonnet (Opus cho project) |

## Diagram và code map

Diagram vừa để giải thích thiết kế, vừa là **bản đồ code** để agent chọn file cần đọc thay vì quét cả repo:
- `project-init` vẽ `C4Context` + `C4Container` (Mermaid) vào `docs/architecture.md`, kèm bảng **code map**: `Element | Path(s) | Entry point / tests`.
- Codebase cũ chưa có bản đồ: chạy `/code-map` một lần để tạo `docs/architecture.md`. Thứ tự agent tìm bản đồ: `docs/architecture.md` → `plan.md` → `feature-plan.md`.
- `feature-workflow` đọc code map trước, chỉ gửi `Explore` cho phần bản đồ chưa có. Luồng đi qua ≥ 3 thành phần hoặc có async/transaction thì vẽ `sequenceDiagram` trong `feature-plan.md`.
- Task packet của implementer kèm các dòng code map liên quan, nên implementer không phải tự tìm file.
- Task nào thêm/xoá/đổi tên container hoặc quan hệ thì phải cập nhật diagram + code map; `architect-reviewer` coi bản đồ sai với code là một finding.

Sơ đồ nằm ở ba chỗ, theo vòng đời:
- `docs/architecture.md`: sự thật lâu dài của project (C4, code map, `## Data model`, `## Lifecycles`).
- `feature-plan.md`: chỉ phần delta mà feature thay đổi.
- `implementation-plan.md` → `## Task graph`: thứ tự và song song của các task.

Năm loại sơ đồ (ngưỡng khi nào vẽ: xem [diagrams.md](../skills/architecture-review/diagrams.md)):
- C4: hệ thống, các container và quan hệ giữa chúng.
- Sequence: một luồng chạy qua các thành phần.
- `erDiagram`: entity được lưu và quan hệ giữa chúng.
- State (`stateDiagram-v2`): vòng đời trạng thái của một entity.
- Task graph (`flowchart`): task theo phase và `depends_on`.

### E2E trình duyệt với Playwright
Chỉ áp dụng cho project có web UI.
- E2E chạy bằng `./tests/e2e.sh` (chạy test rồi tắt stack). Để agent xem trang tương tác cần lệnh khởi động app riêng, ví dụ `./tests/e2e.sh serve`.
- Agent xem trang bằng `npx --no-install playwright cli`, dùng `@playwright/test` ≥ 1.59 có sẵn trong project (không cài global).
- Các thư mục output phải nằm trong `.gitignore`: `test-results/`, `playwright-report/`, `.playwright-cli/`.

Quy tắc vẽ: `skills/architecture-review/diagrams.md` (rút gọn từ softaworks/agent-toolkit `c4-architecture`, MIT). Chỉ đọc khi vẽ hoặc review, không có skill thường trực.

Xem agent đang chạy dưới dạng văn phòng 3D: [docs/dashboard.md](dashboard.md).
