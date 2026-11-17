# Planning Team — Implementation Plan
Plan: ./feature-plan.md · Status: Done

Branch: `git fetch` rồi tạo nhánh `planning-team` từ `origin/main`. Lưu ý: `~/.claude/CLAUDE.md` và skills là symlink → thay đổi có hiệu lực ngay trên nhánh đang checkout.

## Phase 1
### T1 — `agents/requirements-critic.md`
- owner: implementer (user từ chối learning task, 2026-11-17) · status: verified
- depends_on: []
- files: [agents/requirements-critic.md]
- risk: low → review: self
- model: sonnet
- acceptance: frontmatter `name: requirements-critic`, `tools: Read, Grep, Glob`, `model: sonnet`; read-only; input = request nguyên văn + plan path; return ≤ 30 dòng: Verdict `agree | agree-with-changes | disagree` + findings blocker/major/minor loại thừa/thiếu/hiểu sai/giả định rủi ro, mỗi finding trích dòng request; vòng 2 trả `keep | concede` + 1 dòng
- verify: `f=agents/requirements-critic.md; grep -qx 'name: requirements-critic' $f && grep -qx 'tools: Read, Grep, Glob' $f && grep -qx 'model: sonnet' $f && grep -q 'agree-with-changes' $f && grep -q 'concede' $f && echo OK`
- attempts: 1/2
- evidence: verify → `OK` (implementer); self-review diff: 21 dòng, đúng acceptance; harness đã nhận agent type mới

### T2 — `skills/planning-team/PROTOCOL.md`
- owner: implementer · status: verified
- depends_on: []
- files: [skills/planning-team/PROTOCOL.md]
- risk: high (Core: định nghĩa hành vi lập plan cho mọi project) → review: reviewer
- model: sonnet
- acceptance: đúng mục "PROTOCOL.md nội dung" trong feature-plan: profiles project/feature; không hỏi + lối thoát hẹp + mặc định scope theo cwd; Round 1; điều kiện + cơ chế Round 2 (ai nhận gì, `keep | concede`, SendMessage + fallback spawn mới); không vòng 3; Unresolved disagreements; Assumptions to confirm gồm mọi trigger cũ A/B; `verify: unverified` khi không có test; trigger + giả định lớn phải nằm trong câu trả lời cuối; mục Lessons (D7): Main đọc Known pitfalls + dòng `plan-*` trong `~/.claude/lessons.md` trước Round 1, chỉ đưa dòng liên quan vào packet từng reviewer; 4 nguồn lesson khi plan; key tiền tố `plan-`. Không có `SKILL.md`; ≤ ~100 dòng; không tham chiếu skill nào
- verify: `f=skills/planning-team/PROTOCOL.md; test ! -e skills/planning-team/SKILL.md && for k in 'profile' 'Round 1' 'Round 2' 'concede' 'SendMessage' 'Assumptions to confirm' 'Unresolved disagreements' 'requirements-critic' 'unverified' 'lessons.md' 'plan-' 'Known pitfalls'; do grep -qi "$k" $f || { echo "missing $k"; exit 1; }; done && ! grep -qE 'feature-workflow|project-init' $f && [ $(wc -l < $f) -le 100 ] && echo OK`
- attempts: 1/2
- evidence: verify → `OK` (65 dòng); reviewer (opus) `verified` + 3 minor. Main sửa 2 (từ vựng blocker của security-reviewer/test-strategist; người nhận Round 2 cho blocker), bỏ 1 ("affecting the design" khớp nguyên văn Checkpoint A cũ)

