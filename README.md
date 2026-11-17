# Claude AI Workflow

Gói cấu hình global cho Claude Code: lập kế hoạch có kiểm soát (approval gate) và thực thi song song có review độc lập.

- **Hybrid orchestration:** tuần tự giữa các phase, song song trong phase.
- **Dependency-aware:** chỉ chạy song song khi task độc lập và không ghi trùng file.
- **`implementation-plan.md`:** lưu task, dependencies, owner, trạng thái. Chỉ Main Agent được ghi.
- **Review độc lập:** Implementer báo `completed`, Reviewer xác nhận `verified` hoặc `rejected`. Bắt buộc với Core Domain và thay đổi rủi ro cao.
- **Team plan tự phản biện:** khi lập plan, Main và các reviewer tự phản biện nhau theo `skills/planning-team/PROTOCOL.md`, không hỏi user giữa chừng. User chỉ thấy một plan cuối, có mục "Assumptions to confirm" và "Unresolved disagreements". Ngoại lệ: prompt không nêu sản phẩm cần làm thì Main hỏi đúng một câu.
- **Checkpoint C:** trong Execute, gặp sự cố thì dừng lại hỏi user.
- **Model ceiling:** không agent nào dùng model cao hơn Opus.

## Nội dung

```
CLAUDE.md                     # Policy global (planning gate, orchestration)
agents/
  architect-reviewer.md       # opus,   read-only: challenge kiến trúc
  test-strategist.md          # sonnet, read-only: map acceptance → tests
  requirements-critic.md      # sonnet, read-only: đối chiếu plan với yêu cầu
  implementer.md              # sonnet (opus chỉ ở lần thử 2 của task high-risk): làm 1 task
  reviewer.md                 # sonnet (opus cho Core Domain/high-risk), không Edit/Write: verify 1 task
  security-reviewer.md        # opus,   read-only: review bảo mật
  runner.md                   # haiku,  không sửa file: nhiều lệnh lặt vặt hoặc output dài (git check khi Resume, env/data check), trả kết quả gọn cho Main
skills/
  project-init/               # Lập kế hoạch project mới → thực thi theo milestone
  feature-workflow/           # Plan → duyệt → Execute cho tính năng trong project cũ
  architecture-review/        # Phương pháp review kiến trúc (agent đọc khi chạy)
    diagrams.md               #   Quy tắc C4/sequence Mermaid + code map
  test-strategy/              # Phương pháp thiết kế test (agent đọc khi chạy)
  cost-review/                # Phân tích cost report, đề xuất giảm chi phí
  code-map/                   # Quét codebase cũ 1 lần → docs/architecture.md (C4 + code map)
  planning-team/              # Team plan tự phản biện (không có SKILL.md, agent đọc khi chạy)
    PROTOCOL.md               #   protocol team plan dùng chung
hooks/
  log-subagent.sh             # SubagentStop: ghi agents.log (token, chi phí)
  block-sleep-polling.sh      # PreToolUse: chặn poll bằng sleep
  active-plan.sh              # SessionStart: báo cho context mới plan nào đang chạy; ghi phiên bản workflow của session
  git-guard.sh                # PreToolUse: fetch + rebase trước khi tạo nhánh; chặn merge/push vào main, phải qua PR
docs/changes/                 # Báo cáo từng đợt thay đổi: vấn đề, nguyên nhân, cách sửa
bin/
  cost-report.sh              # Báo cáo chi phí của một project (markdown), kèm Outcomes by workflow version
  benchmark.sh                # run/compare: đo workflow trên task cố định (tốn tiền)
bench/tasks/                  # 3 task mẫu (small, medium, bugfix): repo/, prompt.txt, check.sh
tests/                        # test của git-guard, cost-report, benchmark (chạy ./tests/<tên>.sh)
lib/
  pricing.jq                  # Bảng giá và cách tính chi phí (dùng chung)
  report.jq                   # Định dạng report
```

## Cài đặt

