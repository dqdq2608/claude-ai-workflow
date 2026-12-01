# Agent Office — Feature Plan

## What This Feature Does

**Original request (verbatim):** "giờ tôi đang muốn chuyển implement toàn bộ thành sonnet luôn còn reviewer cho task high risk thì vẫn để opus như cũ để đỡ tốn hơn. Và tôi muốn thay dashboard bằng 1 mô hình văn phóng 3D giống https://github.com/AgentSystemLabs/agent-office và bên phải thì sẽ có log cho từng subagen (nhân viên) luôn"

**Follow-up at the approval gate (verbatim, 2026-12-01):** "A1: cứ xóa hẳn các view đó đi, A2 thì có láy giao diện 3D của agent-offce được rồi. Nếu được thì cho tôi 1 bản prototype trước cũng được"

**Second follow-up (verbatim, 2026-12-01):** "có thể cho nhân viên di chuyển được không, và cho từng project là các tầng đi, và log đang thiếu thời gian làm cho từng log, nếu nhân viên xong thì log đó được thể hiện như nào, có thể thấy tổng số tiền và thời gian sau khi nhân viên xong task hay không" → O2c, O2d, O6. Prototype version 3 shows them. Third follow-up (communication animation) → O7, prototype version 4.

**Prototype** (example data, not wired to the repo): https://claude.ai/artifact/FJuX1P2F4NV7ziQpyHAdWD. Source: `docs/plans/features/feature-agent-office/prototype.html` (v4). Implementers may copy its CSS/JS structure; its data block is example data. T4a/T4b follow its look.

Two parts:

1. **Model policy (stated):** `implementer` always runs on Sonnet: no Opus override at attempt 2, attempt 3 or the Finish docs-sync. `reviewer` and `security-reviewer` keep `model: opus` for Core Domain or high-risk tasks. Goal: lower cost.
2. **3D office (stated):** the dashboard becomes a 3D office in the style of agent-office. Every subagent is an employee. A panel on the right shows that employee's log.

**Interpretation:**
- **Decision (user, 2026-12-01):** "thay dashboard" means the office **replaces** the page. The views Overview, Cost, Convergence, Outcomes, Tasks, Health and Prices are deleted (D1-B). Logs is folded into the office panel (A13).
- **Decision (user, 2026-12-01):** "giống agent-office" means the 3D look only: a cartoon room, desks, an avatar per worker, a status beacon. Agent-office's features are not included (PTY terminals, voice, GitHub boards, WASD walking, Node server).
- An employee is one subagent run (`agent-*.jsonl` plus `.meta.json`). One manager desk per session represents the Main agent.
- **A8:** "Log cho từng subagent" means the last events of that subagent's transcript: text, tool name with its description or file path, and the final report. Bash command text is never shown (rule from commit 1c58c7f). Events appear in `--serve` only; the static file never contains log text (existing privacy rule).

**Actor:** the developer running `bin/dashboard.sh --serve` (live) or `bin/dashboard.sh > f.html` (static).

**In scope:**
- the model-policy text, plus a test for it;
- `bin/dashboard.sh` (office data), `lib/dashboard.jq` (office view, panel and JS), a vendored three.js file, and tests.

**Out of scope:**
- new cost metrics;
- `cost-report.sh` and `dashboard-server.py`;
- terminals, voice, GitHub integration and avatar walking;
- `architect-reviewer` and `security-reviewer` defaults.

### Acceptance criteria

- **M1 Model policy:**
  - `skills/feature-workflow/SKILL.md` gives `implementer` no `model: opus` anywhere: not on a2 of a high-risk task, not on a3, not for docs-sync.
  - The template line is `model: sonnet`.
  - The `reviewer`/`security-reviewer` rule "`model: opus` for Core Domain or high-risk tasks" is unchanged.
  - `agents/implementer.md`, `README.md` and `docs/rules.md` match.
  - A grep inventory found no other place that sets the implementer model; `bench --plan-model` is the planning model and is unrelated.