### Phase 1 exit (Main tự làm)
1. `ln -sfn "$HOME/claude-ai-workflow/skills/planning-team" ~/.claude/skills/`
2. Kiểm tra A1: `claude -p --model haiku "list your available skills"` → không lỗi, `planning-team` không hiện thành skill. Sai → dừng, chuyển D1-alt (Checkpoint C). **Done:** exit 0, 52 skill, có `feature-workflow`/`project-init`, không có `planning-team` → A1 đúng. Phát hiện: `claude -p` cần `< /dev/null` (nếu không chờ stdin 3s); `uuidgen` bị lean-ctx chặn → dùng `cat /proc/sys/kernel/random/uuid`. Cả hai đưa vào lệnh Hand-off ở T3.
3. Spike A5, chạy trong thư mục `spike/` ở scratchpad (không phải repo), Bash `run_in_background`:
   - Chuẩn bị: tạo `docs/plans/features/x/implementation-plan.md` có dòng `Status: Approved`; đếm dòng của `~/.claude/logs/agents.log` (n0).
   - Chạy: `u=$(uuidgen); claude -p --model sonnet --permission-mode auto --session-id $u --output-format json "<prompt>" > spike.json 2> spike.err`.
   - `<prompt>` yêu cầu session con:
     - (1) in đường dẫn active plan mà nó được hook chỉ tới;
     - (2) spawn 2 `Explore` (haiku) trong cùng một message, ở foreground, mỗi cái đếm file;
     - (3) chạy `telnet --help` (vô hại; nằm ngoài allowlist nên dự kiến bị chặn) và báo nó bị chặn hay đã chạy;
     - (4) dòng cuối in `HANDOFF: done`.
   - Pass khi đủ cả:
     - `jq -r .is_error spike.json` = `false`;
     - `.result` chứa `docs/plans/features/x/implementation-plan.md`, kết quả của cả 2 Explore, và dòng cuối `HANDOFF: done`;
     - `agents.log` có thêm ≥ 2 dòng so với n0;
     - `! grep -q 'Sandbox disabled' spike.err`;
     - `ls ~/.claude/projects/*/$u.jsonl` tồn tại.
   - Resume (cùng cwd): `claude -p --resume $u --model sonnet "reply RESUME-OK"` → output có `RESUME-OK`.
   - Ghi lại hành vi ở bước (3) (từ chối rồi chạy tiếp, hay abort) vào A5(e).
   - Sai bất kỳ → dừng, báo user, đề xuất bỏ phần D8 khỏi T3–T6 (Checkpoint C).
   - **Done (lần 2; lần 1 exit 126 vì `uuidgen` bị chặn):** session `12fe3acb…`:
     - `is_error=false`, `subtype=success`, 4 turns;
     - active plan = `docs/plans/features/x/implementation-plan.md`;
     - agents.log có thêm 2 dòng Explore (haiku, 18:21:19, cùng giây → song song);
     - `telnet --help` bị chặn (126) → session từ chối rồi chạy tiếp, không abort;
     - dòng cuối `HANDOFF: done`;
     - `spike.err` không có `Sandbox disabled`;
     - transcript `.jsonl` tồn tại; workflow-version.log có dòng chứa uuid;
     - `--resume` (cùng cwd) → nhớ đúng 2 số đếm, có `RESUME-OK`, giữ session_id.

     → **A5 (a)–(e) đúng.**

## Phase 2
### T3 — `skills/feature-workflow/SKILL.md`
- owner: implementer · status: verified
- depends_on: [T1, T2]
- files: [skills/feature-workflow/SKILL.md]
- risk: high (Core) → review: reviewer
- model: sonnet
- acceptance: dòng 16 + §1: tự rút yêu cầu, thiếu → giả định; §2: không chờ user về `/code-map` — Explore map vùng ảnh hưởng, gợi ý `/code-map` ở báo cáo cuối; §3 Checkpoint A và §7 Checkpoint B thay bằng "ghi vào Assumptions to confirm" (giữ danh sách trigger); §5 gọi `~/.claude/skills/planning-team/PROTOCOL.md` profile `feature`; §8 báo cáo cuối nêu trigger + giả định lớn; cấu trúc feature-plan: "Checkpoints Raised" → "Assumptions to confirm" + "Unresolved disagreements"; Finish → **Lessons**: thêm 4 nguồn lesson khi plan (D7) với key `plan-*`; Stage 2 đoạn mở đầu (dòng 77) thay bằng mục **Hand-off** (D8, đủ các điểm trong feature-plan:
  - lệnh `claude -p` đầy đủ, ghi stream-json ra file;
  - session con chạy subagent ở foreground, ghi rõ là ghi đè quy tắc "end the turn" khi chạy headless;
  - hợp đồng `HANDOFF:` + `is_error`;
  - chờ, không poll;
  - relay Checkpoint C bằng `--resume` từ đúng cwd;
  - Main không ghi repo, không chạy git khi session con chạy;
  - đóng phiên chat thì "tiếp tục" → Resume;
  - fallback cách cũ, viết không dùng chuỗi "then `/model sonnet`"); dòng "Next milestone" (140) → Main mở session mới. Từ `### Rules` đến `**Lessons**` và dòng `**Cost:**` không đổi
