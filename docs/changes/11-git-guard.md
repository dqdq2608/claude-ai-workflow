# 11 — Git: fetch + rebase trước khi tạo nhánh, chỉ merge qua PR (2026-11-15)

## Vấn đề
- Nhánh mới có thể được tạo từ code cũ nếu nhánh hiện tại chưa cập nhật từ remote.
- Agent có thể tự merge hoặc push thẳng vào `main`. Ví dụ ở đợt 10, Claude đã gợi ý `git checkout main && git merge lean-main-context` thay vì mở PR.

## Nguyên nhân
Chỉ có quy tắc chữ, không có gì kiểm tra bằng máy.

## Cách sửa
| Thay đổi | File |
|---|---|
| Hook `PreToolUse` (Bash): trước `git checkout -b`/`git switch -c` thì `git fetch` + `git rebase --autostash @{u}`; rebase lỗi → abort, chặn lệnh | `hooks/git-guard.sh` |
| Chặn `git merge` khi đang ở `main`/`master`, `gh pr merge`, `git push` lên `main`/`master` | `hooks/git-guard.sh` |
| Quy tắc Git trong policy global | `CLAUDE.md` |
| Bảng hành vi và cách cài | `README.md` |

## Bằng chứng / kiểm tra
Test bằng payload JSON giả lập, trong repo tạm có remote bare (2026-11-15):

| Tình huống | Kết quả |
|---|---|
| Ở `main`, sau origin 1 commit, có file sửa dở (staged + unstaged) → `git checkout -b feat` | exit 0, HEAD lên c2, nội dung sửa dở còn nguyên, không sót stash ✅ |
| Ở `main`: `git merge feat`, `gh pr merge`, `git push`, `git push origin`, `git push origin HEAD`, `git push origin main`, `git push origin HEAD:main` | exit 2 (chặn) ✅ |
| Ở `main`: `git merge --abort`, `git push -u origin feat`, `git status && git log`, `git merge-base` | exit 0 ✅ |
| Ở `feat3`: `git merge main`, `git push -u origin feat3`, `git push` | exit 0 ✅ |
| Ở `feat3`: `git push origin feat3:master` | exit 2 ✅ |
| Rebase bị conflict → `git checkout -b feat4` | exit 2, rebase đã abort, vẫn ở `main`, working tree sạch ✅ |
| Repo không có remote / không phải git repo | exit 0 ✅ |

Đã đăng ký trong `~/.claude/settings.json` (bản sao lưu: `settings.json.bak-git-guard`).

## Chưa làm / rủi ro
- Hook nhận diện lệnh bằng regex. Một `cd <dir> &&` đứng trước lệnh git sẽ không đổi thư mục mà hook kiểm tra (hook dùng cwd của session hoặc `git -C`).
- Rebase lên upstream của **nhánh hiện tại**. Đang ở nhánh feature mà tạo nhánh mới thì nhánh mới dựa trên nhánh feature đó (đã cập nhật), không phải `origin/main`.
- `--autostash` giữ nguyên nội dung, nhưng phần sửa chưa stage của file mới có thể bị đưa vào index (`AM` → `A`).
- lean-ctx allowlist theo tên lệnh: phải `lean-ctx allow git-guard.sh` thì agent mới chạy thử script được (hook do Claude Code gọi thì không bị ảnh hưởng).
- Hook cần mạng để `git fetch`. Fetch lỗi thì chặn tạo nhánh.
- Merge trên nhánh feature (ví dụ merge `main` vào feature) vẫn được phép.