- **O0 Old views removed:**
  - **Page:** `lib/dashboard.jq` emits only the office page (header, 3D stage with the button roster, right panel). It no longer emits a sidebar nav, `#hash` view routing, the project `<select>`, KPI cards, the Overview/Cost/Convergence/Outcomes/Tasks/Health/Prices/Logs panels, preview/print mode or report links.
  - **Dead code:** the jq code that only served those views is deleted.
  - **Inputs:** `bin/dashboard.sh` stops reading `bench.tsv`, `tasks.tsv`, `exec/*.err`, report links and in-progress plans. The `--json` cost report (for panel $/tokens) and the exec logs (for manager panels, A13) are kept.
  - **Unchanged:** CLI flags (`--serve`, `--port`, `--since`, project dirs), the server and the live version poll.
  - **Cost data stays available** through `bin/cost-report.sh` and `/cost-review`.
- **O1 Office view:**
  - The page is the office (no view switching).
  - One desk per employee, grouped by project, plus one manager per session that has employees.
  - Status, from `.meta.json` and mtime:
    - `done` if `finished` is true;
    - `working` if not finished and modified < 120 s ago;
    - else `waiting`.
  - Status is shown as text plus a colour beacon.
  - Employees: subagents modified within 24 h, newest 24 across all projects.
- **O2 Right panel:**
  - Selecting an employee, by click/raycast or by its `<button>` in the list, opens a right-side panel with:
    - type, description, model, status;
    - **O2b tokens:**
      - $ plus Input, Output (with thinking), Cache read, Cache write 5m, Cache write 1h and Total, for the whole transcript. They come from the `cost-report.sh --json` run record joined by transcript id.
      - Each log line shows the usage of the API message that produced it, once per message id.
      - Requested by the user at the gate, 2026-12-01: "không có input output cache read cache write 5m hay 1h trong log của từng nhân viên như là trong transcript à".
    - in `--serve` only, the last 40 events, newest first.
  - Static mode shows the hint `chạy bin/dashboard.sh --serve để xem log` and contains no event text.
- **O2c Time per log line** (user, 2026-12-01: "log đang thiếu thời gian làm cho từng log"):
  - every event shows its start time (transcript `.timestamp`) and how long the step took:
    - `tool_use` → timestamp of the matching `tool_result` (by `tool_use_id`) minus its own;
    - text → its timestamp minus that of the previous transcript line (API latency);
    - no result yet → `đang chạy <live timer>`;
    - pair outside the 64 KB tail → `—`.
- **O2d Finished employee** (user: "nếu nhân viên xong thì log đó được thể hiện như nào, có thể thấy tổng số tiền và thời gian sau khi nhân viên xong task hay không"):
  - when `finished`, the panel opens with a **Kết quả** card:
    - verdict/status (run record `verdict`);
    - the final report text (`lgt`, capped 400 chars);
    - total $, total time (`dur`), finished at, started at, API calls (`calls`), tool calls (new `tools`);
  - the last log line is marked as the result;
  - the 3D label of a finished employee shows `✓ $<total> · <time>`;
  - while running, the panel shows `bắt đầu · đã chạy <live> · $ đến giờ · lượt API`.
- **O6 Floors and movement** (user: "cho nhân viên di chuyển được không, và cho từng project là các tầng đi"):
  - **Floors:** each project is one floor of a building, stacked. A floor picker (`T<n> · project · <k> đang làm việc`) eases the camera to that floor. Floors above are hidden and floors below fade. Picking and the roster cover the chosen floor only.
  - **Arrival:** a new employee appears at the floor's elevator door and walks along the aisle to a free desk.
  - **At the desk:** `working` sits and bobs; `waiting` sits with a pulsing amber beacon.
  - **Done:** on the transition to `done`, the employee jumps and spins (~1.4 s), then walks to the lounge (sofa and coffee table) and stays standing there.
  - **On page load:** finished employees are already in the lounge.
  - **Motion:** no pathfinding beyond the aisle route. `prefers-reduced-motion` turns off jumps and bobbing; walking stays, because position carries meaning.