- verify: `f=skills/feature-workflow/SKILL.md; grep -q '~/.claude/skills/planning-team/PROTOCOL.md' $f && grep -q 'Assumptions to confirm' $f && grep -q 'plan-' $f && grep -q 'claude -p --model sonnet --permission-mode auto' $f && grep -q -- '--resume' $f && grep -q 'HANDOFF:' $f && grep -qi 'foreground' $f && ! grep -qF 'then `/model sonnet`' $f && ! grep -qE 'Checkpoint (A|B)|Ask one focused question|Checkpoints Raised|Stop and ask the user \(options|if they decline' $f && grep -q 'Silence is not approval' $f && diff <(git show HEAD:$f | sed -n '/^### Rules/,/^\*\*Lessons\*\*/p') <(sed -n '/^### Rules/,/^\*\*Lessons\*\*/p' $f) && diff <(git show HEAD:$f | grep '^\*\*Cost:\*\*') <(grep '^\*\*Cost:\*\*' $f) && diff <(git show HEAD:$f | sed -n '/^## Task lifecycle/,/^## .feature-plan.md. structure/p') <(sed -n '/^## Task lifecycle/,/^## .feature-plan.md. structure/p' $f) && echo OK`
- attempts: 2/2 (lần 1 rejected: session không biết mình là cha hay con; Resume/hook làm cha tự Execute; task owner:human không có HANDOFF; file exec trong repo; lần 2 opus)
- evidence: lần 2 verify → `OK`; reviewer (opus) re-review `verified`, 6/6 finding đã sửa + 1 minor (fallback milestone sau gửi lại marker, Main đã sửa)

### T4 — `skills/project-init/SKILL.md`
- owner: implementer · status: verified
- depends_on: [T1, T2]
- files: [skills/project-init/SKILL.md]
- risk: high (Core) → review: reviewer
- model: sonnet
- acceptance: dòng 14 + §1: rút yêu cầu từ prompt, khuyên prompt kèm mục tiêu/người dùng/ràng buộc, thiếu → giả định; §4/§7 gọi `~/.claude/skills/planning-team/PROTOCOL.md` profile `project`; dòng 59 (`disagree` → hỏi) thay bằng Round 2 rồi Unresolved disagreements; cấu trúc `plan.md` thêm "Assumptions to confirm" + "Unresolved disagreements"; Execution bước 2: chạy milestone qua mục **Hand-off** của feature-workflow Stage 2 (D8), mỗi milestone một session mới; từ `## Approval gate` đến `## Execution` không đổi
- verify: `f=skills/project-init/SKILL.md; grep -q '~/.claude/skills/planning-team/PROTOCOL.md' $f && ! grep -qE 'Ask focused conversational questions|stop and ask the user with options' $f && grep -q 'Unresolved disagreements' $f && grep -q 'Assumptions to confirm' $f && grep -q 'Hand-off' $f && diff <(git show HEAD:$f | sed -n '/^## Approval gate/,/^## Execution/p') <(sed -n '/^## Approval gate/,/^## Execution/p' $f) && echo OK`
- attempts: 1/2
- evidence: verify → `OK`; reviewer (opus) `verified` + 1 minor (dòng 57 "open decisions" → `Unresolved disagreements`, Main đã sửa)

