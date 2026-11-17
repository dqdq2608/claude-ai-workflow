# 13 — Team plan tự phản biện, Execute headless (2026-11-17)

## Vấn đề
Lúc lập plan, Main hỏi user ở Checkpoint A và B, nên user bị ngắt nhiều lần trước khi thấy một plan hoàn chỉnh. Plan cũng chưa có ai đối chiếu với đúng lời yêu cầu gốc, nên dễ lệch phạm vi hoặc hiểu sai. Execute chạy trong chính phiên của Main, nên context phình to.

## Nguyên nhân
- Mọi điểm bất thường khi lập plan đều chuyển thành câu hỏi cho user, dù nhiều điểm chỉ cần ghi thành assumption.
- Các reviewer chỉ nhìn thiết kế hoặc test, không có agent nào so plan với yêu cầu nguyên văn.
- Bài học khi lập plan chưa có chỗ lưu riêng.
- Execute và lập plan dùng chung một session, trong khi Execute chỉ cần Sonnet.

## Cách sửa
| Thay đổi | File |
|---|---|
| Team plan: Main và reviewer tự phản biện. Hai profile project/feature. Round 1 song song và độc lập; Round 2 chỉ khi có disagree/blocker/conflict, qua SendMessage; không có Round 3. User thấy một plan cuối với "Assumptions to confirm" và "Unresolved disagreements". Ngoại lệ: prompt không nêu sản phẩm thì Main hỏi đúng một câu | `skills/planning-team/PROTOCOL.md` (mới), `skills/feature-workflow/SKILL.md`, `skills/project-init/SKILL.md`, `CLAUDE.md` |
| Bỏ Checkpoint A/B; điều kiện của chúng chuyển vào "Assumptions to confirm" và được nêu lại trong câu trả lời cuối. Checkpoint C và approval gate giữ nguyên | `skills/feature-workflow/SKILL.md`, `skills/project-init/SKILL.md` |
| Agent mới `requirements-critic` (sonnet, read-only; Main nâng lên opus cho profile project): so plan với yêu cầu nguyên văn, tìm scope creep, thiếu sót, hiểu sai, assumption rủi ro | `agents/requirements-critic.md` |
| Bài học khi lập plan ghi vào `~/.claude/lessons.md`, key bắt đầu bằng `plan-`. Main chỉ dán các dòng liên quan vào packet của từng reviewer | `skills/planning-team/PROTOCOL.md`, `skills/feature-workflow/SKILL.md` |
| Execute headless (Hand-off): sau khi duyệt, Main chạy nền `claude -p --model sonnet --permission-mode auto --session-id <uuid> --output-format stream-json --verbose "tiếp tục — headless Execute ..." < /dev/null`. Log ở `~/.claude/logs/exec/`. Dòng cuối của session con là `HANDOFF: done\|checkpoint\|blocked\|failed`. Main chuyển checkpoint cho user và cho session con chạy tiếp bằng `--resume`. Mỗi milestone là một session mới. Dự phòng: `/clear`, `/model`, rồi `tiếp tục — headless Execute` | `skills/feature-workflow/SKILL.md`, `skills/project-init/SKILL.md` |
| Cài đặt: `skills/planning-team/` cần symlink riêng (chạy lại vòng `for d in skills/*/`); cài bằng `cp -r skills/*` thì đã có. Headless cần `lean-ctx allow claude` nếu dùng lean-ctx | `README.md` |
| Cost report: "Repeated agent+task" nhóm theo mã task đầu mô tả (`T<n>`), để lần làm lại có mô tả khác vẫn bị đếm. PROTOCOL: gộp mọi finding của một vòng vào một lần sửa plan | `lib/report.jq`, `skills/planning-team/PROTOCOL.md` |
| Mô tả team plan, agent mới, Execute headless và bảng model | `README.md`, `docs/changes/README.md` |

## Bằng chứng / kiểm tra
- **A1:** `claude -p --model haiku` liệt kê 52 skill, không có `planning-team` và không báo lỗi. Vậy thư mục không có SKILL.md bị bỏ qua.
- **Spike** (thư mục tạm, session `12fe3acb`): `is_error=false`. Hook SessionStart chỉ cho session con tới plan `Approved`. 2 subagent Explore (haiku) chạy song song ở foreground; `agents.log` thêm 2 dòng cùng timestamp. Lệnh bị chặn (`telnet`, exit 126) bị từ chối và session vẫn chạy tiếp. Dòng cuối là `HANDOFF: done`. Không có `Sandbox disabled`. `--resume` giữ được context (session nhớ các số đếm). stream-json + `--verbose` kết thúc bằng event `result`.
- `uuidgen` bị lean-ctx chặn, nên code dùng `/proc/sys/kernel/random/uuid`. Không có `< /dev/null` thì `claude -p` chờ stdin 3 giây.
- **Review:**
  - `architect-reviewer` cho agree-with-changes sau 2 vòng; Round 2 đi qua SendMessage và giữ được context, xác nhận cơ chế của protocol.
  - T3 bị rejected một lần: vai trò session con/cha mơ hồ, hook khiến session cha tự chạy Execute. Đã sửa bằng marker `headless Execute` và quy tắc vai trò.
  - T2, T4, T5 được verified sau khi sửa vài chỗ nhỏ.

## Chưa làm / rủi ro
- Chưa chạy trọn luồng headless trên một feature thật, mới chạy spike.
- Session con chạy ở chế độ auto, không có người duyệt từng lệnh.
- Đóng phiên chat có thể giết session con; khôi phục bằng `tiếp tục` → session con mới.
- Headless không có Neovim diff preview.
- Bài học khi lập plan chỉ bắt đầu tích luỹ từ giờ.
- So chi phí trước và sau bằng `/cost-review` sau vài feature.