Sao lưu cấu hình hiện có trước, vì bước cài sẽ ghi đè `~/.claude/CLAUDE.md` và các skill/agent trùng tên.

```bash
git clone git@github.com:<your-user>/claude-ai-workflow.git ~/claude-ai-workflow
cd ~/claude-ai-workflow

cp ~/.claude/CLAUDE.md ~/.claude/CLAUDE.md.bak 2>/dev/null || true
mkdir -p ~/.claude/agents ~/.claude/skills
cp CLAUDE.md ~/.claude/CLAUDE.md
cp agents/*.md ~/.claude/agents/
cp -r skills/* ~/.claude/skills/
```

Muốn `git pull` là cập nhật ngay, dùng symlink thay cho `cp`:

```bash
ln -sf "$PWD/CLAUDE.md" ~/.claude/CLAUDE.md
for f in agents/*.md; do ln -sf "$PWD/$f" ~/.claude/agents/; done
for d in skills/*/; do ln -sfn "$PWD/${d%/}" ~/.claude/skills/; done
```

Thư mục `skills/planning-team/` cũng cần symlink riêng: chạy lại vòng `for d in skills/*/` ở trên. Cài bằng `cp -r skills/*` thì đã có sẵn. Execute headless cần `claude` nằm trong allowlist của shell nếu bạn dùng lean-ctx (`lean-ctx allow claude`).

Mở phiên Claude Code mới, gõ `/agents` để thấy các agent, và gõ `/` để thấy các skill.

## Sử dụng

Luôn mở Claude Code ở **thư mục gốc của project**. Project phải là **git repo**, vì reviewer dùng `git diff`.

### A. Project mới

```bash
mkdir my-app && cd my-app && git init
claude
```
```
/project-init Tôi muốn xây <sản phẩm, người dùng, mục tiêu>
```

1. Claude hỏi yêu cầu lần lượt từng mảng: mục tiêu, người dùng, ràng buộc, stack.
2. Claude đề xuất kiến trúc. `architect-reviewer`, `test-strategist` và `requirements-critic` (Opus ở profile project) phản biện song song (Round 1). Chỉ khi có bất đồng, blocker hoặc xung đột thì Main mới mở Round 2 qua SendMessage; không có Round 3.
3. Claude viết `plan.md` và **chờ bạn duyệt**. Đến bước này chưa có code. Plan có mục "Assumptions to confirm" và "Unresolved disagreements".
4. Sau khi duyệt, Claude tách milestone đầu thành `docs/plans/implementation-plan.md` để bạn xác nhận.
5. Main mở một session headless Sonnet (`claude -p --model sonnet`) để Execute theo Stage 2 của `feature-workflow`. Mỗi milestone là một session mới.

### Vào một codebase cũ lần đầu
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

### B. Tính năng mới trong project cũ

```bash
cd existing-project && claude
```
```
/feature-workflow Thêm <tính năng>: <hành vi mong muốn, tiêu chí chấp nhận>
```

1. **Explore:** Claude đọc code liên quan. Điểm lạ không hỏi bạn ngay mà ghi vào "Assumptions to confirm".
2. **Plan:** Claude đưa ra thiết kế rồi chia task. Các reviewer phản biện theo 2 vòng như mục A. Cần dependency mới, migration, thay đổi gây break API hoặc việc ngoài yêu cầu cũng vào "Assumptions to confirm" và được nêu lại trong câu trả lời cuối.
3. Claude viết 2 file và **chờ bạn duyệt**:
   - `docs/plans/features/feature-<slug>/feature-plan.md`
   - `docs/plans/features/feature-<slug>/implementation-plan.md`
