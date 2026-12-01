# Agent Office — Implementation Plan
Plan: ./feature-plan.md · Status: Approved
Prototype: ./prototype.html (v7; the look and JS structure for T4a/T4b; its data is example data)
Branch: feat/agent-office (stacked on feat/workflow-dashboard; PR base = feat/workflow-dashboard)
Steps:

## Phase 1

### T1 — Implementer always on Sonnet (policy text + test)
- owner: implementer · status: verified
- depends_on: []
- files: [skills/feature-workflow/SKILL.md, agents/implementer.md, README.md, docs/rules.md, tests/model-policy.sh]
- risk: low → review: self
- model: sonnet
- acceptance:
  - **M1:** no `model: opus` for `implementer` at `SKILL.md:141,155,157,172,234`, `implementer.md:3`, `README.md:21` or `docs/rules.md:26`.
  - The template says `model: sonnet`.
  - The reviewer/security-reviewer Opus rule for Core Domain/high-risk is kept.
  - `tests/model-policy.sh` fails if:
    - an implementer-opus phrase remains (`only attempt 2`, `opus on attempt`, `opus ở lần`, `a3 runs on .model: opus`, `docs-sync.*opus`);
    - "implementer always runs on sonnet" or the reviewer Opus rule is missing.
- verify: `./tests/model-policy.sh`
- attempts: 1/3
- findings: —
- evidence: `./tests/model-policy.sh` → OK; `./tests/docs-check.sh` → all passed. Also fixed `docs/rules.md:4` ("Lần 3 chạy Opus"), which the grep patterns miss.

### T2 — Vendor three.js r149
- owner: implementer · status: verified
- depends_on: []
- files: [lib/vendor/three.min.js, lib/vendor/three.LICENSE, lib/vendor/SHA256SUMS, .gitleaks.toml (added at Checkpoint C, user option B)]
- risk: high (third-party code inlined into a token-protected page) → review: reviewer
- model: sonnet
- acceptance:
  - **Download:** `https://cdn.jsdelivr.net/npm/three@0.149.0/build/three.min.js` and `.../three@0.149.0/LICENSE`, downloaded unmodified.
  - **Checks:**
    - `SHA256SUMS` covers both files;
    - the file contains `const e="149"` and `REVISION=e` (the minified form of r149);
    - it does not contain `</script`.
  - **Report:** size and sha256, recorded as evidence.
  - **Blocked path:** if the network is blocked, return `blocked` (A12).
- verify: `sha256sum -c lib/vendor/SHA256SUMS`
- attempts: 1/3
- findings: F1 [minor] lib/vendor/three.min.js:1 — the literal `REVISION="149"` is absent: the minified build has `const e="149"` … `t.REVISION=e`. The file is r149 (banner, export, sha matches a fresh upstream download) · class: acceptance wording · status: resolved (no file change)
- evidence: `sha256sum -c lib/vendor/SHA256SUMS` → both OK. three.min.js 608081 B, sha256 8a5f7249…5a2271; three.LICENSE 1081 B, sha256 852e0e86…1d271d; `</script` 0 matches; reviewer re-downloaded both files, byte-identical.

