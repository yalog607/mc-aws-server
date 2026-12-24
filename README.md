# Auto Start/Stop Game Server on AWS (`mc-aws-server`)

Đồ án môn **Cloud Computing (Đợt 2 – HK1 2026–2027)**  
**Giảng viên hướng dẫn:** Huỳnh Xuân Phụng  
**Môi trường triển khai:** AWS Academy Learner Lab (`us-east-1` – N. Virginia)

---

## 1. Thành viên nhóm & Phân công

| Thành viên | MSSV | Vai trò chính | Branch Git |
| :--- | :--- | :--- | :--- |
| **Trần Văn Nhựt Hưng** (SV1) | `24110232` | Serverless (Lambda, API Gateway), Status Web UI, EventBridge, CloudWatch Dashboard/Alarms, IaC Serverless, Cost & Báo cáo | `nhhung` |
| **Nguyễn Thiện Nhân** (SV2) | `24110291` | Hạ tầng (VPC/SG), EC2 `t3.medium`, Minecraft PaperMC & `systemd`, S3 Backup/Restore, `idle_monitor.py`, CloudWatch Agent, IaC Infra | `dylan` |

---

## 2. Kiến trúc & Tính năng chính

Hệ thống vận hành máy chủ **Minecraft PaperMC** trên AWS EC2 theo cơ chế **On-demand Start / Auto-Stop / Auto-Backup** tuân thủ 100% giới hạn **AWS Academy Learner Lab** (không tạo IAM Role mới, dùng `LabRole` & `LabInstanceProfile`):

1. **Khởi động theo nhu cầu (On-demand Start):** Người chơi mở **Status Web Page** (S3 Static Website) → gọi **Amazon API Gateway** (REST API khóa IP `/32` + CORS) → **AWS Lambda `gameserver-control`** (kiểm tra IP + `start_token` từ **SSM Parameter Store `SecureString`**, chặn Start trùng lặp) → gọi `ec2:StartInstances`.
2. **Tự động khởi chạy & chơi game:** Khi EC2 `t3.medium` bật lên, `systemd` (`minecraft.service`) tự chạy PaperMC 26.3; Security Group `mc-server-sg` chỉ mở TCP `22` & `25565` cho IP `/32` của nhóm.
3. **Tự động sao lưu & tắt máy (2 lớp bảo vệ):**
   - **Lớp 1 (trên EC2):** `scripts/idle_monitor.py` chạy mỗi 1 phút qua `systemd` timer, đếm người chơi qua RCON, đẩy Custom Metric `GameServer/Metrics → PlayerCount` lên CloudWatch; nếu `0 player` liên tục **15 phút** (sau `grace period` 10 phút) sẽ chạy `scripts/backup.sh` nén world `.tar.gz` lên **S3 Private Bucket** (SSE-S3, Lifecycle 7 ngày) rồi `systemctl poweroff`.
   - **Lớp 2 (bên ngoài EC2):** **CloudWatch Alarm** (`gameserver-idle-players-zero`: `PlayerCount <= 0` trong **20 phút**, `notBreaching`) + **Amazon EventBridge** (2 rules: Schedule 30p & Alarm State Change) kích hoạt **Lambda `gameserver-watchdog`** dừng EC2 dự phòng nếu script trên EC2 bị treo.
4. **Giám sát tập trung:** **CloudWatch Agent** (`scripts/cw-agent-config.json`) đẩy realtime log PaperMC, `minecraft-monitor` và backup lên `/gameserver/ec2`; **CloudWatch Dashboard** (`AutoGameServer-Dashboard`) hiển thị CPU, Network, `PlayerCount` và Lambda Invocations/Errors.

---

## 3. Cấu trúc thư mục

```text
mc-aws-server/
├── docs/                          # Sơ đồ kiến trúc, tài liệu kỹ thuật & báo cáo tuần
├── evidence/                      # Ảnh chụp bằng chứng AWS theo từng tuần (w1/, w2/, w3/, w4/)
├── iac/
│   ├── 01-infra-compute-s3/       # Terraform module VPC/SG, EC2, S3 Backup (SV2 – W3.5)
│   └── 02-serverless-monitoring/  # Terraform module SSM, Lambda, API GW, S3 Web, CW, EventBridge (SV1 – W3.6)
├── lambda/
│   ├── health_check_w1.py         # Lambda kiểm tra kết nối SSM/EC2 Tuần 1
│   ├── server_control.py          # Lambda GET /status & POST /start (W2.3)
│   └── watchdog.py                # Lambda Watchdog & Alarm Auto-Stop dự phòng (W3.2)
├── scripts/                       # backup.sh, restore.sh, idle_monitor.py, minecraft_rcon.py, systemd units, cw-agent-config.json
├── web/                           # Status Web Page (index.html, style.css, app.js)
├── worklog/                       # Nhật ký công việc hằng tuần (Appendix A)
├── deploy.sh                      # Script triển khai tự động phần Serverless & Monitoring bằng Terraform
├── cleanup.sh                     # Script dừng EC2 và dọn dẹp tài nguyên AWS cuối kỳ
├── .gitignore                     # Chặn commit .pem, .env, .tfstate, .tfvars, credentials
└── README.md
```