4. **Execute:** mặc định sau khi duyệt, Main commit plan rồi nhắc bạn `/clear` → `/model sonnet` → `tiếp tục — headless Execute` (chạy trực tiếp, xem mục "Làm tiếp sau khi dừng"). Muốn chạy nền thì Main chạy `claude -p --model sonnet --permission-mode auto --session-id <uuid> --output-format stream-json --verbose "tiếp tục — headless Execute ..." < /dev/null`. Log ở `~/.claude/logs/exec/`. Dòng cuối của session con là `HANDOFF: done|checkpoint|blocked|failed`. Main chuyển checkpoint cho bạn rồi cho session con chạy tiếp bằng `--resume`. Mỗi milestone là một session mới. Nếu không chạy được headless: `/clear`, `/model sonnet`, rồi `tiếp tục — headless Execute`.
   - Các implementer chạy song song theo phase.
   - Task rủi ro cao qua reviewer, thêm security-reviewer khi liên quan bảo mật.
   - Cuối mỗi phase chạy build và toàn bộ test (phase gate).
   - **Checkpoint C:** gặp sự cố thì hỏi bạn.
5. Claude báo cáo kết quả kèm bằng chứng. Nếu cần cập nhật roadmap thì chỉ đề xuất, không tự sửa.

### Vừa làm vừa học
- **Task của bạn (`owner: human`):** khi lập plan, Claude đề xuất 1 task Core Domain nhỏ (≤ ~3 file) để bạn tự làm. Lúc duyệt plan bạn có thể đổi task khác hoặc từ chối. Đến task đó, Claude đưa task packet kèm gợi ý file nên đọc (không đưa lời giải) và chạy tiếp các task độc lập khác. Bạn code xong thì nói "xong T3"; `reviewer` sẽ chấm như với implementer. Bị `rejected` thì bạn làm lại hoặc giao cho `implementer`.
- **Ghi chú học tập:** khi xong feature, Claude viết `docs/plans/features/feature-<slug>/learning.md` (≤ 1 trang): quyết định chính và lý do, khái niệm kèm vị trí trong code, những gì review bắt được, các file nên đọc tiếp.

Việc nhỏ (bug cục bộ, typo, config đơn giản) không cần workflow, cứ yêu cầu bình thường.

### Làm tiếp sau khi dừng

Mở phiên mới (hoặc gõ `/clear`) rồi nói:
```
tiếp tục
```
Hook `active-plan.sh` báo cho Claude plan nào đang ở trạng thái `Approved`/`In Progress`. Trạng thái từng task nằm trong file, nên Claude chạy tiếp từ chỗ dừng theo bước Resume. Có nhiều plan đang chạy thì Claude hỏi bạn chọn plan nào.

**Nên `/clear` ở các mốc này.** Mỗi lượt gọi API gửi lại toàn bộ hội thoại, nên lịch sử lập plan làm mọi lượt sau đắt lên (trong word2vec context từng phình tới ~245k token):
- sau khi duyệt plan (mặc định, chạy trực tiếp): `/clear` → `/model sonnet` → `tiếp tục — headless Execute`. Phiên này tự Execute và hỏi bạn ở checkpoint; bạn thấy mọi bước, không có tầng chuyển tiếp.
- muốn Execute chạy nền (plan dài, bạn dùng chat việc khác): `/clear` → `/model sonnet` → `tiếp tục`. Phiên chat làm session cha, mở session con headless và chuyển checkpoint cho bạn.
- sau khi Execute xong hoặc giữa các milestone: `/clear` trước khi hỏi việc khác.

Quyết định quan trọng phải nằm trong file plan, vì `/clear` xoá lịch sử chat. `CLAUDE.md`, skill, agent và hook vẫn được nạp lại tự động.

### Phân bổ model
| Vai trò | Model |
|---|---|
| Main: lập plan, điều phối phản biện | Opus (mặc định của bạn) |
| Execute plan đã duyệt | Sonnet, session headless do Main mở (`claude -p --model sonnet`) |
| Explore quét code ban đầu | Haiku. Main tự đọc lại file quan trọng trước khi quyết định |
| `runner`: nhiều lệnh lặt vặt hoặc output dài thay Main (git check khi Resume, env/data check) | Haiku |
| `implementer` | Sonnet. Task high-risk bị rejected lần 1 thì lần 2 dùng Opus |
| `reviewer`, `security-reviewer` | Opus cho Core Domain/high-risk |
| `architect-reviewer` | Opus |
| `test-strategist` | Sonnet |
| `requirements-critic` | Sonnet (Opus cho project) |