### T3 — Office data in dashboard.sh
- owner: implementer · status: verified
- depends_on: []
- files: [bin/dashboard.sh, tests/dashboard-serve.sh, lib/pricing.jq, bin/cost-report.sh, tests/cost-report.sh]
- risk: high (reads untrusted transcript text) → review: reviewer+security
- model: sonnet
- acceptance:
  - **Token totals (O2b):**
    - `run_summary` adds `cw5m`, `cw1h` and `think` per run record:
      - `cw5m` = Σ `cache_creation.ephemeral_5m_input_tokens // cache_creation_input_tokens // 0`;
      - `cw1h` = Σ `ephemeral_1h_input_tokens // 0`, using the same rules as `msg_cost`;
      - `think` = Σ `output_tokens_details.thinking_tokens // 0`.
    - `summ_raw` adds `id` = transcript basename without `.jsonl`.
    - Existing fields and the markdown report are unchanged: the goldens in `tests/golden/` must still pass.
    - `tests/cost-report.sh` asserts that the new fields in `--json` match a fixture with known 5m/1h/thinking values.
  - **Finish data (O2d):** `run_summary` also adds `tools` (= `$uses | length`).
  - **Per-event timing (O2c):** `build_office` emits per event:
    - `at` (line `.timestamp`);
    - `d` (seconds):
      - `tool_use`: the matching `tool_result` line's timestamp (same `tool_use_id`) minus `at`;
      - text: `at` minus the previous line's timestamp;
      - `null` when there is no result yet;
      - `-1` when the pair is outside the tail.
  - **Managers (O8):**
    - one record per session that has employees or a main transcript in the window: `{session, kind: execute|chat, mt, status}`;
    - `kind = execute` when the session id is one of the `exec/*.jsonl` basenames;
    - `status`: working if `mt` < 120 s, waiting if < 30 min, else `done` (ended);
    - totals come from the main run record (`agent == "main"`, same session).
  - **Communication (O7):**
    - for each session that has employees, also tail (64 KB) its main transcript `<session>.jsonl`;
    - emit `msgs`: `{at, from, to, kind: task|send|report, text}`:
      - `task`: `Agent` `tool_use` (`.id`, `.input.description`), linked to the employee whose `meta.toolUseId` matches;
      - `send`: `SendMessage` `tool_use` (`.input.to`, summary text);
      - `report`: `tool_result` for that id or `[Subagent hand-back]`, with its verdict word;
    - never the prompt body or `.command`; raw text, redacted in jq;
    - **test:** fixture main + subagent with a matching `toolUseId` → one `task` and one `report` message.
  - **Final report (O2d):** `build_office` emits `fin` = the last assistant text (raw, redacted later), only when `finished`.
  - **Per-event usage:** `evjq` adds `u` (`in`, `out`, `think`, `cr`, `cw5m`, `cw1h` from `.message.usage`) and `mid` (`.message.id`) to each assistant event. Claude Code writes one line per content block with the same id, so the view shows usage once per `mid`.
  - **Collection:**
    - `build_office` runs in both modes;
    - one `find <encoded dirs> -maxdepth 3 -path '*/subagents/agent-*.jsonl' -mmin -1440 -printf '%T@\t%p\n' | sort -rn | head -24`;
    - project dir encoding identical to `cost-report.sh:20`, with a one-line comment pointing there.
  - **Per file:** one jq produces `{project, session, id, type, desc, model, finished, mt, ev}`:
    - `ev` comes from `tail -c 65536` through the existing `evjq` (never `.command`);
    - last 40 events;
    - only in `--serve`, else `[]`;
    - raw text (redaction stays in jq).
  - **Failure handling:** a corrupt meta, a truncated first line or an unreadable file is skipped and never fails render.
  - **Output:** passed to jq as `--slurpfile office`.
  - **`tests/dashboard-serve.sh` fixtures and asserts:**
    - working (mtime now-10 s), waiting (now-300 s) and done (`finished:true`) all present;
    - a 25 h-old file is absent;
    - 26 files → 24 shown;
    - a corrupt meta is skipped;
    - a Bash `.input.command` value is absent;
    - a token value is redacted;
    - 50 events → 40, newest first.
- verify: `./tests/dashboard-serve.sh` and `./tests/cost-report.sh`
- attempts: 2/3
- findings:
  - F1 [blocker] bin/dashboard.sh:70 — the build_office find|sort|head|while pipeline under set -e: an unreadable subagents dir → static render rc=1, empty page · class: error handling (set -e in collection pipelines) · status: resolved
  - F2 [major] bin/dashboard.sh:110 — SendMessage without `.input.summary` falls back to `.input.message[0:80]` (the body) · class: data exposure / acceptance · status: resolved
  - F3 [minor] bin/dashboard.sh:86 — the previous timestamp is computed O(n²) per event over the whole tail · class: performance · status: resolved
  - F4 [minor] bin/dashboard.sh:98-104 — the manager loop re-parses office-emp.jsonl 2–3× per session · class: performance · status: resolved
  - S1 [medium] bin/dashboard.sh:69,75,94 — find output is newline-split; a crafted filename injects a `t` into `$((…))` (bash subscript cmd exec) or an arbitrary `f` · class: shell injection via filenames · status: resolved
  - S2 [low] bin/dashboard.sh:132 — DASH_OFFICE_OUT uses a predictable `.tmp` via cp, no umask in static mode · class: unsafe temp file · status: resolved
  - S4 [info] bin/dashboard.sh:77 — meta.json read via --slurpfile with no size cap (own ~/.claude only) · status: follow-up
  - S3 [low] bin/dashboard.sh:84 — fin/desc/msgs text is emitted in static mode (unrendered today) · class: data exposure (static) · status: follow-up → T4a must redact via lgt and gate raw-log text per line 7's promise
