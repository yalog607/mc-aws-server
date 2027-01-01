# Phân tích Chi phí & Tối ưu Hóa (24/7 vs On-demand) – Tuần 4 (W4.3)

- **Người thực hiện:** Trần Văn Nhựt Hưng (`24110232` – SV1)
- **Ngày ghi nhận:** 01/01/2027 (sau khi hoàn tất kiểm thử W4 & quay Video Demo)
- **Môi trường:** AWS Academy Learner Lab – Account `5491-0582-2804`, Region `us-east-1`

---

## 1. Chi phí thực tế ghi nhận trên AWS Academy Learner Lab

- **Tổng ngân sách thực tế đã sử dụng (tính đến 01/01/2027, sau trọn 4 tuần triển khai, kiểm thử & quay Video Demo):**
  - **`$3.10 / $50.00`** (**6.2% ngân sách Lab**) — chứng minh cơ chế **Auto Start/Stop theo người chơi** giúp giữ chi phí thực tế ở mức cực thấp dù sử dụng EC2 `t3.medium` (2 vCPU, 4 GB RAM).
  - **Bằng chứng:** [cost-learner-lab-budget.jpg](../evidence/w4/cost-learner-lab-budget.jpg)
- **Giới hạn môi trường Learner Lab đối với AWS Cost Explorer:**
  - Khi truy cập **Billing and Cost Management → Cost Explorer** (để lọc theo `Service` và `Tag: Project`), role `voclabs` của AWS Academy Learner Lab bị chặn quyền IAM (`You do not have access to this page to view cost and usage details`).
  - Nhóm đã ghi nhận trung thực giới hạn này làm bằng chứng ([cost-explorer-lab-restriction.jpg](../evidence/w4/cost-explorer-lab-restriction.jpg)), đồng thời đảm bảo **100% Tagging Compliance (`13/13` tài nguyên gắn đủ `Project = AutoGameServer` và `Owner`)** ([tagging-compliance.png](../evidence/w3/tagging-compliance.png)) để sẵn sàng cho Cost Allocation Tags trên tài khoản AWS Production, và sử dụng bảng giá chuẩn AWS Region `us-east-1` để phân tích chi phí theo Service & theo Tag bên dưới.

---

## 2. Phân bổ tài nguyên theo Tag (`Project = AutoGameServer`)

| Tag `Owner` | Số tài nguyên | Các dịch vụ chịu phí chính |
| :--- | :---: | :--- |
| `Nhan-24110291` | 5 | EC2 `t3.medium` (compute), EBS `gp3` (storage), S3 Private Backup (`mc-world-backup-24110291`), Security Group |
| `Hung-24110232` | 8 | Lambda (`server_control`, `watchdog`), API Gateway REST, S3 Static Web (`mc-status-web-24110232`), CloudWatch Alarm, SSM Parameter Store (3 tham số) |
| **Tổng cộng** | **13** | **100% tài nguyên gắn tag chuẩn `Project = AutoGameServer`** |

---

## 3. So sánh chi phí ước tính: Chạy 24/7 vs On-demand (2 giờ/ngày)

Áp dụng đơn giá chính thức **AWS Region `us-east-1` (N. Virginia)** cho kịch bản nhóm sinh viên chơi trung bình **2 giờ/ngày (~60 giờ/tháng)** so với vận hành truyền thống **24/7 (730 giờ/tháng)**:

| Dịch vụ AWS | Cấu hình & Đơn giá (`us-east-1`) | Chạy 24/7 (730 giờ/tháng) | On-demand (60 giờ/tháng) | Chênh lệch / Ghi chú |
| :--- | :--- | :---: | :---: | :--- |
| **Amazon EC2** | `t3.medium` (`$0.0416` / giờ) | **$30.37** | **$2.50** | Giảm **91.8%** phí compute nhờ `idle_monitor.py` + Watchdog |
| **Amazon EBS** | `gp3` 30 GB (`$0.08` / GB-tháng) | $2.40 | $2.40 | Giữ cố định để bảo toàn OS & dữ liệu world khi EC2 `stopped` |
| **Amazon S3** | Backup (~22.24 MB/bản, < 5 GB) + Web UI (`$0.023` / GB-tháng) | $0.12 | $0.12 | Lifecycle tự xóa backup cũ trên `backups/` tránh phình dung lượng |
| **Lambda + API GW + EventBridge** | Pay-per-use (~vài trăm request & 1.440 lần watchdog/tháng) | $0.00 | < $0.05 | Nằm gọn trong ngưỡng miễn phí / chi phí không đáng kể |
| **Amazon CloudWatch** | 1 Custom Metric (`$0.30`) + 1 Alarm (`$0.10`) + Logs (< 1 GB) | ~$0.50 | ~$0.50 | Chỉ đẩy metric `PlayerCount` khi EC2 đang chạy |
| **TỔNG CHI PHÍ / THÁNG** | | **~$33.39 / tháng** | **~$5.57 / tháng** | **Tiết kiệm ~83.3% (~$27.82 / tháng)** |

---

## 4. Các kỹ thuật tối ưu chi phí đã áp dụng trong hệ thống

1. **Auto-Stop 2 lớp (Primary + Fallback):**
   - Lớp 1: `idle_monitor.py` trên EC2 tự backup world lên S3 và gọi `StopInstances` sau 15 phút không có người chơi.
   - Lớp 2: CloudWatch Alarm (`20 phút`) + EventBridge + Lambda `gameserver-watchdog` dự phòng dừng EC2 nếu script trên máy chủ gặp sự cố.
2. **S3 Lifecycle Rule:** Tự động hết hạn các bản backup cũ dưới prefix `backups/`, kiểm soát dung lượng S3 ổn định.
3. **Kiến trúc Serverless cho tầng điều khiển:** Dùng S3 Static Website + API Gateway + Lambda thay vì dựng thêm một server Web 24/7 (~$0/tháng khi không có người dùng).
4. **Tagging Compliance 100% & Cleanup Script (`cleanup.sh` / `terraform destroy`):** Đảm bảo theo dõi chi phí chính xác theo từng thành viên (`Owner`) và dọn sạch tài nguyên thử nghiệm sau khi test.
