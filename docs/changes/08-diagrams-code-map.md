# 08 — Diagram C4/sequence làm bản đồ code (2026-11-15)

## Vấn đề
1. Plan chỉ mô tả kiến trúc bằng chữ và một dòng luồng `[Actor] --> [Entry] --> ...`, khó đọc và khó review.
2. Mỗi lần lập plan hoặc làm task, agent phải tự khám phá lại repo để biết file nào thuộc thành phần nào. Trong word2vec, Main chạy 70 lệnh Bash, phần lớn là khám phá, trên Opus; implementer M2-T4 `cat` 5 file code và `grep` lại plan trước khi bắt tay vào làm.

## Nguyên nhân
Không có nơi lưu bền vững cho "thành phần X nằm ở đường dẫn Y", nên mỗi context mới (session, `/clear`, subagent) phải tìm lại từ đầu.

## Cách sửa
- `skills/architecture-review/diagrams.md`: quy tắc vẽ Mermaid C4 (Context, Container; Component chỉ khi cần) và `sequenceDiagram`, cùng **code map** bắt buộc dưới mỗi diagram (`Element | Path(s) | Entry point / tests`). Rút gọn từ softaworks/agent-toolkit `c4-architecture` (MIT) sau khi đọc toàn bộ `SKILL.md` và quét các file reference; không cài nguyên skill vì nó ghi 5 file riêng vào `docs/architecture/`, tự khám phá code, không có sequence diagram, nạp ~2.6–13k token mỗi lần và tự kích hoạt theo từ khoá.
- `CLAUDE.md`: quy tắc **map first** — có code map thì chọn file từ bản đồ, chỉ khám phá phần bản đồ chưa có; bản đồ sai với code là lỗi cần sửa.
- `project-init`: vẽ Context + Container + code map vào `plan.md` (mục mới "Architecture Diagrams").
- `feature-workflow`: Explore dùng code map trước; chưa có bản đồ thì `Explore` (Haiku) tạo bản đồ cho vùng bị ảnh hưởng; sequence diagram cho luồng ≥ 3 thành phần hoặc có async/transaction; task packet kèm các dòng code map liên quan; task đổi cấu trúc phải cập nhật diagram.
- `architect-reviewer`: bắt đầu từ diagram + code map; bản đồ thiếu, đường dẫn không tồn tại hoặc quan hệ không có trong code là finding.

## Quyết định liên quan: không dùng model miễn phí (Ollama) để quét code
Explore chạy Haiku (~$0.10/MTok input, $0.50/MTok output theo `lib/pricing.jq`), nên một lượt quét chỉ tốn cỡ vài cent. Code map còn giảm số lần phải quét. Chuyển sang Ollama cần proxy (claude-code-router/LiteLLM) và sẽ đổi mọi lời gọi alias `haiku` trong Claude Code; model local cỡ vừa yếu khi gọi tool nhiều bước. Tiết kiệm không đáng so với rủi ro và công cài đặt; xem lại nếu cost report cho thấy Explore chiếm phần đáng kể.

## Bằng chứng / kiểm tra
Chưa chạy trên project thật. Kiểm tra ở feature/project tiếp theo: `plan.md` có code map; số lần gọi của Main và implementer ở bước khám phá giảm so với cost report 2026-11-14 của word2vec. Chưa thử render các diagram mẫu.

## Chưa làm / rủi ro
- word2vec chưa có diagram/code map; có thể nhờ `Explore` tạo khi làm feature tiếp theo.
- Bản đồ lỗi thời sẽ dẫn agent đọc sai chỗ; phụ thuộc vào việc task cập nhật diagram và reviewer bắt lỗi.
- Mermaid C4 còn ở mức thử nghiệm; bố cục có thể cần chỉnh tay.
