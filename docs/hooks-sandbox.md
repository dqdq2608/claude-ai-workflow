# Hook và sandbox

Các hook dưới đây cài bằng cách thêm vào `~/.claude/settings.json` (gộp vào mục `hooks` nếu đã có). Cần có `jq`.

## Hook khởi động session

`hooks/active-plan.sh` (`SessionStart`) tìm `docs/plans/**/*implementation-plan.md` có `Status: Approved` hoặc `In Progress` và chèn 1 dòng vào context. Không có plan nào đang chạy thì hook không làm gì. Hook cũng ghi phiên bản workflow của session (xem [cost.md](cost.md)) và chạy `bin/link-skills.sh` để link skill mới của repo vào `~/.claude/skills/` (chỉ báo vào context khi gặp thư mục/link trùng tên). Hook còn in mỗi PR đang mở của bạn có CI lỗi hoặc conflict thành một dòng `Open PR needs attention: …` (qua `bin/pr-status.sh list`, gh tối đa ~3 giây, bỏ qua khi source=compact, im lặng khi không có gh/remote). Cài: thêm vào mục `SessionStart`:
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
| `gh pr create` (base từ `--base`/`-B`, mặc định `origin/HEAD` hoặc `main`) | Chạy `git fetch origin`; nhánh đang sau `origin/<base>` → bị chặn, nhắc rebase (sau squash merge: `rebase --onto`) rồi push `--force-with-lease`. Không có `origin` hoặc base không có trên origin → cho chạy |
| `git push -u origin feat`, `git merge` trên nhánh feature, `git merge --abort` | Cho chạy |
| `git commit` (quét phần đã stage), `git push` (quét các commit chưa có trên remote nào) | Chạy `gitleaks`; thấy secret → chặn, in rule/file/dòng (secret bị che). Chưa cài gitleaks → chặn. Repo có `.gitleaks.toml` riêng thì dùng file đó (repo này có một file kế thừa `hooks/gitleaks.toml`, chỉ bỏ qua `lib/vendor/`), không thì dùng `hooks/gitleaks.toml` (rule mặc định + mật khẩu DB, URL có user:pass, file `.env`; `.env.example` được phép) |

Quét secret cần `gitleaks`: `brew install gitleaks` (hoặc tải binary từ GitHub releases). Hạn chế: `git add f && git commit` trong cùng một lệnh thì lúc commit hook chưa thấy `f`, nhưng bước push vẫn bắt được. Nếu secret đã lỡ được push lên trước đó thì phải đổi key đó; hook chỉ chặn secret mới.

Cài: thêm vào mục `PreToolUse`:
```json
{ "matcher": "Bash", "hooks": [ { "type": "command", "command": "~/claude-ai-workflow/hooks/git-guard.sh", "timeout": 60 } ] }
```

## Tài nguyên: disk, đổi stack, ledger

Ba hook dưới đây thuộc mô hình chi phí tài nguyên, xem [cost-model.md](cost-model.md).

**`hooks/resource-guard.sh`** (`PreToolUse`, matcher `Bash`): chặn (exit 2) lệnh nặng như `docker build`/`docker run` khi disk trống dưới ngưỡng, kèm `df` và `docker system df`. Cài: thêm vào mục `PreToolUse`:
```json
{ "matcher": "Bash", "hooks": [ { "type": "command", "command": "~/claude-ai-workflow/hooks/resource-guard.sh", "timeout": 10 } ] }
```
Ngưỡng đặt trong `settings.json` mục `env`: `RG_WARN_GB` (mặc định 30, áp cho build) và `RG_RESERVE_GB` (mặc định max(10% disk, 10), áp cho run). Ngưỡng chỉ được đọc từ môi trường của hook, không đọc từ nơi khác:
```json
"env": { "RG_WARN_GB": "30", "RG_RESERVE_GB": "15" }
```

**`hooks/stack-change-detect.sh`** (`PreToolUse`, matcher `Bash|Edit|Write|MultiEdit`): chặn sửa manifest/cài dependency không nằm trong `files:` của task `status: in_progress`. Chỉ hoạt động khi plan đang `Approved`/`In Progress`; đánh dấu plan xong là `Done`. Cài:
```json
{ "matcher": "Bash|Edit|Write|MultiEdit", "hooks": [ { "type": "command", "command": "~/claude-ai-workflow/hooks/stack-change-detect.sh", "timeout": 5 } ] }
```

**`hooks/resource-ledger.sh`** (`PostToolUse`, matcher `Bash`): ghi image/volume/compose vừa tạo vào ledger để `bin/resource-cleanup.sh` dọn sau. Cài: thêm vào mục `PostToolUse`:
```json
{ "matcher": "Bash", "hooks": [ { "type": "command", "command": "~/claude-ai-workflow/hooks/resource-ledger.sh", "timeout": 5 } ] }
```

Hook khớp bằng regex nên lệnh bọc ngoài (`make`, script) không bị bắt; xem mục Hạn chế trong cost-model.md.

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
