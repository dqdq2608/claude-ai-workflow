# 16 — Tự chạy cost-estimate, tự link skill, Options format (2026-11-18)

## Vấn đề
- `/cost-estimate` chỉ chạy khi người dùng tự gọi; skill thậm chí chưa được link vào `~/.claude/skills/` nên Claude Code không thấy.
- Skill mới phải tự symlink bằng tay, dễ sót.
- Khi hỏi người dùng chọn hướng, và trong plan (Key Design Decisions K1–K8 của feature 15), không có so sánh: mỗi quyết định chỉ 1 phương án thay thế và lý do 3–5 chữ, không nêu nhược điểm của phương án chọn.

## Nguyên nhân
- Các bước Stage 1 của `feature-workflow`/`project-init` không gọi `/cost-estimate`; nó chỉ là 1 dòng trong template.
- Không có script cài skill; README hướng dẫn chạy vòng `ln` bằng tay.
- "with trade-offs" chỉ là câu văn, không có format bắt buộc và không reviewer nào kiểm.

## Cách sửa
| Thay đổi | File |
|---|---|
| Main tự chạy `/cost-estimate` trước bước review (budget / project estimate) | `skills/feature-workflow/SKILL.md`, `skills/project-init/SKILL.md` |
| Link skill tự động mỗi SessionStart; không đè thư mục/link trùng tên; dọn link tới skill đã xoá | `bin/link-skills.sh`, `hooks/active-plan.sh` |
| Options format: bảng so sánh + khuyến nghị, vì sao thắng phương án kế, khi nào đổi | `skills/planning-team/PROTOCOL.md` §10, 2 template, `CLAUDE.md` §2.4 |
| `requirements-critic` báo `missing-tradeoff` (major) | `agents/requirements-critic.md` |
| `gh pr create` bị chặn khi nhánh sau `origin/<base>` (PR #8 từng tạo khi main đã squash-merge #7 → conflict) | `hooks/git-guard.sh`, `tests/git-guard.sh` |

## Bằng chứng / kiểm tra
- `./tests/link-skills.sh` → `all passed` (HOME tạm: link mới, bỏ qua thư mục thật và link lạ, dọn link chết, chạy lại không đổi gì).
- Xoá link `cost-estimate` thật rồi chạy hook → link được tạo lại.

## Chưa làm / rủi ro
- Thay đổi prose (cost-estimate, Options format) không có test; kiểm ở lần lập plan tới.
- Máy mới vẫn phải đăng ký hook trong `settings.json` một lần.
- Plan dài hơn; Key Design Decisions K1–K8 của feature 15 không viết lại.