---

## 4. Yêu cầu tiên quyết (Prerequisites)

- Tài khoản **AWS Academy Learner Lab** đang ở trạng thái Active (đã cấu hình `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` cho phiên Lab hiện tại).
- Công cụ cài sẵn trên máy: **Terraform >= 1.5**, **AWS CLI v2**, **Git**, **Bash** (Git Bash / WSL / Linux).
- Phần hạ tầng EC2 & S3 Backup (`iac/01-infra-compute-s3` hoặc triển khai sẵn) đã có `instance_id` và `backup_bucket_name`.

---

## 5. Hướng dẫn triển khai (Deploy)

### Bước 1: Chuẩn bị file biến Terraform (không commit file này lên Git)
```bash
cp iac/02-serverless-monitoring/terraform.tfvars.example iac/02-serverless-monitoring/terraform.tfvars
```
Mở `iac/02-serverless-monitoring/terraform.tfvars` và điền đúng thông số thật:
- `instance_id`: EC2 Instance ID của game server (vd: `i-0a83e31f2de7f195e`)
- `backup_bucket_name`: tên S3 Backup Bucket (vd: `mc-world-backup-24110291`)
- `web_bucket_name`: tên S3 Bucket host Web (phải duy nhất toàn cầu)
- `allowed_ips`: danh sách Public IPv4 của nhóm (tra tại `https://checkip.amazonaws.com`)
- `start_token`: chuỗi mật khẩu mạnh cho `POST /start`

### Bước 2: Chạy triển khai tự động bằng `deploy.sh`
```bash
chmod +x deploy.sh cleanup.sh
./deploy.sh
```
Script sẽ lần lượt chạy `aws sts get-caller-identity`, `terraform init`, `terraform validate`, `terraform plan`, `terraform apply` (tự động đóng gói Lambda, tạo SSM, REST API Gateway khóa IP, EventBridge Rules, CloudWatch Alarm/Dashboard, upload Web UI lên S3 kèm tự động điền `API_BASE_URL`) và in ra `api_invoke_url` + `status_web_url`.

---

## 6. Kiểm thử nhanh sau khi Deploy

```bash
API="<api_invoke_url_từ_terraform_output>"

# 1. Kiểm tra trạng thái từ IP hợp lệ -> 200 OK
curl -i "$API/status"

# 2. Kiểm tra chặn token sai -> 401 Unauthorized
curl -i -X POST "$API/start" -H "X-Start-Token: sai-token"

# 3. Khởi động server với token đúng -> 200 OK (gọi lần 2 khi đang chạy -> chặn Start trùng)
curl -i -X POST "$API/start" -H "X-Start-Token: <YOUR_START_TOKEN>"
```
Mở `status_web_url` trên trình duyệt để kiểm tra trạng thái, nút **Copy IP**, `PlayerCount`, `Last Backup` và nút **Start Server**.

> **Lưu ý khi IP mạng cá nhân thay đổi:** Cập nhật IP mới trong `terraform.tfvars` (`allowed_ips`) rồi chạy lại `./deploy.sh` (và cập nhật Security Group `mc-server-sg`), tuyệt đối không mở `0.0.0.0/0`.

---

## 7. Hướng dẫn dọn dẹp tài nguyên (Cleanup)

Để tránh phát sinh chi phí sau khi kết thúc demo / môn học, chạy:
```bash
./cleanup.sh
```
Script sẽ:
1. Gọi `aws ec2 stop-instances` dừng máy chủ EC2 nếu đang chạy.
2. Chạy `terraform destroy -auto-approve` gỡ sạch toàn bộ tài nguyên trong `iac/02-serverless-monitoring/` (SSM, Lambda, API Gateway, S3 Status Web, EventBridge Rules, CloudWatch Alarm & Dashboard).
3. Kiểm tra lại trên AWS EC2 Console & Resource Groups Tag Editor (`Project = AutoGameServer`) để xác nhận không còn tài nguyên chạy ngầm.

---

## 8. Quy ước bảo mật & Git Workflow
- **IAM Learner Lab:** Không tạo IAM User/Role/Policy mới; Lambda dùng `LabRole`, EC2 dùng `LabInstanceProfile`.
- **Tagging:** 100% tài nguyên gắn `Project = AutoGameServer` và `Owner = Hung-24110232` hoặc `Nhan-24110291`.
- **Git:** Tuyệt đối không commit `.pem`, `.env`, `terraform.tfvars`, `*.tfstate`, credentials. Mọi thay đổi đều mở Pull Request từ nhánh riêng (`nhhung`, `dylan`) để review chéo trước khi merge vào `main`.
