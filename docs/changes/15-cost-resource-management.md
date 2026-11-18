# 15 — Quản lý chi phí tài nguyên (2026-11-18)

## Vấn đề
Workflow chỉ đo chi phí token LLM. Subagent chạy Docker deploy mà không biết disk máy không chứa nổi (`ai-dev:latest` 21.5G trên disk 139G chỉ còn 20G trống → đầy disk). Các lệnh có vẻ chờ nhau (chưa chẩn đoán được nguyên nhân; đã thêm `machine-profile.sh --procs` để chẩn đoán). Rollback để lại image. Không có luồng xử lý khi đổi stack giữa plan.

## Nguyên nhân
- Không có bước nào đo máy hoặc ước tính tài nguyên trước khi duyệt plan.
- Không hook nào kiểm tra disk trước lệnh nặng, hay phát hiện đổi manifest ngoài plan.
- Không ghi lại cái gì đã tạo (image, volume, compose) nên rollback không dọn được.

## Cách sửa
| Thay đổi | File |
|---|---|
| Profile máy: disk/RAM/GPU, `--procs` để xem tiến trình | `bin/machine-profile.sh` |
| Chặn lệnh build/run nặng khi disk dưới ngưỡng (`RG_WARN_GB`, `RG_RESERVE_GB`) | `hooks/resource-guard.sh` |
| Chặn sửa manifest (`pyproject.toml`, ...) ngoài `files:` của task đang chạy → Change impact + duyệt lại | `hooks/stack-change-detect.sh` |
| Ghi ledger image/volume/compose đã tạo | `hooks/resource-ledger.sh` |
| Dọn tài nguyên theo ledger, dry-run mặc định | `bin/resource-cleanup.sh` |
| `tasks.tsv` để ước tính chi phí theo lớp task | `bin/task-stats.sh` |
| Skill `/cost-estimate` (budget mode, điền `Resource budget`) | `skills/cost-estimate/SKILL.md` |
| Tài liệu: hành trình Gate 0–4, công thức, hạn chế | `docs/cost-model.md`, `docs/hooks-sandbox.md`, `docs/cost.md`, `README.md` |

## Bằng chứng
- Test pass: `machine-profile` 16 check, `resource-guard` 129, `stack-change-detect` 64, `resource-ledger` 36, `task-stats` 12.
- `resource-guard` cần 3 lần thử: regex khớp ở bất kỳ đâu trong lệnh gây false positive.

## Chưa làm
- Hook sẽ được đăng ký trong `settings.json` ở một task sau; chưa smoke test hook với subagent/headless.
- `stack-change-detect` bỏ sót `X=1 cargo add`, `env ...`, `npm --prefix`, `uv pip install`, `cp`/`mv` đè lên manifest.
- `resource-ledger` ghi cả chữ `docker` trong chuỗi echo/grep và parse sai `docker volume create -d local data`.
- `resource-cleanup` so ref chính xác (`redis` khác `redis:latest`).
- Đường dương của `--procs` chưa có test.
