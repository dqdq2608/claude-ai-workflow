# 07 — Giảm chi phí, tăng tự chủ, sandbox (2026-11-15)

## Vấn đề
1. **Chi phí:** `/cost-review` trên word2vec (1 session, planning + 3 milestone): tổng ~$14.03; Main (Opus) $8.42 = 60%; implementer $4.86; reviewer $0.47.
2. **Không có sandbox:** mọi agent chạy thẳng với quyền user, đọc/ghi được toàn bộ `~` (kể cả `~/.ssh`), mạng không giới hạn. Lớp chặn duy nhất là auto mode, allowlist của lean-ctx và quy tắc trong prompt.
3. **Lỗi lặp lại** không được ghi lại ở đâu để lần sau tránh.
4. **Làm tiếp sau khi tắt session** phải tự chỉ đường dẫn plan.

## Nguyên nhân (từ transcript word2vec)
- Context của Main tăng từ ~50k lên ~245k token vì planning và cả 3 milestone chạy trong 1 session; trung bình mỗi lần gọi đọc lại ~146k token cache.
- 36 lượt của Main chỉ để báo tiến độ (không gọi tool), mỗi lượt đọc lại toàn bộ context trên Opus.
- Main tự làm việc khám phá: 70 lệnh Bash (tìm dataset qua `curl`, sửa code, chạy verify) thay vì giao cho agent rẻ hơn.
- implementer M2-T4 (Opus, $1.57) bị reviewer rejected lần 1 nên tốn gấp đôi: Opus không bảo đảm làm đúng ngay.
- Implementer tự đọc lại file plan dù task packet đã có (M2-T4 `grep` plan.md và implementation-plan.md).

## Cách sửa
| Thay đổi | File |
|---|---|
| implementer luôn Sonnet; Opus chỉ ở lần thử 2 của task high-risk bị rejected | `agents/implementer.md`, `feature-workflow` |
| reviewer / security-reviewer dùng Opus cho Core Domain / high-risk | `feature-workflow` |
| Explore ban đầu giao cho `Explore` chạy Haiku; Main tự đọc lại file quan trọng trước khi quyết định | `feature-workflow` |
| Sau khi duyệt plan: `/clear` → `/model sonnet` → `tiếp tục`; sau mỗi milestone: `/clear` → `tiếp tục` | `feature-workflow`, `project-init` |
| Hook `SessionStart` `hooks/active-plan.sh`: chèn 1 dòng chỉ plan đang `Approved`/`In Progress` | `hooks/`, `settings.json` |
| Báo tiến độ 1–2 dòng mỗi lần | `feature-workflow` |
| Task packet tự đủ, kèm file cần đọc và Known pitfalls; implementer không đọc file plan | `feature-workflow`, `agents/implementer.md` |
| Sổ lỗi `~/.claude/lessons.md` + thang nâng cấp: 1 lần → `learning.md`; ≥2 lần/project → `## Known pitfalls` trong `CLAUDE.md` project; ≥2 project → đề xuất diff workflow; kiểm tra được bằng máy → hook/test | `feature-workflow` Finish |
| `/cost-review` so sánh với report lần trước | `skills/cost-review` |
| Sandbox theo project: `project-init` đề xuất `.claude/settings.json` với domain riêng | `project-init`, README |

Ước tính tiết kiệm trên khối lượng như word2vec: **~30–40%** (~$4–5.5 trên $14). Các mục chồng lấn nhau nên không cộng thẳng. Chưa đo.

## Sandbox: các lỗi gặp khi bật trên word2vec (Ubuntu 24.04)
1. `⚠ Sandbox disabled: ... socat not installed` → Claude Code **vẫn chạy nhưng không có sandbox**. Sửa: `apt install socat`.
2. Vẫn không có tác dụng (domain ngoài danh sách trả về 200, ghi được file trong `~`) vì `kernel.apparmor_restrict_unprivileged_userns = 1` và không có AppArmor profile cho `bwrap`. Sửa: thêm `/etc/apparmor.d/bwrap` cho phép `userns` rồi `apparmor_parser -r`. Chọn cách này thay vì tắt hạn chế cho toàn máy.
3. Lệnh test đầu tiên sai: `--allowedTools` nhận nhiều giá trị nên nuốt mất chuỗi prompt. Sửa: đặt prompt trước, `--allowedTools` cuối.

## Bằng chứng / kiểm tra
Test qua `claude -p --model haiku` trong word2vec sau khi sửa:

| Kiểm tra | Kết quả |
|---|---|
| `huggingface.co` (có trong danh sách) | 200 ✅ |
| `example.com` (không có) | `deny network-outbound example.com:443` ✅ |
| Ghi `~/sandbox-write-test` | `Read-only file system` ✅ |
| Ghi trong project | ok ✅ |
| Hook `SessionStart` | `Active plan(s): docs/plans/features/feature-web-ui/implementation-plan.md` ✅ |
| `nvidia-smi` | Bị allowlist của lean-ctx chặn (không phải sandbox) → **GPU trong sandbox chưa kiểm tra** |
| pytest nhanh | Lỗi collection do code feature-web-ui đang làm dở (`create_app` chưa có), không liên quan sandbox |

## Chưa làm / rủi ro
- Sandbox mới bật cho word2vec; chưa chuyển phần chung lên `~/.claude/settings.json`. Chưa xác minh `allowedDomains` của project được cộng thêm hay thay thế danh sách global.
- GPU (`/dev/nvidia*`) và `git push` qua SSH trong sandbox chưa test.
- Main chạy Sonnet khi Execute có thể quyết định kém hơn ở Checkpoint C và các task `review: self`; nếu thấy lọt lỗi thì quay lại Opus.
- Mức tiết kiệm cần xác nhận bằng `/cost-review` sau feature tiếp theo.
