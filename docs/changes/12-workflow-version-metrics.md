# 12 — So sánh chi phí theo phiên bản workflow (2026-11-15)

## Vấn đề
Cost report cộng dồn mọi session của project và không cho biết session nào chạy phiên bản workflow nào. Muốn biết đợt 10 có rẻ hơn không thì chỉ còn cách so ngày giờ bằng tay. Report cũng thiếu các chỉ số mà đợt 10 nhắm tới: số lệnh Bash của Main, số lần compact, độ dài hand-back.

## Nguyên nhân
- Transcript không ghi phiên bản workflow. `~/.claude` trỏ thẳng vào working tree, nên thay đổi có hiệu lực ngay khi sửa file và đổi theo nhánh đang checkout. Ngày commit không phản ánh đúng.
- Tổng tiền phụ thuộc khối lượng việc, nên hai lần chạy khác nhau không so thẳng được.

## Cách sửa
| Thay đổi | File |
|---|---|
| `SessionStart` ghi 1 dòng TSV: thời gian, session_id, source, project, HEAD workflow, nhánh, clean/dirty | `hooks/active-plan.sh` → `~/.claude/logs/workflow-version.log` |
| `run_summary` thêm `bash`, `compacts`, `handbacks`, `handback_tok`. Hand-back gồm kết quả Agent tool chạy foreground và tin nhắn `[Subagent hand-back]` chạy nền; bỏ thông báo "Async agent launched" | `lib/pricing.jq` |
| Phiên bản theo session: lấy theo dòng đã ghi; không có thì `≈<commit tại lúc bắt đầu>` | `bin/cost-report.sh`, `lib/report.jq` |
| Mục mới **By workflow version**: $/task, lượt gọi của Main/task, cache read/lượt gọi, Bash của Main, compact, hand-back; bảng Sessions thêm cột Workflow, lượt gọi, Bash, compact | `lib/report.jq` |
| `/cost-review` so theo bảng phiên bản, chỉ so số theo đơn vị, nói rõ hash nào là đã ghi và hash nào là suy ra | `skills/cost-review/SKILL.md` |

## Bằng chứng / kiểm tra
- `cost-report.sh` trên word2vec chạy được (exit 0). Mốc cũ `≈dc5340e` (session `3e82aaa0`): 13 implementer task, $1.34/task, 165 lượt gọi của Main (13/task), cache read 138k/lượt gọi, 89 Bash, 1 compact, 26 hand-back trung bình ~1035 token. Các số này khớp với lần phân tích transcript bằng tay trước đó.
- Lần chạy đầu đếm ra 47 hand-back vì tính cả 21 thông báo "Async agent launched". Đã loại ra, còn 26.
- Hook: payload giả lập ghi đúng 1 dòng (`df022db workflow-version-metrics dirty`); cwd không tồn tại vẫn exit 0; có plan `In Progress` thì vẫn in dòng Active plan. Các dòng test đã được xoá khỏi log.
- `run_summary(false)` mà `log-subagent.sh` dùng vẫn chạy (các field mới không ảnh hưởng).

## Chưa làm / rủi ro
- Chỉ session bắt đầu sau khi cài hook mới có phiên bản được ghi. Session cũ dùng `≈hash`, và một session resume qua nhiều ngày (như `3e82aaa0`) bị gán theo commit lúc nó bắt đầu.
- "Task" = số `desc` khác nhau của implementer. Task do người làm (`owner: human`) và task review `self` không có implementer thì không được đếm.
- Mỗi phiên bản có ít task thì so sánh chỉ mang tính tham khảo.
- Log không tự xoay vòng (~150 byte mỗi session).