- **O7 Communication** (user, 2026-12-01: "tôi có thấy được animation các subagent hay là các agent giao tiếp với nhau không"):
  - Only real channels are drawn. Subagents never talk to each other directly; everything goes through the session's Main agent.
  - **Task (blue):** the manager's `Agent` `tool_use` → the subagent whose `meta.toolUseId` equals that id. `SendMessage` to a running agent is also blue.
  - **Report (green):** the subagent → the manager, at the `tool_result` for that `tool_use_id` or at the `[Subagent hand-back]` message, carrying the verdict.
  - **Animation:** an envelope flies on an arc with a dashed trail, the sender gets a speech bubble, and the receiver gets `đã nhận việc` / `đã nhận báo cáo`.
  - **Feed:** a "Giao tiếp" list shows the last 6 messages (time, floor, from → to, short text).
  - **Logs:** both ends get a log line (`→ …` / `← …`).
  - **Live trigger:** an animation plays only for messages newer than the previous tick. On page load the feed lists past messages without animating them.
- **O8 Rooms and session lifecycle** (user, 2026-12-01, after the first approval: "văn phòng này chỉ tính từ lúc execute bằng sonnet thôi à, còn bước lập plan thì sao, mỗi lần clear vậy là văn phòng trống à, có thể làm thành phòng cho planning, implement, reviewer,... hay không"):
  - **Scope of the data:** planning is included. Every session in the window counts: planning chat, Execute child, parent. The window is 24 h by default; the existing `--since` flag overrides it.
  - **Rooms on each floor:**

    | Room | Holds |
    |---|---|
    | Planning | requirements-critic, architect-reviewer, test-strategist, Plan, Explore, web-fetch, general-purpose, claude-code-guide, and any unknown type |
    | Implement | implementer, runner |
    | Review | reviewer, security-reviewer |
    | Quản lý | one desk per session, for its Main agent |
    | Khu nghỉ | finished employees and ended sessions |

    Each room has its own colour, a sign and low partitions.
  - **Manager status:**
    - `working` if the main transcript was modified < 120 s ago;
    - `waiting` if modified < 30 min ago;
    - otherwise **ended**: the manager walks to the lounge and its panel shows "Phiên kết thúc" with total $ and time.
  - **Manager label:** `★ Execute` when the session id is in `exec/*.jsonl` (headless child), else `★ Chat`.
  - **After `/clear`:** the old session's manager ends after 30 min. Its employees stay in the lounge until they fall out of the window, so the office is never empty.
  - **Reports** go to the subagent's own session manager (by `session`), never to another session's.
  - **Walking route:** step out beside the desk, along the aisle, then in beside the target desk (no walking through desks).
- **O9 Separate rooms, employee list, quiet lounge** (user, 2026-12-01: "có thể tạo thành từng cho riêng biệt được không, và có thể có bản danh sách nhân viên cho dễ nhấn, và việc có nhiều nhân viên ở khu nghỉ như vậy thì có bị nhiễu quá không"; interpreted as one enclosed room per role):
  - **Rooms:** Planning, Implement and Review are enclosed rooms with solid side walls and a glass front wall with a door. Walking routes go through the door. Quản lý and Khu nghỉ stay open areas.
  - **Employee list:** a left column replaces the pill roster. It has floor tabs, then one group per room listing active employees (status dot, name, run time, description), then a collapsible **Đã xong** group (newest first, $ · time).
  - **Layout:** ≥ 1200 px uses three columns (list | building | panel). Below that, the list and panel share a row under the building; below 720 px everything stacks.
  - **Quiet lounge** (option A): a finished employee celebrates, then stays in the lounge for 10 min, then walks to the elevator and leaves the 3D view.
  - **Lounge cap:** at most 6 people per floor; when a 7th arrives, the earliest finisher leaves first.
  - **On page load:** employees finished > 10 min ago are only in the list.
  - **Ended sessions:** managers do the same, without the celebration.
  - **After leaving:** the panel shows the employee normally, plus a `đã rời toà nhà` chip.
