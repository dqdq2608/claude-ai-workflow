# Hook và sandbox

Các hook dưới đây cài bằng cách thêm vào `~/.claude/settings.json` (gộp vào mục `hooks` nếu đã có). Cần có `jq`.

## Hook khởi động session

`hooks/active-plan.sh` (`SessionStart`) tìm `docs/plans/**/*implementation-plan.md` có `Status: Approved` hoặc `In Progress` và chèn 1 dòng vào context. Không có plan nào đang chạy thì hook không làm gì. Hook cũng ghi phiên bản workflow của session (xem [cost.md](cost.md)). Cài: thêm vào mục `SessionStart`:
```json
{ "hooks": [ { "type": "command", "command": "~/claude-ai-workflow/hooks/active-plan.sh", "timeout": 5 } ] }
```

## Chặn polling bằng sleep

Subagent và lệnh chạy nền sẽ tự báo khi xong, nên agent **không được** poll bằng `sleep`. Quy tắc này được ghi trong `CLAUDE.md`, `feature-workflow`, `implementer` và `reviewer`, và còn được chặn cứng bằng hook `hooks/block-sleep-polling.sh` (`PreToolUse`, matcher `Bash`).

| Lệnh | Kết quả |
|---|---|
| `sleep 540; echo tick`, `sleep 300`, `sleep 5m` | Bị chặn: lệnh chỉ có sleep, dài hơn 30s |
| `sleep 10`, `sleep 2 && curl ...` | Cho chạy |
| `timeout 120 bash -c 'until curl -sf ...; do sleep 2; done'` | Cho chạy: chờ việc bên ngoài, có điều kiện dừng và timeout |

Cài: thêm vào mục `PreToolUse`:
```json
{ "matcher": "Bash", "hooks": [ { "type": "command", "command": "~/claude-ai-workflow/hooks/block-sleep-polling.sh", "timeout": 5 } ] }
```

## Git: fetch + rebase trước khi tạo nhánh, chỉ merge qua PR

Hook `hooks/git-guard.sh` (`PreToolUse`, matcher `Bash`):

| Lệnh | Kết quả |
|---|---|
| `git checkout -b x`, `git switch -c x` | Chạy `git fetch` rồi `git rebase --autostash @{u}` nhánh hiện tại trước. Rebase lỗi → `rebase --abort` và chặn lệnh. Không có remote/upstream → bỏ qua bước đó |
| `git merge ...` khi đang ở `main`/`master`, `gh pr merge` | Bị chặn: nhắc `git push -u origin <branch> && gh pr create`, bạn tự merge PR |
| `git push` lên `main`/`master` (`origin main`, `HEAD:main`, `git push` hoặc `git push origin HEAD` khi đang ở main) | Bị chặn |
| `git add -A\|--all\|-u\|.`, `git commit -a` | Bị chặn: stage file theo tên |
| `git push -u origin feat`, `git merge` trên nhánh feature, `git merge --abort` | Cho chạy |

Cài: thêm vào mục `PreToolUse`:
```json
{ "matcher": "Bash", "hooks": [ { "type": "command", "command": "~/claude-ai-workflow/hooks/git-guard.sh", "timeout": 60 } ] }
```

## Sandbox

Lệnh Bash của mọi agent (Main, implementer, reviewer) chạy chung một sandbox (bubblewrap trên Linux): chỉ ghi được trong project, mạng chỉ mở cho các domain được cho phép. Bật ở `<project>/.claude/settings.json`; `project-init` đề xuất file này theo stack:
```json
{
  "sandbox": {
    "enabled": true,
    "autoAllowBashIfSandboxed": true,
    "network": { "allowedDomains": ["huggingface.co", "*.huggingface.co", "pypi.org", "files.pythonhosted.org"] },
    "filesystem": { "denyRead": ["~/.aws", "~/.config/gh"] }
  }
}
```
**Yêu cầu trên Linux (đã gặp trên Ubuntu 24.04).** Thiếu một trong hai thứ sau thì Claude Code chỉ in `⚠ Sandbox disabled` rồi chạy **không có sandbox**:
1. `sudo apt install -y bubblewrap socat`
2. AppArmor cho phép `bwrap` tạo user namespace (khi `kernel.apparmor_restrict_unprivileged_userns = 1`):
   ```bash
   printf 'abi <abi/4.0>,\ninclude <tunables/global>\nprofile bwrap /usr/bin/bwrap flags=(unconfined) {\n  userns,\n  include if exists <local/bwrap>\n}\n' | sudo tee /etc/apparmor.d/bwrap
   sudo apparmor_parser -r /etc/apparmor.d/bwrap
   ```

Kiểm tra: khởi động `claude` trong project, không còn cảnh báo trên; một domain ngoài danh sách bị chặn (`deny network-outbound`) và ghi file ngoài project báo `Read-only file system`.

Khi đã chạy ổn trên vài project thì chuyển phần chung (`enabled`, domain dùng chung, `denyRead`) lên `~/.claude/settings.json`, project chỉ giữ domain riêng. `git push` qua SSH và GPU có thể bị chặn; khi đó Claude xin chạy ngoài sandbox.
