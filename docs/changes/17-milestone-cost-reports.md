# 17 — Cost report theo milestone, cost-estimate khi đổi stack (2026-11-19)

Từ lần `/cost-review` milestone 1 của một project thật (5 session, ~$22).

## Vấn đề
- `cost-report.sh` không tìm thấy transcript của project có `_` trong đường dẫn: report trống, phải dùng bản vá tạm.
- Đổi stack (bỏ Docker/deploy, chạy native) mà `/cost-estimate` không chạy; plan không có `Resource budget`.
- E2E của một task không chạy được (`caddy` bị allowlist chặn); 3 lượt review đều ghi "E2E not run", người dùng chạy tay 4 vòng.
- Một implementer chờ Docker build do Main chạy nền: ~18/45 lượt gọi là vòng chờ `Monitor`/`until`.
- Main tự sửa file đã có trong `files` của task nhưng bị hook `stack-change-detect` chặn, rồi bỏ qua thay đổi.
- reviewer và security-reviewer chạy test song song trên cùng DB test → 1 lần fail giả.
- Report luôn cộng dồn cả project; không có report riêng từng milestone, không so xu hướng giữa các milestone.

## Nguyên nhân
- Script mã hoá đường dẫn bằng `[/.]`, còn Claude Code đổi mọi ký tự không phải chữ/số thành `-`.
- Quy tắc gọi `/cost-estimate` chỉ nằm trong `feature-workflow`/`project-init`; lần lập lại plan là chat thường, không nạp skill nào. Điều kiện chỉ có "thêm" Docker/deps, không có "bỏ/thay". Mô tả skill kích hoạt theo cụm từ "đổi stack/tech".
- Lệnh `verify` không được đối chiếu với allowlist lúc lập plan.
- Harness chỉ báo job nền cho agent tạo ra nó.
- Hook chỉ tính `files` của task `in_progress`; Main không chuyển task về `in_progress` trước khi sửa.
- Không có tham số lọc session theo thời gian.

## Cách sửa
| Thay đổi | File |
|---|---|
| Mã hoá đường dẫn `[^A-Za-z0-9]` → `-`; fixture test có `_` | `bin/cost-report.sh`, `tests/cost-report.sh` |
| `/cost-estimate` khi thêm/bỏ/thay hạ tầng, cả khi lập lại plan và khi không nạp skill; D8 tokens luôn điền | `skills/feature-workflow/SKILL.md`, `CLAUDE.md` §7, `skills/cost-estimate/SKILL.md` |
| Task Phase 0 chuẩn bị môi trường khi `verify` cần stack chạy / lệnh bị chặn | `skills/feature-workflow/SKILL.md` |
| Không giao subagent phụ thuộc job nền của Main | `skills/feature-workflow/SKILL.md` |
| Hook chặn thì Main cũng dừng; đặt task `in_progress` trước khi tự sửa | `skills/feature-workflow/SKILL.md` |
| security-reviewer không chạy test suite | `agents/security-reviewer.md` |
| `--since/--until` (lọc theo lúc session bắt đầu + commit), dòng `_Range:` | `bin/cost-report.sh` |
| Finish ghi report milestone; milestone cuối ghi thêm report tổng | `skills/feature-workflow/SKILL.md` |
| `/cost-review` chế độ project: bảng xu hướng, nối commit workflow, kiểm tổng, tự tạo report thiếu ở cuối (không tạo ở giữa để khỏi đếm trùng) | `skills/cost-review/SKILL.md` |
| Giữ transcript 365 ngày (máy người dùng, không trong repo) | `~/.claude/settings.json` |

## Bằng chứng / kiểm tra
- `./tests/cost-report.sh` → `PASS: 39 assertions` (có `_` trong đường dẫn, `--since`, `--until`, thời gian sai, dòng `_Range:`).
- `./tests/stack-change-detect.sh` → `all passed`.
- Project thật: không cần bản vá; `--until` trước milestone 2 ra 5 session, ~$22.09; khoảng sau đó ra 0 session, exit 0.

## Chưa làm / rủi ro
- Các quy tắc mới (cost-estimate, môi trường, chế độ project, tự tạo report thiếu) là prose, chưa có test; kiểm ở milestone tới.
- Lọc theo lúc session bắt đầu: session kéo qua hai milestone tính trọn cho milestone đầu.
- Report tạo bù: phần lập plan trước commit đầu của file plan rơi vào milestone trước.
- Chưa có hook chặn khi bỏ qua `/cost-estimate`; thêm nếu lần đổi stack sau vẫn sót.
