# Báo cáo các đợt thay đổi

Mỗi file là một đợt: vấn đề, nguyên nhân, cách sửa, bằng chứng và cách kiểm tra. Số tiền là **ước tính** theo `lib/pricing.jq`, không phải hoá đơn.

| # | Ngày | Đợt | Commit |
|---|---|---|---|
| 1 | 2026-11-14 | [Giám sát agent bằng hook log](01-hook-log.md) | `dc5340e`, `d6397d3`, `3256a1a` |
| 2 | 2026-11-14 | [Chặn polling bằng `sleep`](02-block-sleep-polling.md) | `fc4a12c` |
| 3 | 2026-11-14 | [Tách cột token, thêm chi phí, cách làm tiếp](03-cost-columns-resume.md) | `f89ab69` |
| 4 | 2026-11-14 | [Cost report và `/cost-review`](04-cost-report.md) | `056b511` |
| 5 | 2026-11-14 | [Definition of Done](05-definition-of-done.md) | `f1a8656` |
| 6 | 2026-11-14 | [Vừa làm vừa học](06-learning.md) | `061d36d` |
| 7 | 2026-11-15 | [Giảm chi phí, tăng tự chủ, sandbox](07-cost-autonomy-sandbox.md) | `a203dd7`, `e879f81` |
| 8 | 2026-11-15 | [Diagram C4/sequence làm bản đồ code](08-diagrams-code-map.md) | `53bbd78` |
| 9 | 2026-11-15 | [Skill `/code-map` cho codebase cũ](09-code-map-skill.md) | xem git log |
| 10 | 2026-11-15 | [Giữ context của Main nhỏ](10-lean-main-context.md) | xem git log |
| 11 | 2026-11-15 | [Git: fetch + rebase, chỉ merge qua PR](11-git-guard.md) | xem git log |
| 12 | 2026-11-15 | [So sánh chi phí theo phiên bản workflow](12-workflow-version-metrics.md) | xem git log |
| 13 | 2026-11-17 | [Team plan tự phản biện, Execute headless](13-planning-team.md) | xem git log |
| 14 | 2026-11-17 | [Chỉ số kết quả, benchmark và commit theo task](14-metrics-benchmark-commits.md) | xem git log |
| 15 | 2026-11-18 | [Quản lý chi phí tài nguyên](15-cost-resource-management.md) | xem git log |
| 16 | 2026-11-18 | [Tự chạy cost-estimate, tự link skill, Options format](16-auto-estimate-skills-options.md) | `d74ca61`, `e0edcaf`, `3ea53db` |
| 17 | 2026-11-19 | [Cost report theo milestone, cost-estimate khi đổi stack](17-milestone-cost-reports.md) | `2b63c3e`, `2dd80bb`, `fb45e73`, `d090acd`, `2036592` |
| 18 | 2026-12-16 | [Sơ đồ cho người review, Playwright E2E](18-diagrams-and-playwright.md) | xem git log |
| 19 | 2026-12-17 | [Chạy full suite trong verify, review và phase gate](19-verify-full-suite.md) | `5a4e1d6`, `9e59266` |

Mẫu cho đợt mới: `## Vấn đề` · `## Nguyên nhân` · `## Cách sửa` · `## Bằng chứng / kiểm tra` · `## Chưa làm / rủi ro`.
