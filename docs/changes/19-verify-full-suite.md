# 19 — Chạy full suite trong verify, review và phase gate (2026-12-17)

## Vấn đề
- Rework chiếm 55% chi phí Execute.
- Trong 66 finding review buộc phải làm lại (7 plan, `claude-ai-workflow` + `agent-city`, đếm 2026-12-17), 4/6 blocker là test mà `verify` của implementer không bắt được (agent-city):
  - `tests/test_ws.py:119`: phụ thuộc thời gian, chỉ fail khi chạy full suite.
  - `web/e2e/connect.spec.mjs:140`: `waitForTimeout(500)` cố định, flaky, là test của chính task.
  - `server/tests/test_store.py:157`: migration làm hỏng một test ngoài write-set.
  - `server/tests/test_device.py:85`: lời gọi trong test bị hỏng.

## Nguyên nhân
- Full suite chỉ chạy ở phase gate, sau khi các task đã `verified`.
- Lệnh chạy suite bị suy lại mỗi lần, đôi khi "not re-run".

## Cách sửa
| Thay đổi | File |
|---|---|
| Header `Suite` + `Suite baseline`, khi nào chạy suite, `Suite: legacy` | `skills/feature-workflow/SKILL.md`, `CLAUDE.md` |
| Implementer: verify 2 lần + Suite 1 lần; reviewer chạy lại suite | `agents/implementer.md`, `agents/reviewer.md` |
| Chọn lệnh Suite khi lập plan | `agents/test-strategist.md` |
| Quy tắc (f): bắt buộc header Suite và bằng chứng suite | `bin/docs-check.sh`, `tests/docs-check.sh` |
| Ghim câu chữ của các quy tắc | `tests/planning-policy.sh` |

Quyết định:
- D1-C: mỗi lần thử chạy verify ×2 + Suite ×1; Suite ×2 ở baseline và ở mỗi phase gate.
- D2-B: văn xuôi + docs-check (f) + ghim text, không thêm hook.
- D3-B: E2E cần live stack chỉ chạy ở phase gate (và trong `verify` của chính task).
- D4-B: plan cũ ghi `Suite: legacy`.

## Bằng chứng / kiểm tra
- Suite 18 script pass ×2 ở baseline (`688ccce`, ~2m25s/lần) và ×2 ở gate Phase 1 (`9e59266`).
- Commit: `5a4e1d6`, `9e59266`.

## Chưa làm / rủi ro
- Hành vi của agent chỉ được ghim bằng text; một số quy tắc chưa có ghim.
- Execute chạy lâu hơn.
- Nối suite bằng `&&` che các lỗi phía sau lỗi đầu tiên.
- Chưa có quy tắc cho lỗi flaky ngoài write-set khi reviewer chạy suite (hiện sẽ thành `rejected`).
- Output của phase gate dài đối với Main.
