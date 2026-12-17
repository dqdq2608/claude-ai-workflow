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
.gitleaks.toml                # Config gitleaks của repo: kế thừa hooks/gitleaks.toml, chỉ bỏ qua lib/vendor/ (false positive ở shader uniform của three.js)
agents/
  architect-reviewer.md       # opus,   read-only: challenge kiến trúc
  test-strategist.md          # sonnet, read-only: map acceptance → tests
  requirements-critic.md      # sonnet, read-only: đối chiếu plan với yêu cầu
  implementer.md              # sonnet (mọi lần thử): làm 1 task
  reviewer.md                 # sonnet (opus cho Core Domain/high-risk), không Edit/Write: verify 1 task
  security-reviewer.md        # opus,   read-only: review bảo mật
  prototyper.md               # sonnet, chỉ ghi prototype.html: dựng prototype ở planning
  runner.md                   # haiku,  không sửa file: nhiều lệnh lặt vặt hoặc output dài (git check khi Resume, env/data check), trả kết quả gọn cho Main
skills/
  project-init/               # Lập kế hoạch project mới → thực thi theo milestone
  feature-workflow/           # Plan → duyệt → Execute cho tính năng trong project cũ
  architecture-review/        # Phương pháp review kiến trúc (agent đọc khi chạy)
    diagrams.md               #   Quy tắc Mermaid: C4, sequence, ER, state, task graph + code map
  test-strategy/              # Phương pháp thiết kế test (agent đọc khi chạy)
  cost-review/                # Phân tích cost report, đề xuất giảm chi phí
  code-map/                   # Quét codebase cũ 1 lần → docs/architecture.md (C4 + code map, data model, lifecycles)
  cost-estimate/              # Ước tính Resource budget (disk/RAM/GPU/tiền) trước khi duyệt plan
  planning-team/              # Team plan tự phản biện (không có SKILL.md, agent đọc khi chạy)
    PROTOCOL.md               #   protocol team plan dùng chung
hooks/
  log-subagent.sh             # SubagentStop: ghi agents.log (token, chi phí)
  block-sleep-polling.sh      # PreToolUse: chặn poll bằng sleep
  active-plan.sh              # SessionStart: báo cho context mới plan nào đang chạy; ghi phiên bản workflow của session; kiểm tra giá model nền mỗi tuần
  git-guard.sh                # PreToolUse: fetch + rebase trước khi tạo nhánh; chặn `gh pr create` khi nhánh sau main; chặn merge/push vào main, phải qua PR; quét secret bằng gitleaks trước commit/push
  gitleaks.toml               # rule gitleaks bổ sung: mật khẩu DB, URL có user:pass, file .env
  resource-guard.sh           # PreToolUse: chặn lệnh nặng khi thiếu disk
  stack-change-detect.sh      # PreToolUse: chặn đổi manifest/dependency ngoài plan
  resource-ledger.sh          # PostToolUse: ghi image/volume/compose đã tạo
docs/                         # usage, rules, hooks-sandbox, cost, cost-model (hướng dẫn chi tiết)
docs/changes/                 # Báo cáo từng đợt thay đổi: vấn đề, nguyên nhân, cách sửa
bin/
  cost-report.sh              # Báo cáo chi phí của một project (markdown, --json), kèm Outcomes by workflow version
  dashboard.sh                # Trang "văn phòng agent" HTML 1 file nhiều project: cảnh 3D (three.js), mỗi project một tầng 2×2 phòng có góc nghỉ, avatar đi lại, phong bì tin nhắn; nhân viên theo phòng (Quản lý, Planning, Implement, Review), panel $/token/kết quả; mặc định chỉ hiện tầng đang hoạt động, lọc theo session, giao diện điện thoại; --serve [--port N] chạy live cục bộ, thêm log, --allow-host để truy cập qua `tailscale serve`
  update-prices.sh            # --check/--apply: so và cập nhật lib/prices.json theo trang giá chính thức
  benchmark.sh                # run/compare: đo workflow trên task cố định (tốn tiền)
  machine-profile.sh          # Disk/RAM/GPU còn trống (Gate 0); --procs để chẩn đoán tiến trình
  task-stats.sh               # Dựng tasks.tsv: token và $ theo task
  resource-cleanup.sh         # Dọn tài nguyên theo ledger (dry-run mặc định, chỉ user chạy)
  pr-status.sh                # watch/list trạng thái CI và conflict của PR
  docs-check.sh               # Cổng kiểm tra cấu trúc docs ở Finish của milestone
  link-skills.sh              # Link skills/* vào ~/.claude/skills; tự chạy ở SessionStart (active-plan.sh)
