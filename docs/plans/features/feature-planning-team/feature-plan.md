# Planning Team — Feature Plan

## What This Feature Does
**Original request (verbatim, gộp từ hội thoại 2026-11-17):** "thay vì hỏi tôi thì lúc đầu tôi chỉ việc prompt làm gì đó xong các bạn tự phản biện với nhau và đưa plan ra cho tôi" + args của `/feature-workflow`: thêm `agents/requirements-critic.md`, file protocol dùng chung `skills/planning-team/PROTOCOL.md` (profile project/feature, tối đa 2 vòng, điều kiện dừng, mục "Giả định cần xác nhận"), sửa `project-init` + `feature-workflow` (bỏ hỏi ở clarify / checkpoint A/B, tham chiếu protocol), sửa `CLAUDE.md` mục 1 và 6, thêm `docs/changes/13-planning-team.md`. Giữ approval gate cuối, checkpoint C và Stage 2. Bổ sung (user chọn, 2026-11-17): "chọn (a), gộp vào T2 và T3" — team plan rút kinh nghiệm qua sổ lessons chung. Bổ sung 2 (2026-11-17): "sau khi tôi duyệt plan xong thì thay vì phải tự clear và chuyển model sang sonnet thì bạn có thể giao thẳng cho sonnet để điều phối luôn không, và với mỗi milestone cũng vậy, tôi kêu tiếp tục thì cứ tự mở 1 session sonnet để thực thi luôn" + "cái main tự mở subagent thì cứ gộp vào cái plan này luôn".

**Hành vi mới:** user prompt một lần → Main + subagent tự phản biện (hub-and-spoke, Main điều phối) → user nhận một plan cuối, các câu hỏi chuyển thành mục *Giả định cần xác nhận* và *Điểm còn tranh cãi*.

**Acceptance criteria**
1. Stage 1 của cả hai skill không còn bước dừng hỏi user trước approval gate, trừ một lối thoát: không có mặc định hợp lý nào (plan sẽ là đoán mò).
2. Một protocol duy nhất định nghĩa team, vòng, điều kiện dừng, format giả định/tranh cãi; hai skill chỉ tham chiếu, không chép lại.
3. Có agent `requirements-critic` read-only, trả về verdict + finding theo mức độ.
4. `CLAUDE.md`, `README.md` khớp với hành vi mới; approval gate (mục 2), Checkpoint C, Stage 2 giữ nguyên.
5. Mọi đường dẫn `~/.claude/...` được tham chiếu tồn tại sau khi cài.

**Non-goals:** agent teams (peer-to-peer); đổi Stage 2 / Execute; đo hiệu quả (để follow-up với `/cost-review`).

## Existing System Context (verified)
- Repo là prose + hook shell, không có test suite. Không có `docs/architecture.md` / `plan.md`; repo nhỏ nên không chạy `/code-map`.
- Cài đặt: `~/.claude/agents` là symlink tới `agents/` (agent mới tự có hiệu lực); `~/.claude/skills/<name>` là symlink **từng thư mục** (`README.md:64`) → thư mục skill mới cần chạy lại vòng `ln -sfn`. `~/.claude/CLAUDE.md` là **symlink** tới `CLAUDE.md` của repo → sửa trên nhánh nào cũng có hiệu lực ngay cho mọi session.
- Tiền lệ file tham chiếu dùng chung không phải skill: `skills/architecture-review/diagrams.md`, được `project-init`, `feature-workflow`, `code-map` tham chiếu.
- Chỗ đang hỏi user: `feature-workflow` dòng 16 (hỏi từng câu), §1 Clarify, §2 dòng 22 (gợi ý `/code-map` rồi chờ user), §3 Checkpoint A, §7 Checkpoint B, mục "Checkpoints Raised" của feature-plan; `project-init` dòng 14 (hỏi theo từng vùng), dòng 59 (`disagree` → hỏi); `CLAUDE.md:13` ("ask one concise clarifying question"), `CLAUDE.md:82` (checkpoints A/B/C), `CLAUDE.md` §9 (final planning response); `README.md` dòng 9, 113, 115, 149.
- `SendMessage` chưa được nhắc ở đâu trong repo.
- `architect-reviewer` trả `agree | agree-with-changes | disagree` (`agents/architect-reviewer.md:21`); `test-strategist` trả bảng, không có verdict.

