# 18 — Sơ đồ cho người review, Playwright E2E (2026-12-16)

## Vấn đề
- Workflow chỉ vẽ C4 và sequence. Data model, vòng đời entity và phụ thuộc giữa các task chỉ có dạng văn xuôi.
- Sơ đồ nằm rải giữa `plan.md`, `docs/architecture.md` và `feature-plan.md`; người review không biết mở file nào.
- Không có E2E trình duyệt mặc định: acceptance về UI không có `verify` chạy được, agent không có cách rẻ để xem một trang.

## Nguyên nhân
- `diagrams.md` chỉ định nghĩa C4 + sequence và không quy định sơ đồ nào ở file nào.
- `test-strategy` không có mức E2E trình duyệt; prompt của implementer/reviewer không nói cách mở trang.

## Cách sửa
| Thay đổi | File |
|---|---|
| Thêm `erDiagram`, `stateDiagram-v2`, `flowchart`; mục `## Where diagrams live` (3 chỗ) | `skills/architecture-review/diagrams.md` |
| Ghi sơ đồ lâu dài vào `docs/architecture.md` | `skills/project-init/` |
| Mục tuỳ chọn Data model / Lifecycles | `skills/code-map/` |
| Delta ER/state, `## Task graph`, E2E cho web UI, reviewer kiểm bằng trình duyệt | `skills/feature-workflow/` |
| Mức Browser E2E | `skills/test-strategy/`, `agents/test-strategist.md` |
| Quy tắc dùng Playwright CLI | `agents/implementer.md`, `agents/reviewer.md` |
| Kiểm tra sơ đồ khi review kiến trúc | `agents/architect-reviewer.md` |

Quyết định:
- D1: ba chỗ chứa sơ đồ theo vòng đời (`docs/architecture.md`, `feature-plan.md`, `implementation-plan.md`). Loại: mỗi sơ đồ một file, tất cả trong `plan.md`, tách nhỏ.
- D2: task graph do Main viết tay. Chưa làm script sinh tự động.
- D3: `npx --no-install playwright cli` từ `@playwright/test` ≥ 1.59 của project. Loại: `@playwright/cli` global, Playwright MCP.

## Bằng chứng / kiểm tra
- `./tests/planning-policy.sh`, `./tests/scale-stage-policy.sh`, `./tests/model-policy.sh`, `./tests/docs-check.sh` pass.
- Các check là grep chuỗi: chỉ chứng minh câu chữ có mặt, không chứng minh agent làm theo.
- Các ví dụ Mermaid chưa được thử render.

## Chưa làm / rủi ro
- Không chuyển sơ đồ của các project hiện có.
- Không có script sinh task graph: graph có thể lệch với danh sách task.
- Chưa dùng Playwright cho dashboard của repo này; không cài gì.
- Bỏ sót cập nhật `docs/architecture.md` thì docs-check không bắt được (`docs/*` được miễn).