## Quy tắc chính

### Vòng đời task
`pending → in_progress → completed → verified | rejected`, thêm trạng thái `blocked`. Task bị `rejected` được làm lại tối đa 2 lần, sau đó Claude hỏi bạn.

### Khi nào bắt buộc review độc lập
Task chạm vào một trong các mảng sau: auth/authz, tiền/thanh toán, migration hoặc xoá dữ liệu, public API/event contract, concurrency/transaction, input hoặc dữ liệu nhạy cảm, hoặc module được gắn nhãn Core Domain.

Gắn nhãn Core Domain bằng một dòng trong `CLAUDE.md` của project:
```markdown
Core Domain: src/billing, src/auth
```

### Quy tắc song song
- Mỗi task khai báo `files:`. Hai task chỉ chạy song song khi danh sách file không trùng nhau.
- Lockfile, manifest, migration, registry và config chung luôn chạy tuần tự.
- Implementer cần sửa file ngoài `files:` thì task chuyển sang `blocked` và Claude hỏi bạn.

### Mẫu task trong `implementation-plan.md`
```markdown
### T3 — Add refund endpoint
- owner: implementer | human · status: pending
- depends_on: [T1, T2]
- files: [src/billing/refund.ts, tests/billing/refund.test.ts]
- risk: high (money) → review: reviewer
- model: sonnet (opus only on attempt 2 of a high-risk task)
- acceptance: <tiêu chí kiểm chứng được>
- verify: `npm test -- billing/refund`
- attempts: 0/2
- evidence: —
```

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

## Báo cáo chi phí và tối ưu

**1. Tạo report** khi xong project hoặc feature. Script không gọi API nên không tốn token:
```bash
~/claude-ai-workflow/bin/cost-report.sh ~/path/to/project > ~/path/to/project/docs/cost-report.md
```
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

Bảng giá dùng chung nằm ở `lib/pricing.jq` (cả hook lẫn report đều đọc file này). Khi giá thay đổi thì sửa ở đó.

**3. Kết quả theo phiên bản workflow (mục Outcomes by workflow version).** Report đọc `git log --all --no-merges` của project, nối commit task (trailer `Task:`) với session qua trailer `Session:`, rồi in N, L, C, Cn, FPA, R, M, E, T cho từng phiên bản và một dòng verdict. Verdict chỉ mang tính tham khảo: khối lượng việc mỗi lần khác nhau, squash-merge làm mất trailer, task bị bỏ làm FPA lệch. Muốn chắc thì xác nhận bằng `bin/benchmark.sh`. `/cost-review` đọc bảng này và áp dụng cùng quy tắc.

## Theo dõi chi phí

- **Mỗi feature (miễn phí):** `bin/cost-report.sh . > docs/cost-report-<ngày>.md`, rồi `/cost-review`. Verdict trong report chỉ mang tính tham khảo.
- **Mỗi thay đổi workflow (tốn tiền):** checkout từng phiên bản, chạy `bin/benchmark.sh run` cho từng bản, rồi `bin/benchmark.sh compare <A> <B>` (`A`, `B` là cột `wf` trong `bench.tsv`). Mỗi task·rep tốn khoảng $0.7–5.
- Artifact từng lần chạy (thư mục làm việc, JSON của session con) nằm ở `~/.claude/logs/bench/`, kết quả ở `~/.claude/logs/bench.tsv`.
- Trong lúc benchmark không dùng phiên Claude nào khác: file workflow đổi giữa chừng thì script dừng.

## Chặn polling bằng sleep

Subagent và lệnh chạy nền sẽ tự báo khi xong, nên agent **không được** poll bằng `sleep`. Quy tắc này được ghi trong `CLAUDE.md`, `feature-workflow`, `implementer` và `reviewer`, và còn được chặn cứng bằng hook `hooks/block-sleep-polling.sh` (`PreToolUse`, matcher `Bash`).

