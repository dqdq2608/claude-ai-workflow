# Mô hình chi phí tài nguyên

Workflow trước đây chỉ đo chi phí token LLM. Tài liệu này mô tả thêm chi phí tài nguyên (disk, RAM, GPU, mạng, tiền) và các hook/script/skill kiểm soát chúng. Skill liên quan: [skills/cost-estimate/SKILL.md](../skills/cost-estimate/SKILL.md).

## Phần 1

Hành trình của người dùng: từ lúc chuẩn bị máy đến lúc dọn dẹp.

```mermaid
flowchart TD
  G0["Gate 0: machine-profile.sh"] --> G1["Gate 1: duyệt plan + Resource budget (/cost-estimate)"]
  G1 --> EX["Execute"]
  EX -->|"hook chặn: thiếu disk / đổi stack ngoài plan"| G2["Gate 2: Checkpoint C + Change impact"]
  G2 -->|"approve / alternative"| EX
  G2 -->|"reject"| G1
  EX --> G3["Gate 3: /cost-review + task-stats.sh"]
  G3 --> G4["Gate 4: resource-cleanup.sh (dry-run, rồi --apply)"]
```

### Các Gate

| Gate | Khi nào | Ai đo / đo gì | Người dùng kiểm tra | Tiêu chí |
|---|---|---|---|---|
| Gate 0 | Trước khi bắt đầu | Người dùng chạy `bin/machine-profile.sh` | Disk/RAM/GPU còn trống | Disk trống < 30G → dọn trước (`resource-cleanup.sh`, `docker system df`) |
| Gate 1 | Duyệt plan | `/cost-estimate` chế độ budget điền mục `Resource budget` | Ước tính so với ngân sách theo từng loại chi phí | Duyệt khi mọi dòng có `peak ≤ free − reserve`. Dòng "không ước tính được": người dùng đặt giới hạn hoặc chấp nhận rủi ro |
| Gate 2 | Trong Execute | resource-guard / stack-change-detect chặn → Checkpoint C | Bảng Change impact | Δ < 10% và không có service mới → duyệt nhanh; 10–50% hoặc có service mới → so với giữ nguyên; > 50%, tiền hoặc GPU → cẩn thận, ghi ADR, có thể nghiên cứu thêm |
| Gate 3 | Xong feature | Người dùng chạy `/cost-review` (+ `task-stats.sh`) | Ước tính so với thực tế | \|k − 1\| ≤ 0.3 là ổn; ngoài ngưỡng thì ghi lại k |
| Gate 4 | Dọn dẹp | Người dùng chạy `resource-cleanup.sh` (dry-run, rồi `--apply`) | Những gì sẽ bị xoá | Xoá những gì không project nào còn cần |

### Các mức của Gate 2

| Δ so với hiện tại | Cách xử lý |
|---|---|
| `<10%`, không service mới | Duyệt nhanh |
| `10–50%` hoặc có service mới | So sánh với phương án giữ nguyên |
| `>50%`, tiền hoặc GPU | Cẩn thận: ghi ADR, có thể nghiên cứu thêm |

### Bảng Change impact (5 câu hỏi)

Mỗi lần đổi stack giữa plan, Main điền bảng Change impact trước khi hỏi người dùng:

1. Cái gì đổi (từ → thành)?
2. Vì sao (bằng chứng)?
3. Δ chi phí theo từng loại (bảng D1–D9).
4. Chi phí nếu giữ nguyên.
5. Rollback thế nào và tốn bao nhiêu?

## Phần 2

Cách hệ thống vận hành bên dưới.

```mermaid
flowchart LR
  subgraph PRE["PreToolUse"]
    RG["hooks/resource-guard.sh"]
    SC["hooks/stack-change-detect.sh"]
  end
  subgraph POST["PostToolUse"]
    RL["hooks/resource-ledger.sh"]
  end
  RG -->|"exit 2: thiếu disk"| CPC["Checkpoint C"]
  SC -->|"exit 2: đổi stack ngoài plan"| CPC
  RL --> LED[("ledger: image/volume/compose đã tạo")]
  LED --> CLN["bin/resource-cleanup.sh"]
  SUB["log-subagent.sh"] --> LOG[("agents.log")]
  LOG --> TS["bin/task-stats.sh"] --> TSV[("tasks.tsv")]
  TSV --> CE["skill /cost-estimate"]
  MP["bin/machine-profile.sh"] --> CE
  CE --> BUD["Resource budget trong plan"]
  TSV --> CR["skill /cost-review"]
```

