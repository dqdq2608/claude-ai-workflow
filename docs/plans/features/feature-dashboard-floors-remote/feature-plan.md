# Dashboard floors and remote access — Feature Plan

Status: Approved · Prototype: agreed 2026-12-14 (`./prototype.html`) · Tasks: `./implementation-plan.md`

## What This Feature Does

**Original request (verbatim):** "hiện tại trên laptop thì tôi dùng tailscale và trên iphone thì dùng tailscale và terminus. Và số tầng thì cứ sửa theo A D E trước đi"

**Problem.** Every directory ever used with Claude Code becomes a floor, so idle and junk directories hide the active ones. Agents of parallel sessions in one project are mixed. "đang làm" also counts waiting agents. The subagent and session limits are shared by all projects, so a busy project can push out the others. `--serve` cannot be opened from another device.

**Actor.** One user, on the host machine, a laptop and an iPhone, connected through Tailscale.

**In scope, stated by the user**
- **A** — only floors active in the last 24 h by default, with a "Hiện tất cả" button.
- **D** — one floor per project; session label and session filter.
- **E** — separate "làm" and "chờ" counts; subagent/session limits per project.

**In scope, Main's interpretation**
- `--serve` can be opened from the laptop and iPhone through Tailscale. The user described their devices, not a mechanism.

**Added by Main, agreed by the user in the prototype review ("ok", 2026-12-14)**
- "dừng dở": an unfinished subagent silent for 30 minutes or more is neither working nor waiting.
- On a phone the list comes before the 3D scene.
- With a session filter on, avatars of other sessions are dimmed, not hidden.

**Non-goals:** B (merge subdirectories by git repo), C (one floor per session), `tailscale funnel` or any public access, the script changing the host's Tailscale configuration, a token that survives a restart, faster refreshes, remote viewing of the static file, the limit of 10 exec logs (`bin/dashboard.sh:47`).

**Acceptance criteria**
- **AC1** By default only floors with people in the 24 h window are listed and drawn; "Hiện tất cả (n)" shows all and "Chỉ tầng hoạt động (m)" goes back. Active floors come first, so floor numbers are the same in both modes until a live update changes which floors are active.
- **AC2** With no active floor the list shows the empty message and the show-all button.
- **AC3** Floor buttons and room headers show working and waiting separately.
- **AC4** A floor with ≥ 2 sessions has filter chips and a session tag on each row. A chip filters the list and the message feed, and dims other sessions' avatars.
- **AC5** Each project shows up to 24 newest subagents and 24 newest sessions, whatever the other projects do. A floor with more subagents says how many older ones are left out.
- **AC6** An unfinished subagent silent for ≥ 1800 s is "dừng dở" in list and panel and is in no count of working or waiting. In the scene they leave the desk while the page is open; someone already stalled when the page opens is not drawn.
- **AC7** With `--allow-host NAME` the server answers a request with that Host and the right token, but never one that came through Tailscale Funnel. Without the option, the same Hosts are accepted as today. The bind address stays 127.0.0.1.
- **AC8** Toggle, floor and session filter survive a live update.
- **AC9** On a narrow screen: list, scene, panel in that order, no horizontal page scroll, tap targets ≥ 44 px.

## Existing System Context

**Verified by reading the code**
- Floors: unique cwd values of `~/.claude/logs/workflow-version.log`, full history (`bin/dashboard.sh:22-27`).
- Limits: one global `head -z -n 24` for subagents, one for session transcripts, both within 24 h (`bin/dashboard.sh:95`, `:101`).
- `people` holds only subagents and sessions of the last 24 h, so "active" is `people.length > 0`; no new data is needed.
- Status: working < 120 s; a manager waits < 1800 s, then done (`bin/dashboard.sh:117`); an unfinished subagent waits for up to 24 h (`lib/dashboard.jq:38`).
- Every person has `sess`, every message has `session` (`lib/dashboard.jq:21-42`).
- List, scene and panel all index `D.floors` (`lib/dashboard.jq:195-214`, `:282`, `:337-344`).
- The server checks Host and token in one place (`lib/dashboard-server.py:18`) and binds 127.0.0.1 (`:23`).

**Measured on 2026-12-14**
- `./tests/dashboard.sh` 122 passed (7 s); `./tests/dashboard-serve.sh` 180 passed (39 s).
- Reading one subagent transcript (tail + 2 jq, simplified filter): about 19 ms. Busiest 24 h window on this machine: 61 subagents in 2 projects (37 and 24), so a limit of 24 per project reads 48.
- One render of 10 projects: 42 s without the cache, 17 s with it. With the cache, cost reports take 10.1 s for the 3 active projects (7.3 s for this one) and 5.3 s for the 7 idle ones. So a live refresh takes about 22 s here, not 5 s. This is existing behaviour.

