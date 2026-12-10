# Auto Start/Stop Game Server on AWS (`mc-aws-server`)

Đồ án môn **Cloud Computing (Đợt 2 – HK1 2026–2027)**  
**Giảng viên hướng dẫn:** Huỳnh Xuân Phụng  
**Môi trường triển khai:** AWS Academy Learner Lab (`us-east-1`)

## 1. Thành viên nhóm & Phân công

| Thành viên | MSSV | Vai trò | Branch Git |
| :--- | :--- | :--- | :--- |
| **Trần Văn Nhựt Hưng** (Hưng) | `24110232` | Serverless, Web UI, Monitoring & Cost | `feat/Hưng-serverless-web` |
| **Nguyễn Thiện Nhân** (Nhân) | `24110291` | Infra, Compute, Game Ops & Storage | `feat/Nhân-infra-game` |

## 2. Mục tiêu đồ án
Xây dựng hệ thống Game Server (**Minecraft PaperMC**) trên AWS EC2 có khả năng:
- **Bật theo nhu cầu (On-demand Start):** Người chơi bấm nút trên Status Web Page → API Gateway (khóa IP) → Lambda kiểm tra token (SSM) → khởi động EC2.
- **Tự động tắt khi không có người chơi (Auto-Stop):** Script `monitor.py` trên EC2 theo dõi số người chơi, đẩy Custom Metric `PlayerCount` lên CloudWatch; nếu `0 player` liên tục **15 phút** sẽ tự backup lần cuối lên S3 rồi dừng EC2.
- **Sao lưu định kỳ & Khôi phục dữ liệu:** EventBridge (`rate(1 hour)`) kích hoạt Lambda `mc_trigger_backup` gọi `backup.py` (RCON `save-off/save-all` → `.tar.gz` → upload Amazon S3 Private Bucket, Lifecycle 7–14 ngày).
- **Tối ưu chi phí & Bảo mật:** Tận dụng đúng giới hạn AWS Academy Learner Lab (`LabRole`, `LabInstanceProfile`), Security Group `mc-server-sg` khóa theo IP nhóm, gắn Tag `Project=AutoGameServer` và `Owner=Hung-24110232` / `Nhan-24110291` cho 100% tài nguyên.

## 3. Cấu trúc thư mục

```text
mc-aws-server/
├── docs/                   # Tài liệu thiết kế, sơ đồ kiến trúc, báo cáo tuần, AI declaration
├── evidence/               # Ảnh chụp minh chứng theo từng tuần (w1/, w2/, w3/, w4/)
├── iac/                    # Mã nguồn Infrastructure as Code (Terraform)
├── lambda/                 # Mã nguồn Python cho AWS Lambda (Hưng)
├── scripts/                # Script cài đặt game, backup/restore S3, idle monitor (Nhân)
├── web/                    # Giao diện Status Web Page (Hưng)
├── worklog/                # Nhật ký công việc hằng tuần (Appendix A)
├── .gitignore              # Chặn commit secrets (.pem, .env, .tfvars, keys...)
└── README.md
```

## 4. Quy ước làm việc trên Git
- **Tuyệt đối không commit** file `.pem`, `.env`, AWS credentials, token hoặc ảnh chụp chứa secret chưa che.
- Mỗi thành viên làm việc trên branch riêng (`feat/Hưng-serverless-web` hoặc `feat/Nhân-infra-game`), tạo Pull Request và review chéo trước khi merge vào `main`.
- Xem chi tiết quy ước kỹ thuật chung tại [docs/design-contract.md](docs/design-contract.md).

## 5. Tiến độ thực hiện
- **Tuần 1 (04/12 – 11/12):** Chốt Interface Contract, khởi tạo repo, thiết kế kiến trúc v1, thiết lập SSM & Lambda khung (Hưng); dựng VPC/SG, S3, EC2 & Game Server (Nhân).
- **Tuần 2 (11/12 – 18/12):** Script backup/restore & idle monitor (Nhân); Lambda control, API Gateway khóa IP, Status Web Page (Hưng).
- **Tuần 3 (18/12 – 25/12):** CloudWatch Agent, EventBridge watchdog, Dashboard/Alarms, tích hợp E2E & IaC.
- **Tuần 4 (25/12 – 01/01):** Kiểm thử đo đạc, Cost Explorer, Báo cáo Final, Video Demo & Cleanup.
