# Tài liệu triển khai Tuần 3 – Watchdog, EventBridge & CloudWatch (W3.2 & W3.3)

- **Người thực hiện:** Trần Văn Nhựt Hưng (`24110232` – SV1)
- **AWS Account dùng chung:** `5491-0582-2804` | **Region:** `us-east-1` (N. Virginia)
- **Tags chuẩn đã gắn:** `Project = AutoGameServer`, `Owner = Hung-24110232`

---

## 1. Lambda Watchdog & Lớp bảo vệ tự tắt thứ 2 (W3.2)

- **Tên hàm:** `gameserver-watchdog`
- **Mã nguồn:** `lambda/watchdog.py`
- **Cấu hình:**
  - Runtime: `Python 3.12` | Architecture: `x86_64`
  - Execution Role: `LabRole` *(có sẵn của AWS Academy Learner Lab, không tạo IAM mới)*
  - Timeout: `15 sec`
  - Environment Variables: `S3_BUCKET = mc-world-backup-24110291`, `GRACE_MINUTES = 20`
- **Chức năng chính:**
  1. **Xử lý sự kiện CloudWatch Alarm (`CloudWatch Alarm State Change`):** Khi Alarm `gameserver-idle-players-zero` chuyển sang trạng thái `ALARM`, Lambda đọc `/gameserver/instance_id` từ SSM, kiểm tra EC2 đang `running` và xác minh lại `PlayerCount` 5 phút gần nhất (tránh tắt nhầm nếu có người chơi mới vào), sau đó gọi `ec2:StopInstances` như **lớp bảo vệ thứ 2** phòng trường hợp script `idle_monitor.py` trên EC2 gặp sự cố.
  2. **Xử lý lịch chạy định kỳ (`EventBridge Schedule`):** Kiểm tra trạng thái EC2, độ tuổi bản sao lưu `.tar.gz` gần nhất trên S3 (`backups/`) và phát hiện trường hợp server chạy rảnh quá `20 phút` với `PlayerCount == 0`, đồng thời ghi log JSON có cấu trúc lên CloudWatch Logs.

---

## 2. Cấu hình Amazon EventBridge Rules (W3.2)

| Tên Rule | Loại Rule | Cấu hình kích hoạt | Target |
| :--- | :--- | :--- | :--- |
| `gameserver-watchdog-schedule` | Scheduled Rule (Event bus `default`) | `rate(30 minutes)` | Lambda `gameserver-watchdog` |
| `gameserver-alarm-autostop-fallback` | Event Pattern (Event bus `default`) | `source: aws.cloudwatch`, `detail-type: CloudWatch Alarm State Change`, `alarmName: gameserver-idle-players-zero`, `state.value: ALARM` | Lambda `gameserver-watchdog` |

- **Bằng chứng:** `evidence/w3/eventbridge-rules.png`

---

## 3. CloudWatch Alarm & CloudWatch Dashboard (W3.3)

### 3.1. CloudWatch Alarm (`gameserver-idle-players-zero`)
- **Metric theo dõi:** Custom Namespace `GameServer/Metrics` → `PlayerCount` (`Dimension: InstanceId = i-0a83e31f2de7f195e`).
- **Điều kiện kích hoạt:** `Maximum <= 0` trong **4/4 chu kỳ × 5 phút** (`20 phút` liên tục).
  - *Lý do chọn 20 phút:* Lớn hơn ngưỡng `15 phút` của `idle_monitor.py` trên EC2 để ưu tiên script trên EC2 tự backup lần cuối rồi tắt máy trước; Alarm chỉ đóng vai trò lớp dự phòng nếu script trên EC2 bị treo.
- **Missing data treatment:** `Treat missing data as good (not breaching)` để không báo động giả khi EC2 đang ở trạng thái `Stopped`.
- **Bằng chứng:** `evidence/w3/cw-alarm.png`

### 3.2. CloudWatch Dashboard (`AutoGameServer-Dashboard`)
Gom **4 biểu đồ trực quan** trên cùng một màn hình phục vụ giám sát và trình bày Demo:
1. **Minecraft Online Players:** `GameServer/Metrics → PlayerCount (Max)` (`i-0a83e31f2de7f195e`).
2. **EC2 CPU Utilization:** `AWS/EC2 → CPUUtilization (Average)` (`i-0a83e31f2de7f195e`).
3. **EC2 Network Traffic (In / Out):** `AWS/EC2 → NetworkIn & NetworkOut (Sum)` (`i-0a83e31f2de7f195e`).
4. **AWS Lambda Invocations & Errors:** Theo dõi số lượt gọi và lỗi của cả hai hàm `gameserver-control` và `gameserver-watchdog`.
- **Bằng chứng:** `evidence/w3/cw-dashboard.png`