**Tailscale** (docs kb/1242, kb/1312, kb/1153 and `ipn/ipnlocal/serve.go`, read through an agent; not tried on this host)
- `tailscale serve` proxies only to `http://127.0.0.1` and passes the client's original Host on (`r.Out.Host = r.In.Host`).
- `--bg` keeps the proxy on after the command ends and after a reboot, until turned off.
- Funnel traffic carries a `Tailscale-Funnel-Request` header that clients cannot set or remove (read in `serve.go` by the security reviewer; not tried).
- HTTPS needs MagicDNS and HTTPS certificates; the machine name then appears in a public certificate log. `--http=<port>` avoids that.
- User-run check: `tailscale serve status` → "No serve config".

**Gaps:** no `plan.md` or `docs/architecture.md` (no code map), no CI. `docs/images/*.png` show the old screen.

## Domain and Boundaries

| Element | Paths | Responsibility |
|---|---|---|
| Collector | `bin/dashboard.sh` (`build_office`) | find transcripts, apply limits, write office data |
| Renderer | `lib/dashboard.jq` `office_data` | status, redaction, `#od` JSON |
| Page JS | `lib/dashboard.jq` `js`, `scene`, `css` | floors shown, filter, list, panel, 3D |
| Server | `lib/dashboard-server.py` | Host + token check, two files |

Invariants: text reaches the page only through `#od` and `textContent`; redaction stays in `office_data`; a collector failure never fails the render; the token is never in argv or logs; the server never binds anything but 127.0.0.1.

## Impact Analysis

| Area | Current | Proposed | Impact/Risk |
|---|---|---|---|
| Office data | `{employees, managers, msgs, now}` | adds `more: {<project>: n}` | additive |
| Page data | floors `{project, people}`, `st` of 3 values | adds `more`; `st` may be `stalled` | all `st !== 'done'` uses need a check |
| Limits | 24 shared | 24 per project | more reads per tick: at most 24 × active projects |
| Server | 2 allowed Hosts | plus the names given | wider access only when asked |
| Rollback | — | revert the commits; no stored data changes | low |

## Proposed Design

```mermaid
sequenceDiagram
  participant Phone as Laptop / iPhone
  participant TS as tailscale serve (host)
  participant Srv as dashboard-server.py (127.0.0.1)
  participant Sh as dashboard.sh
  Sh->>Srv: start, allowed hosts in argv, token in env
  loop every 5 s
    Sh->>Sh: collect per project, render index.html + version.json
  end
  Phone->>TS: GET https://machine.tailnet.ts.net/?k=token
  TS->>Srv: same path, Host: machine.tailnet.ts.net
  Srv-->>Phone: 200 if not Funnel, Host is allowed and the token matches, else 403
```

- **Collector.** One `find` per transcript directory, sorted by time, first 24 kept; the number left out goes to `more`. File names stay NUL-delimited and are validated as today.
- **Status.** `office_data`: finished → done; < 120 s → working; < 1800 s → waiting; else stalled.
- **Page.** `office()` parses `#od` into `ALL` (active floors first, otherwise the original order) and calls `show()`. `show()` sets `D.floors` to the visible floors, so list, scene and panel keep sharing one index. `showAll`, the session filter and the floor name are JS state outside `#lb`.
- **Scene.** Stalled people leave their desk like finished ones, without the celebration. Dimming uses the existing `fade()`.
- **Server.** `--allow-host NAME[:PORT]` (repeatable) adds exact, case-insensitive Host values. A Funnel request is refused.
- **Failure.** An unreadable directory counts as empty. A wrong `--allow-host` value stops the start with exit 2. A Host that is not listed gets 403, as today.

## Architecture Review
Not performed: no boundary, dependency direction or data ownership changes.

## Data Store
None identified.

## Resource budget
- D1–D7: no new resources.
- D8 tokens: `cannot estimate` by the rule (fewer than 10 past tasks in the M classes). For orientation only, from the recomputed table in `docs/workflow-efficiency-2026-12-14.md`: $2.7 – 4.3 – 6.3 (p25 – p50 – p75) for 5 tasks including Main; two past UI plans cost 2.7× and 4.6× such a figure.

## Test Strategy

| AC | Test |
|---|---|
| AC1–AC4, AC6, AC8 | `tests/dashboard.sh`: page JS run in node against a small DOM stub |
| AC5 | `tests/dashboard-serve.sh`: two projects, one with 26 subagents; `tests/dashboard.sh` for the note |
| AC6 (data) | `tests/dashboard.sh`: renderer fixture at 119, 120, 1799, 1800 s |
| AC7 | `tests/dashboard-serve.sh`: Host matrix with and without the option, loopback-only check |
| AC9 | CSS greps; the look is checked by the user on the iPhone |

Performed by test-strategist (round 1); all findings accepted. No automated test: how dimming looks, the walk to the lounge, the iPhone layout and the real Tailscale path. `docs/dashboard.md` gets manual checklist lines for them. Without node the page tests are skipped with a note (node v22 is installed here).

