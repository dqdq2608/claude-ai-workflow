# 14 — Chỉ số kết quả, benchmark và commit theo task (2026-11-17)

## Vấn đề
Cost report chỉ cho biết tốn bao nhiêu, không cho biết workflow mới có làm ra nhiều việc đúng hơn không. Execute không để lại commit theo task nên không có đơn vị công việc để chia chi phí. Không có cách đo có kiểm soát: mỗi project có khối lượng việc khác nhau.

## Nguyên nhân
- Không có quy tắc commit/push theo vai trò, nên lịch sử git không ghi task, số lần thử, kiểu review hay session.
- Report chỉ đọc transcript, không đọc git của project.
- Không có bộ task cố định để chạy lại trên từng phiên bản workflow.

## Cách sửa
| Thay đổi | File |
|---|---|
| Chính sách commit/push/PR theo vai trò: session con commit từng task `verified` với 5 trailer (`Task`, `Attempts`, `Review`, `Plan`, `Session`), push sau phase gate, hỏi "Open a PR?" ở Finish; subagent không commit | `CLAUDE.md`, `skills/feature-workflow/SKILL.md`, `agents/implementer.md` |
| `git-guard` chặn `git add -A/--all/-u/.` và `git commit -a/-am/--all` | `hooks/git-guard.sh`, `tests/git-guard.sh` |
| Report thêm cột Attempt/Verdict cho từng lượt chạy và mục **Outcomes by workflow version** (N, L, C, Cn, FPA, R, M, E, T + verdict tham khảo); verdict đọc cả tin nhắn `SubagentHandback` | `bin/cost-report.sh`, `lib/pricing.jq`, `lib/report.jq`, `tests/cost-report.sh` |
| `benchmark.sh run/compare` với 3 task mẫu (`small`, `medium`, `bugfix`); lưu artifact từng lần chạy | `bin/benchmark.sh`, `bench/tasks/**`, `tests/benchmark.sh`, `tests/bench-ref/**` |
| `cost-review` và README mô tả chỉ số, quy tắc, benchmark, commit flow | `skills/cost-review/SKILL.md`, `README.md` |

## Bằng chứng / kiểm tra
- `./tests/git-guard.sh`, `./tests/cost-report.sh` (29 assertion) và `./tests/benchmark.sh` đều pass.
- Chạy benchmark thật lần 4 (`run --reps 1 small`): `pass=1`, 1 commit có đủ 5 trailer, đã push, khoảng $0.85. Ba lần đầu thất bại và chỉ ra ba lỗi của chính benchmark: prompt Stage 2 diễn đạt lại thay vì dùng prompt thật của parent, rewrite `Status` bỏ sót dòng `Plan: … · Status:`, và task học tập (`owner: human`) chưa được từ chối nên session con dừng chờ.
- Review độc lập (Opus) bắt được lỗi lớn của report: verdict chỉ đọc khối `text` nên ra `-` với dữ liệu thật, vì subagent báo kết quả qua `SubagentHandback`.

## Chưa làm / rủi ro
- Verdict trong report chỉ tham khảo; squash-merge làm mất trailer, task bị bỏ làm FPA lệch.
- Verdict lấy từ khoá đầu tiên trong báo cáo cuối, nên chữ trong văn xuôi có thể gây nhầm; nên ưu tiên dòng `status:`/`verdict:`.
- `git-guard` chỉ kiểm tra lần gọi đầu của `git add`/`git commit` trong một lệnh ghép, chưa chặn `add --update` hoặc `-fA`, và chặn nhầm `commit -m"…-a…"`.
- Chỉ chạy benchmark thật cho `small`; `medium` và `bugfix` mới qua test với repo mẫu. Nhãn `+dirty` xuất hiện khi còn file untracked.
- Chưa có hook ép trailer; nếu session con bỏ trailer thì cân nhắc kiểm tra bằng máy.
- Chưa thêm dòng vào bảng `docs/changes/README.md`.
