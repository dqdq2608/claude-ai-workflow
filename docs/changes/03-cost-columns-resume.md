# 03 — Tách cột token, thêm chi phí, cách làm tiếp (2026-11-14)

## Vấn đề
1. Cột `in`/`out` trong log khó hiểu: `in` gộp input mới với cache, nên không biết tiền đi đâu.
2. Tắt session giữa chừng thì không có cách làm tiếp rõ ràng.

## Nguyên nhân
1. API tính 4 loại token với giá khác nhau (input mới, ghi cache ×1.25/×2, đọc cache ~0.05×, output), log chỉ cộng gộp.
2. Subagent của session cũ mất khi session đóng; trạng thái task trong plan có thể không khớp với code.

## Cách sửa
1. Log tách `in` / `cw` / `cr` / `out` và thêm cột `$` ước tính theo bảng giá (cập nhật 2026-11-03). Model không có trong bảng → `?`.
2. Bước **Resume** trong `feature-workflow`: đọc `implementation-plan.md`; với task `in_progress` hoặc `completed` chưa verified, xem `git diff` các file của task rồi chạy lại `verify` hoặc trả về `pending`; báo user trước khi spawn.

## Bằng chứng / kiểm tra
Dòng log mẫu trong README, mục "Monitor agent".