| Lệnh | Kết quả |
|---|---|
| `sleep 540; echo tick`, `sleep 300`, `sleep 5m` | Bị chặn: lệnh chỉ có sleep, dài hơn 30s |
| `sleep 10`, `sleep 2 && curl ...` | Cho chạy |
| `timeout 120 bash -c 'until curl -sf ...; do sleep 2; done'` | Cho chạy: chờ việc bên ngoài, có điều kiện dừng và timeout |

Cài: thêm vào mục `PreToolUse` trong `~/.claude/settings.json`:
```json
{ "matcher": "Bash", "hooks": [ { "type": "command", "command": "~/claude-ai-workflow/hooks/block-sleep-polling.sh", "timeout": 5 } ] }
```

## Git: fetch + rebase trước khi tạo nhánh, chỉ merge qua PR

Hook `hooks/git-guard.sh` (`PreToolUse`, matcher `Bash`):

| Lệnh | Kết quả |
|---|---|
| `git checkout -b x`, `git switch -c x` | Chạy `git fetch` rồi `git rebase --autostash @{u}` nhánh hiện tại trước. Rebase lỗi → `rebase --abort` và chặn lệnh. Không có remote/upstream → bỏ qua bước đó |
| `git merge ...` khi đang ở `main`/`master`, `gh pr merge` | Bị chặn: nhắc `git push -u origin <branch> && gh pr create`, bạn tự merge PR |
| `git push` lên `main`/`master` (`origin main`, `HEAD:main`, `git push` hoặc `git push origin HEAD` khi đang ở main) | Bị chặn |
| `git push -u origin feat`, `git merge` trên nhánh feature, `git merge --abort` | Cho chạy |

Cài: thêm vào mục `PreToolUse` trong `~/.claude/settings.json`:
```json
{ "matcher": "Bash", "hooks": [ { "type": "command", "command": "~/claude-ai-workflow/hooks/git-guard.sh", "timeout": 60 } ] }
```

## Commit, push và PR

Trong Execute, session con commit từng task sau khi `verified` (Conventional Commits, chỉ stage file của task + `implementation-plan.md`, trailer `Task`, `Attempts`, `Review`, `Plan`, `Session`) và push nhánh sau mỗi phase gate, không hỏi. Cuối cùng session con kết thúc bằng `HANDOFF: done` và câu hỏi "Open a PR?"; bạn đồng ý thì nó chạy `gh pr create`. Không agent nào merge hay push vào `main`. Subagent không bao giờ commit/push. `git-guard.sh` chặn `git add -A|--all|-u|.` và `git commit -a`.

## Rút kinh nghiệm (lessons)

Khi xong feature hoặc milestone, Main ghi nguyên nhân gốc của mỗi lần bị rejected, mỗi lần bạn sửa Claude hoặc mỗi lần dừng ở Checkpoint C vào sổ chung `~/.claude/lessons.md` (nằm ngoài repo vì có chi tiết project):
```
2026-11-14 | word2vec | sleep-polling | implementer poll bằng sleep 540 | → hook block-sleep-polling
```
| Mức | Khi nào | Ghi vào | Ai duyệt |
|---|---|---|---|
| 0 | Xảy ra 1 lần | `learning.md` | — |
| 1 | Cùng `key` ≥ 2 lần trong 1 project | `## Known pitfalls` trong `CLAUDE.md` của project (tối đa ~10 dòng). Main đưa vào task packet | Claude ghi, báo bạn |
| 2 | Cùng `key` ở ≥ 2 project, hoặc lỗi do chính workflow | Đề xuất diff vào repo này | Bạn |
| 3 | Kiểm tra được bằng máy | Hook/test/lint thay cho rule chữ, rồi xoá rule chữ | Bạn |

## Sandbox

