# 04 — Cost report và `/cost-review` (2026-11-14)

## Vấn đề
Hook log cho từng dòng, nhưng xong project không có bản tổng hợp để xem tiền đi đâu và đưa cho Claude phân tích.

## Nguyên nhân
Dữ liệu nằm rải rác trong transcript của main và từng subagent; hook và report nếu tự tính giá riêng sẽ dễ lệch nhau.

## Cách sửa
- `bin/cost-report.sh <project>`: đọc transcript (không gọi API), xuất markdown: tổng, main vs subagent, theo agent, theo model, top 10 lượt chạy, dấu hiệu bất thường (cache hit, tỉ trọng output, lượt > 50 lần gọi, task lặp lại), theo session.
- `lib/pricing.jq`: một nguồn duy nhất cho bảng giá và cách tính, hook và report cùng dùng.
- Skill `/cost-review`: đọc report và transcript của 3 lượt đắt nhất, đề xuất thay đổi kèm bằng chứng, file cần sửa, mức tiết kiệm ước tính; chỉ sửa khi user duyệt.

## Lỗi phát sinh
jq báo `Cannot index array with string "calls"` do viết `def sum($f)` (tham số giá trị) thay vì `def sum(f)` (tham số filter). Đã sửa.

## Bằng chứng / kiểm tra
Report word2vec (lần đầu): tổng ~$4.50, main 62%, cache hit 96.7%. Giới hạn đã ghi trong code: giá chỉ khớp theo họ model, bỏ qua fast mode.