## Domain and Boundaries
| Thành phần | Trách nhiệm sau thay đổi |
|---|---|
| `skills/planning-team/PROTOCOL.md` (mới) | Nguồn duy nhất: thành phần team theo profile, vòng, điều kiện dừng, cách ghi giả định/tranh cãi |
| `agents/requirements-critic.md` (mới) | Đối chiếu plan với request nguyên văn: thừa/thiếu/hiểu sai, giả định rủi ro |
| `skills/feature-workflow`, `skills/project-init` | Quy trình riêng của từng scope; gọi protocol ở bước review, bỏ hỏi giữa chừng |
| `CLAUDE.md` | Policy: không hỏi giữa chừng, team + protocol |

Hướng phụ thuộc: skill → PROTOCOL → agents. PROTOCOL không tham chiếu ngược skill.

## Impact Analysis
| Area | Current | Proposed | Impact/Risk |
|---|---|---|---|
| Clarify | Hỏi từng câu | Tự rút yêu cầu từ prompt, phần thiếu → giả định | Plan có thể dựa trên giả định sai → mitigated bởi requirements-critic + mục giả định |
| Checkpoint A/B | Dừng hỏi | Trigger cũ thành mục bắt buộc trong plan | User thấy rủi ro muộn hơn (ở gate) nhưng vẫn trước khi code |
| Review | 0–2 reviewer, 1 lượt | Team theo profile, ≤ 2 vòng | Thêm 1 agent Sonnet/feature, 1 Opus/project |
| `project-init` | Hỏi nhiều vì không có code | Nên prompt kèm mục tiêu/người dùng/ràng buộc | Prompt 1 câu → danh sách giả định dài |
| Install | — | Thêm symlink `planning-team` | Quên chạy → skill trỏ tới file không tồn tại |

## Proposed Design
```mermaid
sequenceDiagram
  participant U as User
  participant M as Main (Opus)
  participant E as Explore (Haiku)
  participant R as Reviewers (arch/test/req/sec)
  U->>M: prompt
  M->>E: sweep (feature profile)
  E-->>M: locations
  M->>M: draft + assumptions
  par Round 1
    M->>R: draft + request verbatim
    R-->>M: verdict + findings
  end
  alt blocker or reviewers conflict
    M->>R: SendMessage: other side's point, verbatim (round 2)
    R-->>M: response
  end
  M->>M: revise draft
  M->>U: final plan + chat summary of high-impact assumptions → approval gate
```

| Alias | Paths |
|---|---|
| M | `CLAUDE.md`, `skills/feature-workflow/SKILL.md`, `skills/project-init/SKILL.md` |
| E | built-in `Explore` |
| R | `agents/architect-reviewer.md`, `agents/test-strategist.md`, `agents/requirements-critic.md` (mới), `agents/security-reviewer.md` |
| Protocol | `skills/planning-team/PROTOCOL.md` (mới) |

Lối thoát duy nhất (không có trong diagram): prompt không nêu sản phẩm/deliverable nào → Main hỏi đúng 1 câu trước khi draft.

**PROTOCOL.md nội dung:**
- **Profiles**
  - `project`: architect-reviewer (Opus) + test-strategist (Sonnet) + requirements-critic (`model: opus`) luôn chạy; security-reviewer khi có auth/dữ liệu nhạy cảm; Explore chỉ khi có code/tài liệu tham chiếu.
  - `feature`: Explore (Haiku) + requirements-critic (Sonnet) luôn chạy; architect-reviewer / test-strategist theo trigger hiện có; security-reviewer khi liên quan.
- **Không hỏi giữa chừng:** thiếu thông tin → chọn mặc định an toàn/nhỏ nhất, ghi giả định. Lối thoát duy nhất, định nghĩa hẹp: prompt không nêu deliverable nào → hỏi 1 câu. Scope project vs feature mơ hồ → mặc định: cwd có code → feature, không → project, ghi giả định (vẫn tôn trọng skill user gọi trực tiếp).
- **Vòng 1:** mọi reviewer song song, độc lập, nhận draft + request nguyên văn, không thấy output của nhau. Main sửa draft.
- **Vòng 2** chỉ khi: có `disagree`/blocker, hoặc hai reviewer mâu thuẫn.
  - Mâu thuẫn: mỗi bên nhận nguyên văn điểm của bên kia + đoạn Main đã sửa.
  - Một `disagree` không mâu thuẫn: gửi lại đúng reviewer đó, chỉ phần đã sửa (delta).
  - Trả lời: `keep | concede` + 1 dòng.
  - Cơ chế: `SendMessage` tới reviewer cũ; không dùng được → spawn mới chỉ với các điểm tranh cãi.
  - Không có vòng 3.
