# 09 — Skill `/code-map` cho codebase cũ (2026-11-15)

## Vấn đề
Đợt 08 chỉ tạo code map khi có `plan.md` (project mới từ `project-init`) hoặc cho vùng bị ảnh hưởng của từng feature. Khi mới vào một codebase cũ không có `plan.md`, không có bước nào tạo bản đồ cho cả repo, nên agent vẫn phải khám phá lại ở mỗi feature và bản đồ nằm rải rác trong các `feature-plan.md`.

## Nguyên nhân
Workflow giả định kiến trúc được ghi lại lúc lập plan project; repo có sẵn từ trước thì không đi qua bước đó.

## Cách sửa
- Skill mới `skills/code-map/SKILL.md` (symlink vào `~/.claude/skills/code-map`):
  1. Có tài liệu kiến trúc sẵn thì cập nhật, không viết lại.
  2. Main đọc phần rẻ: README, manifest, config chạy/CI, cây thư mục 2 cấp.
  3. `Explore` (Haiku) quét ở mức Container, mỗi dòng có file làm bằng chứng, đoán thì đánh `?`; monorepo thì 1 Explore cho mỗi đơn vị, chạy song song.
  4. Main mở lại entry point và config để xác nhận; không xác nhận được thì ghi Assumption.
  5. Ghi `docs/architecture.md` (Context, Container, code map, lệnh build/test, assumptions, commit đã map) **sau khi user duyệt**.
- `CLAUDE.md` map-first: thứ tự tìm bản đồ `docs/architecture.md` → `plan.md` → `feature-plan.md`.
- `feature-workflow`: chưa có bản đồ thì gợi ý `/code-map`; user từ chối thì chỉ map vùng bị ảnh hưởng như trước. Task đổi cấu trúc cập nhật `docs/architecture.md` nếu file này tồn tại.

## Bằng chứng / kiểm tra
Chưa chạy trên repo thật. Lần đầu dùng: kiểm tra mọi đường dẫn trong code map tồn tại, và đếm số lần gọi API của Main ở bước Explore của feature kế tiếp so với trước.

## Chưa làm / rủi ro
- Chi phí một lần chạy `/code-map` chưa đo; phần tốn nhất là Main (Opus) xác nhận entry point.
- Chỉ ở mức Container; thành phần bên trong container lớn vẫn phải khám phá khi làm feature.
- Bản đồ chỉ đúng tại commit đã ghi; repo đổi nhiều thì cần chạy lại.