- **O10 Spaced rooms with their own lounges** (user, 2026-12-01: "cho các phòng cách nhau đi, và từng phóng có khu nghỉ riêng luôn, và danh sách đã xong thì cũng đi theo phòng giống danh sách đang làm luôn"). This supersedes the O8/O9 layout and the shared lounge.
  - **Layout:** each floor has 4 separate rooms in a 2×2 grid (Quản lý front-left, Planning back-left, Implement back-right, Review front-right). A cross-shaped corridor (~2.2 wide) runs between them, with the elevator at its left end.
  - **Walls:** low walls (1.1 high) around each room, so the inside stays visible. The door faces the corridor.
  - **Room contents:** 6 desks and a **lounge of its own** by the door (rug, sofa, 6 standing spots, `khu nghỉ` label).
  - **Finishing:** a finished employee celebrates, walks to its own room's lounge, stays there 10 min (cap 6 per room, earliest finisher leaves first), then leaves through the door and the corridor to the elevator.
  - **Ended managers:** they use the lounge in Quản lý.
  - **Employee list:** each room group shows its active employees, followed by that room's collapsible **Đã xong (n)** (newest first, $ · time). The global "Đã xong" group is removed. The open/closed state is kept per floor and room across swaps.
- **O3 Live:**
  - Only the data block `<script type=application/json id=od>` lives inside `#lb`. The canvas, button list and panel live outside `#lb`.
  - After each `#lb` swap, `upd()` calls an office hook that re-reads `#od` and adds, updates or removes desks.
  - The WebGL context, camera, focus and selected employee survive swaps.
- **O4 Safety and offline:**
  - No external `src`/`href`.
  - three.js r149 is vendored, pinned by sha256 and contains no `</script`.
  - Event text in the JSON uses a new `lgt` = `strip | .[:2200] | redact | .[:200]` (no `esc`). Descriptions are raw.
  - The JSON block is `tojson | gsub("<"; "\\u003c")`.
  - JS writes every text with `textContent` or canvas `fillText`, never `innerHTML`.
  - Without WebGL, the button list alone is shown and still opens the panel.
- **O5 Accessibility and print:**
  - Employees are `<button>`s; Esc closes the panel; focus returns to the button.

## Existing System Context (verified)

- **`bin/dashboard.sh`:**
  - one HTML page via `jq -f lib/dashboard.jq`;
  - `--serve` re-renders every 5 s;
  - `version` = sha1 of the page without its timestamp (`:106`).
- **`lib/dashboard-server.py`:** serves only `/`, `/index.html` and `/version.json`, with token and Host checks.
- **Logs view:** `build_logs` reads exec logs (bounded) and `agents.log`; `evjq` never takes `.command` (`bin/dashboard.sh:30-38`).
- **`lib/dashboard.jq`:**
  - `views` (`:16`);
  - `lg` = strip → cap → redact → cap → `esc` (`:36-44`);
  - livejs `upd()` replaces `#lb.innerHTML` wholesale;
  - print CSS forces `.panel` visible and hides `logs` (`:101`).
- **Subagent files:** transcripts live at `~/.claude/projects/<dir, non-alphanumerics → ->/<session>/subagents/agent-*.jsonl`. Each `.meta.json` has `agentType`, `description`, `model` and `finished` (one sample inspected).
- **Run records:** `cost-report.sh --json` has `{session, agent, desc, usd, in, cw, cr, out}`, with no transcript id (`bin/cost-report.sh:51-54`).
- **Tests:**
  - `tests/dashboard.sh`: static greps, including no external refs (`:80`).
  - `tests/dashboard-serve.sh`: live mode and redaction.
  - `tests/docs-check.sh` exercises `bin/docs-check.sh` only, so it does not check M1.