- **Sau vòng 2 còn bất đồng** → mục *Unresolved disagreements*: A vs B, lý do mỗi bên, khuyến nghị của Main.
- **Bắt buộc trong plan:** *Assumptions to confirm* (`A<n>: giả định · căn cứ · nếu sai thì đổi gì · tác động nhỏ/lớn`), gồm mọi trigger cũ của Checkpoint A/B: việc ngoài request, dependency mới, migration, break API, đổi kiến trúc/data ownership, code mâu thuẫn request, không có test/lệnh test. Task không có lệnh test chạy được → `verify` ghi `unverified`.
- **Lessons (D7):** trước Round 1, Main đọc `## Known pitfalls` của project + các dòng key `plan-*` liên quan trong `~/.claude/lessons.md`, chỉ đưa dòng liên quan vào packet của từng reviewer (reviewer không tự đọc sổ). Nguồn lesson khi plan: user sửa giả định ở gate; user chọn khác khuyến nghị ở Unresolved disagreements; reviewer lặp cùng finding qua nhiều plan; lỗi Execute có gốc từ plan. Ghi bằng format sẵn có, key tiền tố `plan-`; quy tắc nâng cấp (≥ 2 lần/project, ≥ 2 project) giữ nguyên.
- **Bắt buộc trong câu trả lời cuối (chat, không chỉ trong file):** liệt kê mọi trigger cũ A/B và mọi giả định tác động lớn, để approval bao trùm chúng một cách rõ ràng, không thành đóng dấu cho qua.

**Headless hand-off (D8)** — thay "`/clear` + `/model sonnet` + `tiếp tục`" (feature-workflow:77, :140; project-init Execution bước 2):
- Subagent không spawn được subagent (feature-workflow:8) → người điều phối phải là session top-level. Main mở nó bằng Bash `run_in_background`:
  `claude -p --model sonnet --permission-mode auto --session-id <uuid> --output-format json "tiếp tục" > <plan-dir>/exec-<uuid>.json`
  (flags đã kiểm tra trên `claude --help`, v2.1.326). Hook `SessionStart` trỏ session mới tới plan `Approved`/`In Progress` → Resume → Execute.
- **Session con chạy subagent ở foreground:** ở `-p`, kết thúc lượt = process thoát. Session con không được "end the turn" chờ notify (feature-workflow:95). Song song = nhiều Agent call trong một message, không `run_in_background`. Chỉ kết thúc khi xong hoặc gặp checkpoint. Mục Hand-off ghi rõ quy tắc này ghi đè :95 khi chạy headless (`### Rules` giữ nguyên văn).
- **Hợp đồng kết thúc:** dòng cuối của session con là `HANDOFF: done | checkpoint | blocked | failed`. Main kiểm tra JSON `is_error`/`subtype` (vd. max-turns); trạng thái không rõ → coi như checkpoint.
- Main không poll: harness báo khi process thoát; Main chỉ đọc `.result` (`jq -r .result`), báo user 3–5 dòng. Tiến độ: `--output-format stream-json` ghi ra file, chỉ đọc khi user hỏi; kết quả cuối lấy từ event `result` cuối file.
- Checkpoint C trong session con: `HANDOFF: checkpoint` → Main chuyển câu hỏi cho user → `claude -p --resume <uuid> --model sonnet --permission-mode auto "<trả lời của user>"`, chạy **từ đúng cwd** (session lưu theo project).
- Milestone tiếp: user nói "tiếp tục" → Main mở session mới (context sạch) với cùng lệnh.
- Trong lúc session con chạy, Main **không ghi file nào trong repo và không chạy git** (session con sở hữu working tree, single writer plan files). Đóng phiên chat/terminal có thể giết session con giữa chừng → mở lại bằng "tiếp tục" → Resume (hook active-plan).
- `--permission-mode auto` (giống phiên chat hiện tại), không dùng `bypassPermissions`. Lệnh bị từ chối → task `blocked` → Checkpoint C.
- Fallback khi spike thất bại: giữ cách cũ (`/clear` + `/model sonnet`).

