# Quy tắc thực thi

## Vòng đời task
`pending → in_progress → completed → verified | rejected`, thêm trạng thái `blocked`. Task bị `rejected` được làm tối đa 3 lần và 1 lần triage, sau đó Claude hỏi bạn. Sau lần reject thứ 2 (chỉ task `review: reviewer…`), Main chạy triage cùng `requirements-critic` và gắn nhãn từng finding `packet | out-of-acceptance | plan-change | real-defect`; chỉ `plan-change` được chuyển cho bạn (kèm đề xuất), còn lại tự xử lý. Lần 3 chạy Opus; re-review chỉ kiểm finding cũ, regression và acceptance, finding mới không chặn thành `follow-up` (liệt kê ở Finish).

## Khi nào bắt buộc review độc lập
Task chạm vào một trong các mảng sau: auth/authz, tiền/thanh toán, migration hoặc xoá dữ liệu, public API/event contract, concurrency/transaction, input hoặc dữ liệu nhạy cảm, hoặc module được gắn nhãn Core Domain.

Gắn nhãn Core Domain bằng một dòng trong `CLAUDE.md` của project:
```markdown
Core Domain: src/billing, src/auth
```

## Quy tắc song song
- Mỗi task khai báo `files:`. Hai task chỉ chạy song song khi danh sách file không trùng nhau.
- Lockfile, manifest, migration, registry và config chung luôn chạy tuần tự.
- Implementer cần sửa file ngoài `files:` thì task chuyển sang `blocked` và Claude hỏi bạn.

## Mẫu task trong `implementation-plan.md`
```markdown
### T3 — Add refund endpoint
- owner: implementer | human · status: pending
- depends_on: [T1, T2]
- files: [src/billing/refund.ts, tests/billing/refund.test.ts]
- risk: high (money) → review: reviewer
- model: sonnet (opus on attempt 2 of a high-risk task and on attempt 3)
- acceptance: <tiêu chí kiểm chứng được>
- verify: `npm test -- billing/refund`
- attempts: 0/3
- evidence: —
- findings: —
```

## Commit, push và PR

Trong Execute, session con commit từng task sau khi `verified` (Conventional Commits, chỉ stage file của task + `implementation-plan.md`, trailer `Task`, `Attempts`, `Review`, `Plan`, `Session`) và push nhánh sau mỗi phase gate, không hỏi. Cuối cùng session con kết thúc bằng `HANDOFF: done` và câu hỏi "Open a PR?"; bạn đồng ý thì nó chạy `gh pr create`. Sau khi tạo PR, Main theo dõi CI (`bin/pr-status.sh watch`) và tự sửa lỗi CI/conflict trong phạm vi file của PR, tối đa 2 lần rồi hỏi bạn; sau rebase được `git push --force-with-lease` lên nhánh của chính session. Khi Finish, Main cập nhật roadmap `plan.md` và liệt kê thay đổi trong báo cáo. Không agent nào merge hay push vào `main`. Subagent không bao giờ commit/push. `git-guard.sh` chặn `git add -A|--all|-u|.` và `git commit -a` (xem [hooks-sandbox.md](hooks-sandbox.md)).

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

## Lưu ý

- `implementer` dùng nvim diff tools (`nvim_edit_with_diff`, `nvim_write_with_diff`) khi phiên có MCP server cung cấp chúng; nếu không có thì dùng Edit/Write.
- `reviewer` có Bash để chạy test. Việc cấm sửa file chỉ nằm trong prompt, chưa có hook nào chặn.
- Subagent không tự spawn subagent, nên mọi điều phối đều do Main Agent làm.