- **Model text locations:**
  - `skills/feature-workflow/SKILL.md:141,155,157,172,234`;
  - `agents/implementer.md:3`;
  - `README.md:21`;
  - `docs/rules.md:26`.
  - A grep over agents, skills, docs, README, hooks and bin found no other implementer-opus rule.
- **agent-office:**
  - MIT license;
  - React 18, three 0.186, Vite, and a Node server with PTY/WebSocket;
  - geometry built in code from primitives (README and package.json only).
- **Gap:** no browser test, so the 3D, picking and swap persistence get manual checks (A5).

## Domain and Boundaries

| Component | Owns | Change |
|---|---|---|
| `skills/feature-workflow`, `agents/implementer.md` | model-selection policy | text + `tests/model-policy.sh` |
| `bin/dashboard.sh` | bounded reads of log files → raw JSON | + `build_office` |
| `lib/dashboard.jq` | redaction, HTML escaping, JSON embedding | + office view, data block, panel, JS |
| `lib/vendor/three.min.js` | 3D engine (third-party, MIT) | new |
| `dashboard-server.py` | serving | unchanged |

**Invariant, restated:**
- Untrusted text is redacted only in `dashboard.jq`.
- HTML text is `esc`-ed there.
- Text that travels in the JSON block is unescaped, with `<` as `<`. The browser shows it only via `textContent`/`fillText`.

## Impact Analysis

| Area | Current | Proposed | Impact/Risk |
|---|---|---|---|
| Implementer model | Opus on a2 (high-risk), a3, docs-sync | Sonnet always | Lower $; more a3 failures → Checkpoint C possible (A4) |
| Home view | Overview | Office | Old home is one click away |
| Page size | tens of KB | + ~600 KB three.js inline | Live re-fetch about every 5 s while agents work (A10) |
| Data read per tick | exec logs, agents.log | + ≤ 24 transcripts (tail 64 KB) + metas, 1 `find` + 1 jq per file | Bounded |
| Security | Logs view redacted | Same redaction; new JSON-in-script path | Escaping rules O4 |

## Proposed Design

```mermaid
sequenceDiagram
  participant T as tick (dashboard.sh)
  participant B as build_office
  participant FS as ~/.claude/projects/*/subagents
  participant J as dashboard.jq
  participant P as Browser
  T->>B: render
  B->>FS: one find -mmin -1440 → newest 24 agent-*.jsonl
  B->>FS: per file: 1 jq (meta + tail -c 64K events if --serve)
  B-->>J: office.json (raw text)
  J->>J: join cost runs; lgt events; tojson | gsub("<";"\\u003c")
  J-->>P: #lb holds <script id=od>; canvas/list/panel outside #lb; three.js inline
  P->>P: office hook: parse #od → add/update/remove desks
  Note over P: version change → upd() swaps #lb → office hook (no scene rebuild)
```

- **Scene:** built from primitives (floor, walls, desk boxes, capsule avatars coloured by agent type, beacon sphere, canvas-sprite label).
- **Camera:** hand-written drag-orbit and wheel-zoom, about 30 lines (no OrbitControls addon).
- **Animation:** `working` bobs; `waiting` shows an amber beacon; `done` shows a green beacon and the avatar sits still.
- **Selection:** a raycast click or a button press selects an employee.

## Architecture Review

Round 1: `architect-reviewer` returned **agree-with-changes**. All findings were accepted:
- **DOM placement:** only the data block goes in `#lb`, plus an office hook in `upd()` (O3).
- **Escaping:** a new `lgt` without `esc` and JS writes via `textContent` only (O4).
- **JSON-in-script:** `gsub("<"; "\\u003c")` (O4).
- **Cost join:** ambiguous matches show `n/a` (A11). `cost-report` stays out of scope.
- **Re-fetch cost:** accepted (A10). The fallback is to whitelist `/three.min.js`.
- **Process count:** one `find` and one jq per file (T3).
- **Vendored file:** check for no `</script` (T2).
- **r149 wording:** fixed (D2).
- **Defaults and print:** both `overview` defaults change, and print hides the office (O1, O5).

