# 06 — Vừa làm vừa học (2026-11-14)

## Vấn đề
User muốn học được kiến thức chính của project trong khi Claude vẫn làm phần lớn công việc.

## Nguyên nhân
Workflow giao toàn bộ code cho implementer; kiến thức chỉ nằm trong chat, mất khi đóng session. Bật output style giải thích cho cả session thì tăng token output (loại đắt nhất) và đi ngược DoD.

## Cách sửa
- **Task `owner: human`:** khi lập plan, Claude đề xuất 1 task Core Domain nhỏ (≤ ~3 file) cho user tự làm. Claude đưa task packet và gợi ý file cần đọc (không đưa lời giải), chạy tiếp các task độc lập, rồi `reviewer` chấm như với implementer.
- **`learning.md`** khi xong feature (≤ 1 trang): quyết định và lý do, khái niệm kèm `path:line`, những gì review bắt được, file nên đọc tiếp.

## Bằng chứng / kiểm tra
Chưa chạy trên feature thật.
