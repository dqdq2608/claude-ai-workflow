# 10 — Giữ context của Main nhỏ: chia việc, `runner` Haiku, hand-back ngắn (2026-11-15)

## Vấn đề
Context của Main trong word2vec (session `3e82aaa0`) tăng từ ~50k lên ~254k token rồi auto compact 1 lần xuống 21k. Main có 18.9M token cache read, chiếm phần lớn trong $8.42.

## Nguyên nhân (đo trên transcript, ước lượng theo số ký tự ÷ 4)
- Session dài: lập plan và cả 3 milestone nằm trong 1 context. Quy tắc `/clear` giữa các giai đoạn đã có ở change 07, nhưng 07 ra đời sau session này.
- Main tự chạy 89 lệnh Bash (~20k token kết quả): pytest 11 lần (verify, phase gate), sửa file plan bằng `sed -i`/shell khoảng 14 lần, đọc file bằng `cat`/`sed -n`/`grep`.
- Main viết lại toàn bộ file plan bằng Write (`implementation-plan.md` 3 lần, `plan.md` ~3.2k token): ~20k token input.
- 26 subagent hand-back, ~27k token, trung bình ~1k. Hand-back của implementer dán cả VRAM, throughput, loss theo step, kích thước checkpoint (~1.2k so với ~150 theo mẫu); test-strategist ~2k.
- Compact không phải nguyên nhân: chỉ 1 lần, tốn ~$0.3–0.5, nhưng giúp ~50 lượt gọi sau đó bớt ~8–9M token cache read (~$1.7).

## Cách sửa
| Thay đổi | File |
|---|---|
| Agent mới `runner` (Haiku, không sửa file) cho nhiều lệnh lặt vặt hoặc output dài: git check khi Resume, env/data check; trả ≤ ~15 dòng | `agents/runner.md` |
| Bảng chia việc: Main chỉ quyết định, cập nhật plan, đọc file critical-path; tìm kiếm → Explore; code + chạy và báo `verify` → implementer; nhiều lệnh/output dài → runner | `skills/feature-workflow` Rules, `CLAUDE.md` |
| Main tự chạy 1 lệnh ngắn (phase gate với `-q`/`tail -5`, `git status --short`): giao cho subagent tốn 2 lượt gọi của Main (spawn + thông báo) thay vì 1 | `skills/feature-workflow` |
| Main sửa file plan bằng `Edit`, không Write/`sed -i`/heredoc; đọc bằng `Read` | `skills/feature-workflow` |
| Review `self`: dùng kết quả `verify` trong report của implementer, không chạy lại (phase gate test lại toàn bộ); Main check file ngoài write-set bằng `git status --short`. Resume: runner check git, reviewer chạy `verify` | `skills/feature-workflow` |
| Giới hạn hand-back: implementer ≤ ~15 dòng, `notes` ≤ 5 dòng, không log/số đo trừ khi acceptance yêu cầu; reviewer/security ≤ ~10 finding một dòng; architect ≤ ~40 dòng; test-strategist ≤ ~60 dòng | `agents/*.md` |

## Bằng chứng / kiểm tra
Chưa chạy trên project thật. Lần tới, so sánh trong cost report: số Bash của Main (word2vec: 89), cache read của Main mỗi lượt gọi, kích thước trung bình của hand-back (~1k token), số lần compact.

## Chưa làm / rủi ro
- Review `self` tin vào kết quả `verify` do implementer tự báo. Nếu implementer báo sai, phase gate sẽ bắt được, nhưng muộn hơn 1 phase.
- Ước tính tiết kiệm của đợt này: ~4–8% (~$0.5–1.2 trên $14 của word2vec), phần lớn nhờ không chạy lại verify, dùng Edit và hand-back ngắn. Phần lớn hơn đến từ `/clear` của change 07.
- `runner` gần như không tiết kiệm: mỗi lần dùng tốn 2 lượt gọi của Main. Nếu cost report cho thấy nó ít được dùng hoặc không lợi thì bỏ.
- Giới hạn số dòng là quy tắc trong prompt, không có hook kiểm tra.
- `project-init` dùng lại Stage 2 của `feature-workflow` nên được áp dụng theo; không sửa riêng.