**requirements-critic** — frontmatter `tools: Read, Grep, Glob`, `model: sonnet`. Input: request nguyên văn + plan path. Return ≤ 30 dòng: Verdict `agree | agree-with-changes | disagree`; findings (blocker/major/minor) loại *thừa / thiếu / hiểu sai / giả định rủi ro*, mỗi cái trích dòng request liên quan.

## Architecture Review
`architect-reviewer` (Opus), 1 vòng, verdict **agree-with-changes**. Không cần vòng 2 (không có `disagree`, chỉ một reviewer).
Đã nhận:
- Symlink `planning-team` tạo ngay cuối Phase 1, nếu không phase gate 2 báo MISSING.
- Verify T1 chứng minh read-only bằng khớp chính xác dòng `tools:`.
- Thêm điểm hỏi bị sót: gợi ý `/code-map` (feature-workflow:22) → mặc định Explore map vùng ảnh hưởng, gợi ý đưa vào báo cáo cuối.
- Bảo toàn tính an toàn của A/B: trigger cũ + giả định lớn phải nằm trong câu trả lời cuối; thêm CLAUDE.md §9 vào T5.
- Không có test → `verify: unverified`.
- Bỏ ngoại lệ "hỏi khi scope mơ hồ" ở T5, thay bằng mặc định theo cwd; lối thoát định nghĩa hẹp.
- Cơ chế vòng 2 + fallback ghi vào PROTOCOL.
- Verify T2–T6 kiểm tra vùng được giữ nguyên bằng diff với HEAD, và các dòng hỏi đã bị bỏ; dùng đường dẫn tuyệt đối `~/.claude/...`.
- Sửa fact: CLAUDE.md là symlink, dòng 13; thêm code map dưới diagram.

**Round 2** (delta D8, qua `SendMessage`, reviewer vẫn giữ context, nên A2 được xác nhận): verdict **agree-with-changes**. Đã nhận hết:
- [Critical] session con `-p` thoát khi kết thúc lượt → subagent chạy foreground.
- Spike chứng minh được A5 (agents.log, plan giả `Approved`, song song, lệnh bị từ chối, `Sandbox disabled`).
- Hợp đồng `HANDOFF:` + `is_error`, `--resume` đúng cwd.
- Main không đụng repo/git khi session con chạy.
- Sửa chỗ verify T3/T6 mâu thuẫn với fallback.
- Bảo vệ thêm `## Task lifecycle`..template.
- Ghi tiến độ bằng stream-json.
Round 1 → round 2: D1 reviewer `concede` (quyết định của user, rủi ro A1 đã được giới hạn); các điểm khác `keep`. Không có vòng 3.

Bất đồng (đã giải quyết): D1. Reviewer khuyên D1-alt (`skills/feature-workflow/planning-team.md`): không cần symlink, không rủi ro A1, `project-init` đã phụ thuộc `feature-workflow`. Main giữ D1 vì user đã chọn vị trí trung lập; rủi ro A1 được kiểm tra cuối Phase 1, trước khi T3–T5 viết cứng đường dẫn. → user quyết.

## Data Store
None identified.

## Test Strategy
Không spawn `test-strategist`: thay đổi là prose, không business logic/persistence/API. Kiểm tra bằng grep theo từng task (`verify`) + phase gate kiểm tra mọi đường dẫn `~/.claude/` được tham chiếu tồn tại. Kiểm tra hành vi thật: follow-up — chạy workflow mới trên feature thật kế tiếp.