bench/tasks/                  # 3 task mẫu (small, medium, bugfix): repo/, prompt.txt, check.sh
tests/                        # test của script/hook (chạy ./tests/<tên>.sh), gồm model-policy.sh (implementer luôn sonnet), planning-policy.sh (bước Prototype, team matrix, câu chữ cũ đã bỏ), scale-stage-policy.sh (Profile quy mô/giai đoạn); tests/golden/ là report mẫu
lib/
  prices.json                 # Bảng giá theo model và ngày `since` (chỉ thêm dòng)
  pricing.jq                  # Tra giá price_at(model; ts) và cách tính chi phí (dùng chung)
  report.jq                   # Định dạng report
  dashboard.jq                # Dựng trang văn phòng: khối dữ liệu JSON (đã che secret) + cảnh 3D, danh sách và panel dựng bằng JS (không có WebGL thì chỉ còn danh sách/panel); log chỉ khi --serve
  vendor/                     # three.js r149 nguyên bản (three.min.js, three.LICENSE), kiểm bằng `sha256sum -c lib/vendor/SHA256SUMS`; dashboard nhúng inline 1 lần
  dashboard-server.py         # Server cục bộ của dashboard --serve (token + kiểm tra Host)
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

Khi đã đăng ký hook `active-plan.sh` (SessionStart), mỗi session tự chạy `bin/link-skills.sh`: skill mới trong repo được link vào `~/.claude/skills/`, link tới skill đã xoá được dọn, thư mục/link trùng tên của bạn thì không bị đè (Claude báo và hỏi). Execute headless cần `claude` nằm trong allowlist của shell nếu bạn dùng lean-ctx (`lean-ctx allow claude`).

Mở phiên Claude Code mới, gõ `/agents` để thấy các agent, và gõ `/` để thấy các skill.

Cài các hook (log chi phí, chặn sleep, git-guard, khởi động session): xem [docs/hooks-sandbox.md](docs/hooks-sandbox.md) và [docs/cost.md](docs/cost.md).

## Bắt đầu nhanh

| Việc | Lệnh |
|---|---|
| Project mới | `/project-init Tôi muốn xây <sản phẩm, người dùng, mục tiêu>` |
| Vào codebase cũ lần đầu | `/code-map` |
| Tính năng mới trong project cũ | `/feature-workflow Thêm <tính năng>: <hành vi, tiêu chí chấp nhận>` |
| Làm tiếp plan đang dở | `tiếp tục` |
| Kiểm tra máy trước khi bắt đầu | `bin/machine-profile.sh` |
| Ước tính tài nguyên cho plan | `/cost-estimate` |
| Xem chi phí sau mỗi milestone/feature | Finish tự ghi `docs/<slug>-cost-report-<ngày>.md`, rồi `/cost-review <file>` |
| Xem chi phí cả project | `/cost-review <project_dir>` (so các milestone, tự tạo report thiếu) |

Việc nhỏ (bug cục bộ, typo, config đơn giản) không cần workflow, cứ yêu cầu bình thường.

## Tài liệu

| File | Nội dung |
|---|---|
| [docs/usage.md](docs/usage.md) | Cách dùng từng luồng (project mới, codebase cũ, feature), vừa làm vừa học, làm tiếp sau khi dừng, `/clear`, phân bổ model, diagram và code map, quy mô và giai đoạn (Profile) |
| [docs/rules.md](docs/rules.md) | Quy tắc thực thi: vòng đời task, review độc lập, song song, mẫu task, commit/push/PR, lessons, lưu ý |
| [docs/hooks-sandbox.md](docs/hooks-sandbox.md) | Các hook bảo vệ (sleep, git-guard, khởi động session) và sandbox, kèm cách cài |
| [docs/cost.md](docs/cost.md) | Log agent, cost report, `/cost-review`, benchmark |
| [docs/dashboard.md](docs/dashboard.md) | Dashboard "văn phòng agent": chạy tĩnh/`--serve`, đọc màn hình, xử lý sự cố, riêng tư |
| [docs/cost-model.md](docs/cost-model.md) | Mô hình chi phí tài nguyên: Gate 0–4, Change impact, công thức, hạn chế |
| [docs/changes/](docs/changes/) | Báo cáo từng đợt thay đổi workflow |
