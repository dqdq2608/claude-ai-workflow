# 02 — Chặn polling bằng `sleep` (2026-11-14)

## Vấn đề
Trong project word2vec, implementer T1 chạy 90 lần gọi API (~$0.91), cao gấp nhiều lần các task khác (7–14 lần gọi). Có 56 shell nền `sleep 540; echo tick` treo dưới cùng một tiến trình cha.

## Nguyên nhân
Agent không biết harness tự báo khi lệnh nền hoặc subagent xong, nên tự chờ bằng vòng `sleep`. Mỗi lần "tick" là một lượt gọi API đọc lại toàn bộ context. Ngoài ra agent T1 đã xong vẫn gửi lại cùng một báo cáo 4 lần, mỗi lần Main tốn một lượt.

## Cách sửa
- Quy tắc **No polling** trong `CLAUDE.md`, `feature-workflow`, `implementer`, `reviewer`. Ngoại lệ duy nhất: chờ thứ harness không theo dõi được (server, CI, deploy) bằng MỘT lệnh có điều kiện dừng và timeout, ví dụ `timeout 120 bash -c 'until curl -sf ...; do sleep 2; done'`.
- Chặn cứng bằng hook `PreToolUse` `hooks/block-sleep-polling.sh`: lệnh chỉ gồm `sleep` dài hơn 30s (kể cả `sleep 5m`, `sleep 540; echo tick`) bị từ chối (exit 2) kèm lời giải thích cho model.
- Agent gửi lại báo cáo cũ → dừng bằng `TaskStop`.

Chọn chặn hẳn thay vì giới hạn số vòng: có quy tắc chữ mà vẫn lặp, nên cần kiểm tra bằng máy.

## Bằng chứng / kiểm tra
Đã test: chặn `sleep 540; echo tick`, `sleep 300`, `sleep 5m`; cho chạy `sleep 10`, `sleep 30s`, `sleep 2 && curl`, `sleep 600; pytest`, vòng `until`. Kiểm tra lại bằng cột "runs > 50 API calls" trong cost report lần sau.