### T5 — `CLAUDE.md`
- owner: implementer · status: verified
- depends_on: [T1, T2]
- files: [CLAUDE.md]
- risk: high (policy global cho mọi project) → review: reviewer
- model: sonnet
- acceptance: §1: bỏ "ask one concise clarifying question" → mặc định theo cwd + ghi giả định, giữ "Respect explicit skill invocation"; §6: thêm `requirements-critic`, tham chiếu `~/.claude/skills/planning-team/PROTOCOL.md`, dòng 82 chỉ còn Checkpoint C; §9 (D6, user đã đồng ý): thêm "Assumptions to confirm / Unresolved disagreements" vào câu trả lời cuối; §6 Orchestration: thêm 1 bullet — sau approval, Main giao Execute cho session `claude -p --model sonnet` chạy nền (D8), mỗi milestone một session; §2 không đổi
- verify: `f=CLAUDE.md; grep -q 'requirements-critic' $f && grep -q '~/.claude/skills/planning-team/PROTOCOL.md' $f && ! grep -qE 'checkpoints A/B/C|ask one concise clarifying question' $f && grep -q 'Respect explicit skill invocation' $f && grep -q 'Assumptions to confirm' $f && diff <(git show HEAD:$f | sed -n '/^## 2\./,/^## 3\./p') <(sed -n '/^## 2\./,/^## 3\./p' $f) && echo OK`
- attempts: 1/2
- evidence: verify → `OK` (cả sau khi Main sửa); reviewer (opus) `verified` + 3 minor, Main sửa cả 3: §1 "project-vs-feature", scope default = impact large + nêu ở reply đầu; dòng skill thiếu → tự phân tích + ghi assumption, đề nghị cài ở gate

## Phase 3
### T6 — README + change log
- owner: implementer · status: verified
- depends_on: [T3, T4, T5]
- files: [README.md, docs/changes/13-planning-team.md, docs/changes/README.md]
- risk: low → review: self
- model: sonnet
- acceptance: README dòng 9 / cây thư mục 17–27 (thêm agent + planning-team) / 84 / 113–115 / 149 khớp hành vi mới; thêm requirements-critic vào bảng model; bảng model dòng "Main: Execute plan đã duyệt" → session headless Sonnet do Main mở (D8), mô tả Execute ở bước 4 cập nhật tương ứng; ghi bước symlink cho thư mục mới. `13-planning-team.md` theo đủ 5 mục mẫu của `docs/changes/README.md`; thêm dòng 13 vào bảng index
- verify: `grep -q 'requirements-critic' README.md && grep -q 'planning-team' README.md && grep -q 'claude -p' README.md && ! grep -qF '| Main: Execute plan đã duyệt | Sonnet (`/model sonnet`) |' README.md && ! grep -qE 'Checkpoint (A|B)' README.md && grep -q '13-planning-team.md' docs/changes/README.md && for s in '## Vấn đề' '## Nguyên nhân' '## Cách sửa' '## Bằng chứng / kiểm tra' '## Chưa làm / rủi ro'; do grep -q "$s" docs/changes/13-planning-team.md || exit 1; done && echo OK`
- attempts: 1/2
- evidence: verify → `OK`; self-review diff README/changes: đúng acceptance

## Phase gate (mọi phase)
`cd ~/claude-ai-workflow && grep -rhoE '~/\.claude/(skills|agents)/[A-Za-z0-9_./-]+' CLAUDE.md skills agents README.md | sort -u | sed "s|~|$HOME|" | while read p; do [ -e "$p" ] || echo "MISSING $p"; done; echo gate-done`
→ pass khi chỉ in `gate-done`.

## Phase gate log
- Phase 1: path-check gate → `gate-done` (không MISSING); T1, T2 verified; A1, A5 đúng.
- Phase 2: path-check gate → `gate-done`; T3 (2 lần), T4, T5 verified.
- Phase 3: path-check gate → `gate-done`; T6 verified.