## Data Store
None identified (read-only over existing files).

## Resource budget
`/cost-estimate` budget mode, 2026-12-01. `machine-profile.sh` is blocked by the shell allowlist, so the numbers come from `df -h ~` and `free -h`.

| type | estimate | budget | free − reserve | basis |
|---|---|---|---|---|
| D1 disk final | ~0.6 MB (three.min.js + LICENSE) | 5 MB | 24G − 13.9G = ~10G | three r149 build size (assumption; T2 records the real size) |
| D2 disk peak | same (no build step) | 5 MB | ~10G | no build/cache |
| D3 allow | yes | — | — | peak ≪ free − reserve. Note: free 24G < 30G warn threshold, so cleanup is advised independently of this feature |
| D4 RAM | + browser WebGL tab ~100–300 MB; `--serve` jq on ≤24 × 64 KB per 5 s tick | 1 GB | 25G available | measured free RAM; tab size is an assumption |
| D5 GPU/VRAM | integrated/any WebGL; no CUDA | n/a | n/a | primitives only |
| D6 download | ~0.6 MB once from cdn.jsdelivr.net | 5 MB | — | file size (assumption) |
| D7 money | $0 | $0 | — | no paid service |
| D8 tokens | cannot estimate | user sets limit | — | `~/.claude/logs/tasks.tsv` missing; < ~10 tasks per class (rule b) |
| ops | none new; no new process, port or endpoint | — | — | D3-A |

## Test Strategy
From `test-strategist`, round 1:

| Criterion | Level | Test | Task |
|---|---|---|---|
| M1 | static grep | new `tests/model-policy.sh`: implementer-opus phrases absent in the 4 files; "implementer always runs on sonnet" + template `model: sonnet` present; reviewer Opus high-risk rule still present | T1 |
| O1 desks/status/window/cap | live integration | `dashboard-serve.sh` fixtures: mtime now-10 s, now-300 s, `finished:true`, one 25 h old (absent), 26 files (24 shown), corrupt meta skipped, truncated first line tolerated | T3 |
| O2 events + safety | live integration | fixture with Bash `.input.command` (absent), a token value (redacted), 50 events (40, newest first) | T3 |
| O0 removal, O2 static hint/no events, O4 escaping, O5 buttons/Esc | static HTML | `tests/dashboard.sh`: no `<nav`/`data-view=`/`<select id=sel>`/`Total $`/`window.print`; stage + roster + panel present; description `</script><img onerror=x>` and `<!--<script` not raw; `#od` parses with jq; hint present; fixture event text absent; `<button` list; Escape handler; no `innerHTML` in the office JS | T4a |
| O2 cost join | static | fixture run record matching (session, type, desc), plus a duplicate → `n/a` | T4a |
| O4 three.js | static | `sha256sum -c`; `REVISION="149"` in the file; banner in the page; no external ref | T2, T4b |
| O3 swap persistence, picking, 3D look, no-WebGL fallback | **manual** | Finish checklist (below) | T4b |

**Finish manual checklist** (asked of the user at Finish, not a task):
1. Run `bin/dashboard.sh --serve`.
2. Rotate and zoom the camera, then click an avatar: the panel opens.
3. Wait for a swap: the camera and selection stay.
4. Tab, Enter and Esc work on the list.
5. With WebGL disabled, the list fallback appears.

## Key Design Decisions

### D1 — What "thay dashboard" replaces

| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. Office = home view, cost views kept | `#office` default; sidebar keeps the rest | No loss; one page | Not a literal "replace" | Low | Low |
| B. Remove cost views | Page shows only the office | Literal reading | Loses Cost/Convergence/Health; breaks tests/docs; Gate 3 uses them | Medium | High |
| C. Separate office page/script | New `bin/office.sh` | Isolation | Second server/token, duplicated log code | High | Medium |

- **Decision (user, 2026-12-01): B.** The cost views are no longer wanted. Main had recommended A. Cost analysis remains in `bin/cost-report.sh` and `/cost-review` (Gate 3 uses those, not the dashboard).

### D2 — 3D engine

| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. Vendored three.js r149 `build/three.min.js` (global `THREE`), inlined | One pinned file in `lib/vendor`, jq `--rawfile` | Real 3D; offline; single-file output kept | +~600 KB; new third-party dep | Medium | Low (MIT, pinned, sha256) |
| B. three.js from CDN | `<script src=cdn>` | No vendored file | Breaks the no-external-ref rule and offline use; token page loads remote code | Low | Medium |
| C. No library: CSS 3D / isometric canvas | Hand-written 2.5D | Zero deps | Not real 3D; custom picking/camera | Medium | Low |
| D. Fork agent-office | Run its Node app | Full look | New runtime (Node, PTY); does not read our data | High | High |

- **Recommendation:** A.
- **Beats the runner-up because:** C cannot give the rotatable 3D room the request names, and A keeps the offline single-file rule that B breaks.
- **Would flip if:** the page weight is unacceptable (→ C), or you want agent-office's terminals/voice (→ D).
- Why r149: it is the last release whose classic `three.min.js` builds without a deprecation warning. The UMD build exists until r159 with a warning; newer releases are ESM-only.

### D3 — Delivering live data to the scene

| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. JSON block inside `#lb`, reused swap | Office hook re-parses `#od` after `upd()` | No server change; one data path | ~600 KB re-fetched per change | Low | Low |
| B. New `/office.json` endpoint | Server whitelist + 1 path | Small polls | Token-server change; second data path | Medium | Medium |

- **Recommendation:** A.
- **Beats the runner-up because:** it touches no server code.
- **Would flip if:** live updates feel slow. The cheaper fix then is to whitelist `/three.min.js` (A10), not B.

### D4 — Which employees

| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. Last 24 h, newest 24 + managers | One `find -mmin -1440`, `head -24` | Shows recent history and live work; bounded | Old runs hidden | Low | Low |
| B. Only unfinished subagents | Filter `finished != true` | Small, "who is working now" | Room empty most of the time; no logs of finished work | Low | Low |

- **Recommendation:** A.
- **Beats the runner-up because:** finished employees' logs are what you inspect after a run.
- **Would flip if:** you only want a live "who is working now" view.

## Assumptions to confirm