## Key Design Decisions

### KD1 — Remote access
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| 1. SSH tunnel, docs only | `ssh -L` / Termius forwarding | no code | iOS may suspend Termius; a tunnel per device | XS | low |
| 2. `--allow-host` + `tailscale serve` | server stays on 127.0.0.1, Tailscale proxies | opens in Safari directly; off by default | one setup command on the host | S | a proxy left on keeps exposing port 8765 to the tailnet |
| 3. Bind the Tailscale IP | listen on 100.x | no proxy | server is on the network; fails when Tailscale is down | S | medium |
| 4. Bind 0.0.0.0 | listen everywhere | simplest | also on the local network, plain HTTP | XS | high |

- **Recommendation:** 2, with 1 documented as the no-setup way.
- **Beats the runner-up because:** it needs no app running on the iPhone (the user's devices: fact; iOS suspending Termius: assumption).
- **Would flip if:** the tailnet does not allow `serve`; then 1.

### KD2 — Showing only active floors
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| 1. Filter in the page | all floors in the data, JS shows active ones | the button works without a new render; static file too | idle projects still cost a report per tick | S | low |
| 2. Filter in the script | skip idle projects | faster ticks | the button needs a server call; static file cannot show all | M | medium |

- **Recommendation:** 1.
- **Beats the runner-up because:** "Hiện tất cả" must work in the static file too (fact: one page for both modes).
- **Would flip if:** refresh time matters more; idle projects cost 5.3 s of 17 s. Skipping only their cost report is possible later without changing the page (follow-up).

### KD3 — Limits per project
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| 1. 24 per project, no total limit | as requested | no project pushes out another | work grows with active projects | S | about 0.5 s more per busy project, by the measured 19 ms |
| 2. 24 per project + total limit | adds a cap | bounded | brings the pushing-out back | S | low |

- **Recommendation:** 1.
- **Beats the runner-up because:** the busiest measured day needs 48 reads, about 1–2 s (estimate from the measured 19 ms), small beside the 10 s of cost reports.
- **Would flip if:** more than about 8 busy projects run on one day.

### KD4 — HTTPS or HTTP inside the tailnet
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| 1. `tailscale serve 8765` | HTTPS at `https://machine.tailnet.ts.net` | no browser warning | machine name in a public certificate log; HTTPS must be enabled once | XS | low |
| 2. `tailscale serve --http=80 8765` | HTTP inside the encrypted tunnel | no certificate, nothing published | browser says "not secure"; the token could leak if the phone opens the page while off Tailscale | XS | low |

- **Recommendation:** 1, with 2 documented. The code supports both. Both run in the foreground by default; `--bg` is documented as a variant, because it stays on after the dashboard stops.
- **Beats the runner-up because:** no warnings on the iPhone.
- **Would flip if:** the machine name must not be public.

## Assumptions to confirm
- A1: Profile D/mvp/team=1 (inferred) · one git author in 90 days, no `plan.md`, no deploy job found · a stricter profile adds reviews · large
- A2: "xem được qua Tailscale" means opening the URL directly on the device · the user named the devices, not the mechanism · if a tunnel is enough, T2 is dropped · large
- A3: The new branch is stacked on `feat/scale-stage-profile`, because that branch is not in `main` and the running workflow may be read from this checkout · the PR base is then that branch until it is merged · large
- A4: "Active" means a subagent or session transcript changed in the last 24 h · same window as the existing data · another window changes one number · small
- A5: The limit of 10 exec logs stays global · the user named the limit of 24 · Execute managers beyond the 10 newest have no log lines · small
- A6: The token still changes on every start · current behaviour · the iPhone bookmark must be renewed after a restart · small
- A7: `docs/images/*.png` are not retaken · no browser in Execute · a line in the doc says they show the previous version · small
- A8: Clicking a dimmed avatar clears the session filter · the prototype did not show it · another rule changes one line · small
- A9: No new dependency, migration or breaking change · design above · — · small

## Unresolved disagreements
None. requirements-critic: agree-with-changes; security-reviewer: no critical or high finding; test-strategist: findings accepted. No second round was needed.

Accepted security findings of severity medium: S1 (project path in shell arithmetic) is in T1, S2 (Funnel by mistake) is in T2. The low findings are in T2 and T5.

## Open Questions / Risks
- A subagent running one command longer than 30 minutes is shown as "dừng dở" until its next log line. Accepted in the prototype review.
- Anyone with the full URL and access to the tailnet can read the logs until the dashboard restarts.
- Follow-up, not in this plan: a refresh takes about 22 s with 10 projects; most of it is the cost report of active projects.
- The manual Tailscale check needs the user's devices.

## Approval
Approved by the user on 2026-12-14 ("ok duyet"), scope T1–T5, after a summary in chat that named the remote access reading (A2), the stacked branch (A3), the inferred Profile (A1), the HTTPS certificate log, the slow refresh and the cost range.