- evidence: a2 — `./tests/dashboard-serve.sh` → 187 checks passed (3 runs); `./tests/cost-report.sh` → PASS 70 assertions; `./tests/dashboard.sh` → 78 passed. reviewer + security-reviewer (opus) verified. Office shape `{employees:[{project,session,id,type,desc,model,finished,mt,fin,ev:[{t,tid?,u,mid,at,d}]}], managers:[{project,session,kind,mt,status}], msgs:[{session,at,from,to,kind,text}]}`; `DASH_OFFICE_OUT` writes a copy; summ cache key bumped to v2.

## Phase 2

### T4a — Office page replaces all views: data, roster, right panel (no 3D)
- owner: implementer · status: verified
- depends_on: [T3]
- files: [lib/dashboard.jq, bin/dashboard.sh, tests/dashboard.sh, tests/dashboard-serve.sh, README.md, docs/cost.md]
- risk: high (untrusted text into HTML/JSON/JS; large deletion) → review: reviewer+security
- model: sonnet
- acceptance:
  - **O0 removal:**
    - delete the nav, hash routing, `<select>`, KPI cards, the panels Overview, Cost, Convergence, Outcomes, Tasks, Health, Prices and Logs, preview/print mode, report links, and the jq code only they used;
    - `bin/dashboard.sh` drops the inputs `bench.tsv`, `tasks.tsv`, `*.err`, links and plans;
    - it keeps `cost-report.sh --json`, `build_logs` exec events (for the manager panels, A13), the CLI flags, the server and the version poll.
  - **Tests:** rewrite the `tests/dashboard.sh` and `tests/dashboard-serve.sh` asserts that targeted deleted views. Keep the asserts for security, token, cache and server behaviour.
  - **Docs:** `README.md:49,64` and `docs/cost.md:76` (plus the `:80` wording about "giữ project đã chọn") describe the office page.
  - **Manager panels:** a manager desk per session; its panel shows that session's exec events and `HANDOFF:` status when the session is in `exec/*.jsonl`.
  - **Employee list (O9):**
    - left column with floor tabs and groups per room (Quản lý, Planning, Implement, Review). Each group lists its active employees, then its own collapsible `Đã xong (n)` (O10);
    - `<button>` rows with `aria-pressed` and `aria-label`;
    - the open/closed state and the scroll position survive swaps;
    - responsive breakpoints at 1200 px and 720 px, as in prototype v6;
    - replaces the pill roster.
  - **Look:** follows the prototype (https://claude.ai/artifact/FJuX1P2F4NV7ziQpyHAdWD): header with a status legend, stage on the left with a button roster at the bottom, panel on the right (stacked at < 860 px).
  - **Data block:**
    - only `<script type=application/json id=od>` sits inside `#lb`;
    - the canvas host, the `<button>` roster and the right panel sit outside `#lb`.
  - **Escaping:**
    - new `lgt` = `strip | .[:2200] | redact | .[:200]` (no `esc`) for events;
    - descriptions are raw;
    - the block is `tojson | gsub("<"; "\\u003c")`.
  - **JS:** an `office()` hook reads `#od`, renders the list and opens the panel. It uses `textContent` only, never `innerHTML`. `upd()` calls it after each swap and keeps the selection by id. Esc closes the panel and returns focus.
  - **Panel content:**
    - type, desc, model, status as text;
    - $ and a token grid (Input, Output with thinking, Cache read, Cache write 5m, Cache write 1h, Total) from the run record joined **by transcript `id`** (exact; for a manager, the main run of that session);
    - each log line shows its start time and step duration (`⏱`), `đang chạy` plus a live timer when `d` is null, `—` when `d` is -1;
    - finished → a **Kết quả** card on top: verdict, `fin` through `lgt` capped at 400, total $, total time (`dur`), finished at, started at, `calls`, `tools`. Running → `bắt đầu · đã chạy <live> · $ đến giờ · lượt API`;
    - each log line carries its message's usage (`in · out (think) · cr · cw5m · cw1h`, zero cache kinds omitted), shown once per `mid`;
    - events in serve mode;
    - in static mode, the hint `chạy bin/dashboard.sh --serve để xem log`.
  - **`tests/dashboard.sh` asserts:**
    - no `<nav`, `data-view=`, `<select id=sel>`, `Total $` or `window.print` remain;
    - the stage, roster and panel elements are present;
    - the `id=od` block is extracted and parses with jq;
    - the descriptions `</script><img onerror=x>` and `<!--<script` are not raw in the page;
    - the hint is present;
    - fixture event text is absent in static mode;
    - `<button` list and the `Escape` handler are present;
    - no `innerHTML` in the office JS;
    - two runs with the same desc show their own token totals (id join);
    - a fixture event's usage line renders once per `mid`;
    - no external ref.
- verify: `./tests/dashboard.sh`
- attempts: 2/3
- findings:
  - F1 [major] lib/dashboard.jq:90 — an extra `@media(max-width:860px)` stacks list+panel at 720–860 px; O9/prototype v6 have only the 1200 and 720 breakpoints (share a row below 1200, stack below 720) · class: acceptance/layout · status: resolved
  - S1 [low] lib/dashboard.jq:37 — desc/type/model/project reach #od unredacted, also in static (a token in a description lands in a shared HTML file) · class: data exposure (unredacted short fields) · status: resolved (project paths stay unredacted: the user's own dirs, needed for floor matching; both reviewers accepted)
  - F2 [info] the static page reveals local project paths (username) when shared · status: follow-up
  - F3 [info] manager log lines (exec events) carry no timestamp → time/duration show `—` · status: follow-up
- evidence: a2 — `./tests/dashboard.sh` → 86 passed; dashboard-serve 180 passed; cost-report 70 passed; docs-check passed. reviewer + security-reviewer (opus) verified. Static mode: `fin` null and `ev` [] (S3 of T3 resolved). The live swap now copies only #od's textContent via DOMParser (no innerHTML). #od shape `{live, floors:[{project, people:[{id,mgr,sess,kind?,type,desc,model,st,end,r,verdict?,fin,ev}]}], msgs}`; ROOMS/roomOf/office() are global for T4b.

## Phase 3

### T4b — 3D scene with three.js
- owner: implementer · status: verified (a1 was blocked: needed `tests/dashboard-serve.sh` — static-no-polling greps `fetch(` incl. three.min.js; nopy-static `| grep -q` SIGPIPE on a 640 KB page → Checkpoint C → user chose A: add it, test-only fix of those 2 asserts)
- depends_on: [T2, T4a]
- files: [lib/dashboard.jq, bin/dashboard.sh, tests/dashboard.sh, tests/dashboard-serve.sh (added at Checkpoint C, user option A; test-only, 2 asserts)]
- risk: high (inlines third-party JS into the token page) → review: reviewer
- model: sonnet
- acceptance:
  - **Inlining:** `bin/dashboard.sh` passes `--rawfile three "$lib/vendor/three.min.js"`, and the page inlines it once in a `<script>` outside `#lb`.
  - **Scene:**
    - built from primitives: room, desks grouped by project, a capsule avatar coloured by type, a beacon (working bobs, waiting amber, done green) and a `fillText` sprite label;
    - a manager desk per session;
    - hand-written drag-orbit and wheel zoom.
  - **Floors and movement (O6), as in prototype v3:**
    - one floor per project, stacked; floor picker; camera eases to the chosen floor; floors above hidden, floors below faded;
    - picking and the roster cover the current floor only;
    - new employee: elevator → aisle → desk;
    - on `done`: jump/spin about 1.4 s → walk to the lounge; on load, finished employees start in the lounge;
    - the label of a finished employee shows `✓ $ · time`;
    - reduced motion disables jumps and bobbing.
  - **Spaced rooms with their own lounges (O10), as in prototype v7 (supersedes the O8/O9 layout below where they differ):**
    - 2×2 separate rooms around a cross corridor, low walls, door facing the corridor;
    - each room has 6 desks and its own lounge (6 spots, cap 6, 10 min);
    - routes: seat → beside the desk → room lane → door → corridor → elevator.
  - **Enclosed rooms and quiet lounge (O9), as in prototype v6:**
    - glass front walls with doors; routes go through the door;
    - the lounge stays 10 min (constant), capped at 6 per floor (earliest finisher leaves);
    - employees finished > 10 min ago are not built in 3D on load;
    - an ended manager rests, then walks to the lounge without celebrating.
  - **Rooms (O8), as in prototype v5:**
    - Planning, Implement and Review rooms along the back, each with a rug colour, a sign and low partitions; Quản lý (front-left) and Khu nghỉ (front-right);
    - room by agent type, per the feature-plan O8 table; unknown types go to Planning;
    - 6 desk slots per room (`shortcut:` comment on overflow);
    - walking route steps out beside the desk;
    - an ended manager walks to the lounge;
    - the roster button shows the room name.
  - **Communication (O7), as in prototype v4:**
    - envelope arc with a dashed trail (blue task, green report), speech bubbles at both ends, and a "Giao tiếp" feed of the last 6 messages;
    - log lines at both ends;
    - only messages with `at` newer than the previous data version animate.
  - **Picking:** a raycast click selects the same employee as its button.
  - **Swap behaviour:** the office hook adds, updates or removes meshes by id; it never recreates the renderer.
  - **No WebGL:** the canvas is hidden and the list remains.
  - **`tests/dashboard.sh` asserts:**
    - every inline `<script>` that is not JSON, extracted from the page, passes `node --check` (skipped with a note if `node` is missing; node v22 is installed here);
    - the three.js banner is present once;
    - `new THREE.WebGLRenderer` appears once;
    - the WebGL-failure branch exists;
    - no external ref.
  - **Manual Finish checklist (feature-plan):** camera, picking, swap persistence, no-WebGL fallback.
- verify: `./tests/dashboard.sh`
- attempts: 2/3
- findings:
  - F1 [blocker] lib/dashboard.jq:323 — O7 "log lines at both ends" missing: renderPanel shows only p.ev; msgs never become `→ <to>: text` / `← <from>: text` lines (prototype.html:540-541); no test · class: acceptance item not implemented · status: resolved (labels `★ Execute|Chat giao` via nm() instead of the prototype's literal `★ main giao`)
  - F2 [minor] tests/dashboard-serve.sh:73 — a third assert (`live-js`) was also moved from a pipe to a file: same SIGPIPE fix, equally strict. Main's packet asked to audit and fix such pipes · status: resolved (in packet scope)
  - F3 [minor] lib/dashboard.jq:229 — done-while-walking starts the lounge route from the seat (cuts through walls); a pinch→one-finger orbit jump · class: cosmetic animation · status: follow-up
- evidence: a2 — `./tests/dashboard.sh` → 122 passed (incl. node --check of inline scripts, msgLines node test); dashboard-serve 180 passed; reviewer (opus) verified. Inlined three.js byte-identical to lib/vendor (cmp); one renderer; swap by id; WebGL try/catch fallback. Manual browser checklist (camera, picking, swap persistence, no-WebGL fallback) not yet done: user, at Finish.

## Phase gate log
Each gate is a literal call, no loop: `./tests/model-policy.sh`, `./tests/dashboard.sh`, `./tests/dashboard-serve.sh`, `./tests/docs-check.sh`.
- Phase 1: model-policy OK · dashboard 78 passed · dashboard-serve 187 passed · docs-check all passed · cost-report 70 passed (working tree incl. uncommitted T2). T2 commit blocked by gitleaks (false positive `shadow_pass.value=` in three.min.js) → Checkpoint C → user chose B: `.gitleaks.toml` extends `hooks/gitleaks.toml` and allowlists `^lib/vendor/`.
- Phase 2: model-policy OK · dashboard 86 passed · dashboard-serve 180 passed · docs-check all passed · cost-report 70 passed.
- Phase 3: model-policy OK · dashboard 122 passed · dashboard-serve 180 passed · docs-check all passed · cost-report 70 passed · `sha256sum -c lib/vendor/SHA256SUMS` OK.
