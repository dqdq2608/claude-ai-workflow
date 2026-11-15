# 01 — Giám sát agent bằng hook log (2026-11-14)

## Vấn đề
Không có cách xem agent nào đang chạy, dùng model nào, tốn bao nhiêu token. `btop` không tách được vì subagent chạy chung tiến trình với `claude`.

## Nguyên nhân
Claude Code không có sẵn bảng theo dõi theo agent; dữ liệu chỉ nằm trong transcript `~/.claude/projects/.../subagents/agent-*.jsonl`.

## Cách sửa
- Hook `SubagentStop` → `hooks/log-subagent.sh`: mỗi subagent xong ghi 1 dòng vào `~/.claude/logs/agents.log` (thời gian, agent, model, token, thời lượng, mô tả task). Chọn hook log thay vì Grafana vì không cần cài dịch vụ.
- Thêm cột project (`basename cwd`) để dùng chung 1 log cho mọi project và lọc bằng `grep`.
- Agent nội bộ không có transcript → ghi `internal (no transcript)` thay vì dòng lỗi.

## Lỗi phát sinh trong lúc làm
- Hook không chạy: script chưa có quyền thực thi, vì lệnh `chmod` nằm trong một lệnh bị lean-ctx chặn, nhưng setup vẫn được báo là xong. Sửa: `chmod +x`, commit mode `100755` (`d6397d3`). Bài học: kiểm tra từng bước thật sự chạy, không suy ra từ một lệnh gộp.
- Bản đầu ghi `? (no subagent transcript found)` cho agent nội bộ → sửa ở `3256a1a`.

## Bằng chứng / kiểm tra
`tail -f ~/.claude/logs/agents.log`; payload thô lần gần nhất ở `~/.claude/logs/last-subagent-hook.json`.