- **A1 → Decision:** delete the old views (D1-B), user, 2026-12-01.
- **A2 → Decision:** 3D look only, user, 2026-12-01.
- **A13:** the Logs view is deleted with the others. Its exec-session events (headless child status, `HANDOFF:` line) move to the manager-desk panel of that session · basis: the office panel supersedes Logs, and child monitoring would otherwise be lost · if wrong: drop exec logs entirely (smaller T4a) · impact small
- **A15:** the manager label is `Execute` (headless child, from `exec/*.jsonl`) or `Chat` (everything else). A planning chat cannot be told apart from other chats without guessing, so the prototype's "Planning" label becomes "Chat" · if wrong: detect planning by the session having written a `feature-plan.md` · impact small
- **A16:** each room has 6 desks; a 7th concurrent employee in the same room shares a desk slot (`shortcut:` comment). Concurrency above 6 per role has not occurred in this repo's logs · if wrong: add a second desk block · impact small
- **A17:** a manager is ended after 30 min without transcript writes · if wrong: tune the constant · impact small
- **A18:** "từng cho riêng biệt" read as one enclosed room per role · if wrong: e.g. separate floors per role → re-plan the layout · impact small
- **A19:** the lounge holds finished employees for 10 min, capped at 6 per floor (option A; the alternatives were staying at the desk or staying forever) · if wrong: tune the constants or switch to stay-at-desk · impact small
- **A14:** static mode (`dashboard.sh > f.html`) stays as an office snapshot without logs · basis: CLI unchanged, A8 · if wrong: remove static mode · impact small
- **A3:** new third-party dependency three.js r149 (MIT), vendored · basis: D2 · if wrong: C (no lib) · impact **large** (former stop trigger: new dependency)
- **A4:** removing the implementer Opus escalation may raise a3 rejections; your cost goal accepts this · basis: request · if wrong: keep Opus on a3 only · impact small
- **A5:** no browser test; 3D, picking, swap persistence and the no-WebGL fallback are checked by hand at Finish · basis: no headless browser in the repo · if wrong: add Playwright (new dep) · impact small (former stop trigger: area partly without runnable tests)
- **A6 → Decision (user, 2026-12-01):** the original assumption was wrong, because `main` has no dashboard. `feat/workflow-dashboard` (17 commits) is unmerged and has no PR. The work runs on `feat/agent-office`, stacked on `feat/workflow-dashboard` (option A). The PR for `feat/agent-office` targets `feat/workflow-dashboard`, or is rebased onto `main` after that branch merges.
- **A7:** no `owner: human` task (lesson `plan-human-task-declined`); the manual checklist runs at Finish instead · impact small
- **A8:** per-employee logs only in `--serve`; the static file has no log text (existing privacy rule) · basis: commit 1c58c7f and the Logs view rule · if wrong: log text would be written into a file you might share · impact **large**
- **A9:** manager desk per session, 24 h window, 24-employee cap and text labels are unrequested defaults · if wrong: tune the constants · impact small
- **A10:** about 600 KB is re-fetched on each live change (localhost) · if wrong: whitelist `/three.min.js` in the server · impact small
- **A11 (revised):** additive change to the shared pricing code.
  - `run_summary` (`lib/pricing.jq`, also used by `hooks/log-subagent.sh` and `task-stats.sh`) gains `cw5m`, `cw1h` and `think`; `cost-report.sh` adds a transcript `id`. Existing fields and the markdown report stay identical (goldens).
  - The dashboard cache key already includes the mtime of `pricing.jq`.
  - This was out of scope before; O2b needs it.
  - Basis: `cw` currently sums 5m and 1h, and the run records have no transcript id.
  - If wrong: compute totals inside `build_office` instead (duplicate token logic).
  - Impact small.
- **A12:** T2 downloads from cdn.jsdelivr.net; if the headless child cannot reach it, T2 returns `blocked` and you place the file · impact small

## Unresolved disagreements
None. All three reviewers returned agree-with-changes; findings integrated.

## Open Questions / Risks

- **WebGL off** (VMs, remote desktops): the list fallback covers it.
- **Descriptions may contain prompt text:** they are shown locally and escaped. The same exposure already exists in the Logs view.
- **T4b** (3D JS) is the largest piece and has only manual verification of behaviour.

## Facts, Assumptions, Recommendations, Decisions

- **Facts:** see Existing System Context.
- **Assumptions:** A1–A12.
- **Recommendations:** D1-A, D2-A, D3-A, D4-A.
- **Decisions:** M1 intent stated by you; everything else is pending approval.

## Approval
Status: Approved (re-approved 2026-12-01, "Ok duyệt", for O8–O10; earlier revision note: O8 rooms + session lifecycle, O9 enclosed rooms + list + quiet lounge) · scope: M1 + O0–O10 · first approval: user, 2026-12-01 ("ok tôi duyệt plan này") for O0–O7; O8–O10 re-approved by the user, 2026-12-01 (O10 supersedes the O8/O9 room layout and the shared lounge) · branch decision A6 = stacked `feat/agent-office`
