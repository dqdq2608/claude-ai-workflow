# 05 — Definition of Done (2026-11-14)

## Vấn đề
Lo ngại agent làm quá phần được giao (refactor thêm, test/docs ngoài yêu cầu, chạy lại verify đã pass), tốn token.

## Nguyên nhân
DoD cho từng task đã có (`acceptance`, `verify`, `attempts`), nhưng thiếu quy tắc chung "đạt rồi thì dừng".

## Cách sửa
Thêm 4 dòng vào mục Orchestration của `CLAUDE.md`: đạt acceptance, `verify` pass (trích output), không đụng file ngoài `files` → dừng; không làm thêm ngoài acceptance (ghi thành follow-up); không chạy lại verify đã pass hoặc đọc lại file đã có trong context; báo cáo theo đúng format, không kể lại diff.

Cố ý ngắn vì `CLAUDE.md` được nạp vào mọi session và subagent. Không đụng tới verify/review để tránh giảm chất lượng. Không tạo skill viết báo cáo riêng: format báo cáo đã có ở agent và `feature-workflow`, skill thêm chỉ tốn token và không chắc được gọi.

## Bằng chứng / kiểm tra
Chưa đo. So sánh tỉ trọng output và số lần gọi mỗi lượt implementer trong cost report sau feature tiếp theo.