```mermaid
sequenceDiagram
  participant A as Agent (subagent / Main)
  participant RG as resource-guard
  participant SC as stack-change-detect
  participant P as implementation-plan.md
  participant L as resource-ledger
  participant M as Execute session (Main)
  participant U as User
  A->>RG: Bash "docker build ..."
  RG->>RG: df free vs warn (build) / reserve (run)
  alt below threshold
    RG-->>A: exit 2 + df + docker system df
    A-->>M: blocked (resource)
    M->>U: Checkpoint C (budget via /cost-estimate)
  else enough
    RG-->>A: allow
    A->>L: PostToolUse: record build/pulled/compose/volume
  end
  A->>SC: Edit "pyproject.toml"
  SC->>P: plan Approved|In Progress? path in files: of a status: in_progress task?
  alt not planned
    SC-->>A: exit 2 "unplanned stack change"
    A-->>M: blocked (stack change)
    M->>U: Change impact sheet → re-approve
    U-->>M: approve / reject / alternative
    M->>P: add manifest to task files (plan writer only)
  else planned or no active plan
    SC-->>A: allow
  end
```

### Phân loại chi phí đầu vào / đầu ra

| Loại | Gồm | Ý nghĩa |
|---|---|---|
| Chi phí đầu vào | D1–D3 disk, D4 RAM, D5 GPU/VRAM, D6 mạng/thời gian tải, D7 tiền (cloud, API trả phí, licence), quota, chi phí chuyển đổi D9, vận hành (định tính) | Thứ project tiêu thụ để được build và chạy |
| Chi phí đầu ra | D8 token/$ LLM theo task và theo plan, thời gian, tài nguyên còn sót lại (ledger), D10 k thực tế so với ước tính | Thứ đã thực sự tốn, đo sau khi làm |

### Công thức

| Mã | Công thức |
|---|---|
| D1 | Disk cuối = Σ image_uncompressed + volumes + dep_cache + model/dataset |
| D2 | Peak ≈ need + build cache ≈ 1.5–2 × image cuối |
| D3 | Cho phép nếu free − peak ≥ reserve, với reserve = max(10% disk, 10G) |
| D4 | RAM: Σ mem_limit × 1.2 ≤ RAM trống |
| D5 | VRAM = params × bytes/param × 1.2 |
| D6 | Tải = Σ compressed − layer đã có; t = size / băng thông |
| D7 | Tiền = Σ đơn giá × mức dùng |
| D8 | Token = Σ in·p_in + out·p_out + cr·p_cr + cw·p_cw |
| D9 | Δ = cost(mới) − cost(cũ) + switching; switching = số task làm lại × median $/task (cùng lớp) + chi phí re-plan + Δ D1–D7 |
| D10 | k = thực tế / ước tính |

Trong `/cost-estimate` (không phải script):

- **Quy tắc a:** over-provisioned = lớp rủi ro thấp mà model rẻ hơn có FPA ≥ (FPA hiện tại − 0.10) và $/verified thấp hơn; under-powered = lớp rủi ro cao có FPA < 0.8, hoặc chạy > 50 lần gọi API.
- **Quy tắc b:** Σ_lớp n_task × median $/task + median $/plan của Main, báo cáo theo p25–p75.
- **c = D9** (chi phí chuyển đổi ở trên).

## Hạn chế

1. `docker manifest` chỉ cho kích thước nén; trên disk lớn gấp 2–3 lần (hơn nữa với CUDA/ML).
2. Không biết trước layer nào dùng chung với image đã có.
3. Peak khi build (hệ số 1.5–2 của D2) chỉ là quy tắc kinh nghiệm.
4. Kích thước pip/npm không biết được trước khi resolve.
5. Hook khớp bằng regex: lệnh bọc ngoài (`make`, script, alias của `npm i`) không được bắt; mỗi lệnh nặng sau đó kiểm tra lại `df`.
6. Agent song song tranh nhau dung lượng trống (cùng thấy đủ); giảm bằng quy tắc Docker tuần tự.
7. Giá và quota thay đổi; D7 luôn nhập kèm ngày, không hard-code.
8. Token/thời gian dao động lớn; D8/D9/quy tắc b cần ≥ ~10 task mỗi lớp, nếu không thì "không ước tính được" (fixture benchmark chỉ là prior thô).
9. Chi phí học và vận hành dài hạn không đo được bằng script; chỉ ghi định tính trong bảng Change impact.
10. resource-guard không biết kích thước image: build 21.5G khi free ≥ 30G vẫn qua dù peak vượt free; Resource budget ở Gate 1 mới là kiểm soát thật.