Lệnh Bash của mọi agent (Main, implementer, reviewer) chạy chung một sandbox (bubblewrap trên Linux): chỉ ghi được trong project, mạng chỉ mở cho các domain được cho phép. Bật ở `<project>/.claude/settings.json`; `project-init` đề xuất file này theo stack:
```json
{
  "sandbox": {
    "enabled": true,
    "autoAllowBashIfSandboxed": true,
    "network": { "allowedDomains": ["huggingface.co", "*.huggingface.co", "pypi.org", "files.pythonhosted.org"] },
    "filesystem": { "denyRead": ["~/.aws", "~/.config/gh"] }
  }
}
```
**Yêu cầu trên Linux (đã gặp trên Ubuntu 24.04).** Thiếu một trong hai thứ sau thì Claude Code chỉ in `⚠ Sandbox disabled` rồi chạy **không có sandbox**:
1. `sudo apt install -y bubblewrap socat`
2. AppArmor cho phép `bwrap` tạo user namespace (khi `kernel.apparmor_restrict_unprivileged_userns = 1`):
   ```bash
   printf 'abi <abi/4.0>,\ninclude <tunables/global>\nprofile bwrap /usr/bin/bwrap flags=(unconfined) {\n  userns,\n  include if exists <local/bwrap>\n}\n' | sudo tee /etc/apparmor.d/bwrap
   sudo apparmor_parser -r /etc/apparmor.d/bwrap
   ```

Kiểm tra: khởi động `claude` trong project, không còn cảnh báo trên; một domain ngoài danh sách bị chặn (`deny network-outbound`) và ghi file ngoài project báo `Read-only file system`.

Khi đã chạy ổn trên vài project thì chuyển phần chung (`enabled`, domain dùng chung, `denyRead`) lên `~/.claude/settings.json`, project chỉ giữ domain riêng. `git push` qua SSH và GPU có thể bị chặn; khi đó Claude xin chạy ngoài sandbox.

## Hook khởi động session

`hooks/active-plan.sh` (`SessionStart`) tìm `docs/plans/**/*implementation-plan.md` có `Status: Approved` hoặc `In Progress` và chèn 1 dòng vào context. Không có plan nào đang chạy thì hook không làm gì. Cài: thêm vào mục `SessionStart` trong `~/.claude/settings.json`:
```json
{ "hooks": [ { "type": "command", "command": "~/claude-ai-workflow/hooks/active-plan.sh", "timeout": 5 } ] }
```

## Diagram và code map

Diagram vừa để giải thích thiết kế, vừa là **bản đồ code** để agent chọn file cần đọc thay vì quét cả repo:
- `project-init` vẽ `C4Context` + `C4Container` (Mermaid) vào `plan.md`, kèm bảng **code map**: `Element | Path(s) | Entry point / tests`.
- Codebase cũ chưa có bản đồ: chạy `/code-map` một lần để tạo `docs/architecture.md`. Thứ tự agent tìm bản đồ: `docs/architecture.md` → `plan.md` → `feature-plan.md`.
- `feature-workflow` đọc code map trước, chỉ gửi `Explore` cho phần bản đồ chưa có. Luồng đi qua ≥ 3 thành phần hoặc có async/transaction thì vẽ `sequenceDiagram` trong `feature-plan.md`.
- Task packet của implementer kèm các dòng code map liên quan, nên implementer không phải tự tìm file.
- Task nào thêm/xoá/đổi tên container hoặc quan hệ thì phải cập nhật diagram + code map; `architect-reviewer` coi bản đồ sai với code là một finding.

Quy tắc vẽ: `skills/architecture-review/diagrams.md` (rút gọn từ softaworks/agent-toolkit `c4-architecture`, MIT). Chỉ đọc khi vẽ hoặc review, không có skill thường trực.

## Lưu ý

- `implementer` dùng nvim diff tools (`nvim_edit_with_diff`, `nvim_write_with_diff`) khi phiên có MCP server cung cấp chúng; nếu không có thì dùng Edit/Write.
- `reviewer` có Bash để chạy test. Việc cấm sửa file chỉ nằm trong prompt, chưa có hook nào chặn.
- Subagent không tự spawn subagent, nên mọi điều phối đều do Main Agent làm.