## Key Design Decisions
| # | Recommendation | Alternative | Rationale | Status |
|---|---|---|---|---|
| D1 | Protocol ở `skills/planning-team/PROTOCOL.md` (không có `SKILL.md`) | `skills/feature-workflow/planning-team.md` (theo tiền lệ `diagrams.md`, không cần symlink mới) — reviewer khuyên | User chọn vị trí trung lập; chi phí là 1 symlink + rủi ro A1 | **Decision** (user: "D1 giữ planning team", 2026-11-17) |
| D2 | Bỏ hẳn stop ở A/B, chuyển trigger thành mục giả định + bắt buộc nêu trong câu trả lời cuối | Giữ stop cho migration/dependency mới | User muốn chỉ nhận plan cuối; gate vẫn chặn trước khi code | Recommendation |
| D7 | Lessons cho planning: sổ chung `~/.claude/lessons.md`, key `plan-*`, Main lọc vào packet; gộp vào T2 + T3 | Sổ riêng từng agent; follow-up sau | Subagent không có trí nhớ; cần dữ liệu từ lần chạy đầu | **Decision** (user chọn (a), 2026-11-17) |
| D8 | Main mở session `claude -p --model sonnet` chạy nền để Execute, mỗi milestone một session mới | Subagent Sonnet điều phối (không spawn được subagent); user tự `/clear` (cách cũ); agent teams | Giữ context phiên chat nhỏ, không thao tác tay | **Decision** (user, 2026-11-17); cơ chế chờ spike |
| D6 | T5 sửa thêm CLAUDE.md §9 (final planning response) | Chỉ sửa §1, §6 như request | Không sửa thì §9 lệch hành vi mới (acceptance 4) | **Decision** (user đồng ý, 2026-11-17) |
| D3 | requirements-critic mặc định Sonnet, profile project override Opus | Opus luôn | Feature rẻ; project phụ thuộc giả định | Recommendation |
| D4 | Hub-and-spoke + SendMessage cho vòng 2 | Agent teams | Rẻ, một người viết; agent teams chưa kiểm tra có bật | Decision (user đồng ý ở hội thoại) |
| D5 | Tối đa 2 vòng | 3+ | Lợi ích giảm, chi phí tuyến tính | Decision (user đồng ý ở hội thoại) |

## Assumptions to confirm
- A1: Claude Code bỏ qua thư mục trong `~/.claude/skills/` không có `SKILL.md` (không lỗi, không hiện thành skill). Kiểm tra cuối Phase 1: `claude -p` liệt kê skill trong session mới. Nếu sai → chuyển sang D1-alt trước Phase 2. Tác động: nhỏ.
- A2: `SendMessage` tới subagent đã xong vẫn giữ context của nó. Căn cứ: mô tả Agent tool; trong lần lập plan này chưa cần dùng. Nếu sai → fallback spawn mới đã ghi trong PROTOCOL. Tác động: nhỏ.
- A5: `claude -p` chạy từ Bash của một session Claude Code: (a) spawn được subagent, kể cả 2 cái song song ở foreground, (b) hook `SessionStart` chỉ đúng plan `Approved`, (c) `--resume <uuid>` nối tiếp được, (d) sandbox vẫn bật (không có `Sandbox disabled`) và vẫn ghi được transcript, (e) `auto` gặp lệnh bị từ chối thì từ chối rồi chạy tiếp, không abort. Kiểm tra bằng spike cuối Phase 1. Nếu sai → fallback cách cũ, T3–T6 bỏ phần D8. Tác động: **lớn** với D8, không ảnh hưởng phần planning team.
- A6: Session headless không có Neovim diff preview; user xem thay đổi qua reviewer + `git diff` ở phase gate. Tác động: nhỏ (implementer đã có fallback Edit/Write, README:329).
- A7: Đóng phiên chat có thể giết session con đang chạy nền. Chưa kiểm tra. Nếu đúng → Resume từ plan files; task dở bị reset/review lại. Tác động: nhỏ.
- A4: Override `model: opus` khi spawn thắng frontmatter `model: sonnet` của agent (D3). Căn cứ: tiền lệ feature-workflow:93, chưa test. Nếu sai → requirements-critic chạy Sonnet ở profile project. Tác động: nhỏ.
- A3: Nhánh mới tạo từ `main` sau `git fetch`; nhánh `add-mit-license` độc lập. Tác động: nhỏ.

## Open Questions / Risks
- Giả định sai được phát hiện muộn (ở gate) → có thể phải làm lại plan. Mitigation: mục giả định ghi rõ tác động lớn/nhỏ, đặt lên đầu.
- Session headless chạy với `auto` mode, không có người duyệt từng lệnh; an toàn dựa vào classifier của auto mode + review độc lập + phase gate.
- Hai session cùng project: nếu user/Main sửa plan files trong lúc session con chạy → ghi đè lẫn nhau.
- Thay đổi `CLAUDE.md` global ảnh hưởng mọi project ngay khi sửa file (symlink/working tree) — kể cả trước khi merge.

## Facts, Assumptions, Recommendations, Decisions
Facts: mục Existing System Context. Assumptions: A1, A3–A7 (A2 verified in round 2). Recommendations: D2, D3. Decisions: D1, D4, D5, D6, D7, D8.

## Approval
Status: Approved · Scope: như trên (T1–T6, D1–D8) · Approval record: user "duyệt plan, bắt đầu thực thi", 2026-11-17
