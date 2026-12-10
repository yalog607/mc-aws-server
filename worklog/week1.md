# Appendix A – Weekly Worklog (Tuần 1: 04/12/2026 – 11/12/2026)

> **Lưu ý:** Mỗi sinh viên cần đạt tối thiểu **8.0 giờ/tuần** (kế hoạch nhóm: 9.0 giờ/tuần/SV).  
> File này lưu bản ghi của **Trần Văn Nhựt Hưng (24110232)**. Phần của Nhân (Nguyễn Thiện Nhân) sẽ được Nhân bổ sung sau khi hoàn thành các task W1.4–W1.6.

## Tổng hợp giờ Tuần 1

| Sinh viên | MSSV | Giờ kế hoạch | Giờ thực tế đã ghi | Trạng thái |
| :--- | :--- | :---: | :---: | :--- |
| Trần Văn Nhựt Hưng | 24110232 | 9.0h | 9.0h | Đạt (>= 8.0h) |
| Nguyễn Thiện Nhân | 24110291 | 9.0h | *(Chờ Nhân cập nhật)* | Đang thực hiện |

## Chi tiết nhật ký làm việc – Hưng (Trần Văn Nhựt Hưng)

| Tuần | SV | Ngày | Công việc đã thực hiện (Task performed) | Giờ | AWS Services / Tools | Bằng chứng (Evidence / Git) | Khó khăn & Cách xử lý |
| :---: | :---: | :---: | :--- | :---: | :--- | :--- | :--- |
| Tuần 1 | Hưng | 05/12 | **W1.1:** Họp nhóm thống nhất đề tài, chọn Minecraft PaperMC, Region `us-east-1`, Terraform, quy ước Tag, S3 path, Custom Metric, SSM keys và viết `docs/design-contract.md`. | 1.0 | GitHub, Google Sheets | `docs/design-contract.md` | Cần đảm bảo quy ước không tạo IAM Role mới do giới hạn Learner Lab -> thống nhất dùng `LabRole` và `LabInstanceProfile`. |
| Tuần 1 | Hưng | 07/12 | **W1.2:** Khởi tạo Git repository `mc-aws-server`, thiết lập cấu trúc thư mục chuẩn, `.gitignore` chặn file nhạy cảm, viết `README.md`, khung `worklog/week1.md` và `docs/ai-declaration.md`. | 1.5 | Git, GitHub | `README.md`, `.gitignore`, `worklog/week1.md`, `docs/ai-declaration.md` | Kiểm tra kỹ `.gitignore` để chặn `.pem`, `.env`, `.tfstate`, `.tfvars` ngay từ đầu tránh lộ secret. |
| Tuần 1 | Hưng | 09/12 | **W1.3:** Vẽ sơ đồ Architecture Diagram v1 bằng draw.io (icon AWS chuẩn), viết bảng giải thích lý do chọn 6 dịch vụ bắt buộc và phân tích các giới hạn của AWS Academy Learner Lab. | 3.0 | draw.io, AWS Docs | `docs/architecture-v1.drawio`, `docs/architecture-v1.png`, `docs/architecture-v1.md` | Sắp xếp luồng giữa phần Serverless (Hưng) và Infra/EC2 (Nhân) rõ ràng để cả 2 dễ đối chiếu khi code tuần 2. |
| Tuần 1 | Hưng | 10/12 | **W1.7:** Tạo 3 tham số trong AWS Systems Manager Parameter Store (`/gameserver/instance_id`, `/gameserver/allowed_ips`, `/gameserver/start_token` dạng SecureString) có gắn Tag chuẩn. | 1.5 | AWS SSM Parameter Store | `evidence/w1/ssm-params.png` | Chưa có Instance ID thật từ Nhân -> tạo giá trị placeholder để chuẩn bị sẵn cấu trúc, sẽ cập nhật sau khi Nhân hoàn thành W1.6. |
| Tuần 1 | Hưng | 10/12 | **W1.8:** Viết code Lambda khung `lambda/health_check_w1.py` (Python 3.12), deploy lên AWS Lambda dùng `LabRole`, gắn Tag và test gọi `ec2:DescribeInstances` thành công. | 1.0 | AWS Lambda, EC2 API, SSM | `lambda/health_check_w1.py`, `evidence/w1/lambda-test-w1.png` | Lưu ý chọn Existing Role `LabRole` thay vì để Lambda tự tạo role mới (vì Learner Lab không cho phép tạo IAM Role). |
| Tuần 1 | Hưng | 10/12 | **W1.9:** Tổng hợp Worklog Tuần 1, cập nhật AI Usage Declaration và hoàn thiện file Báo cáo Checkpoint Tuần 1. | 1.0 | Git, Markdown | `docs/bao-cao-tuan-1.md`, `worklog/week1.md` | Chờ ghép thêm phần kết quả & ảnh EC2 stopped từ Nhân trước khi nộp bản hoàn chỉnh. |

## Chi tiết nhật ký làm việc – Nhân (Nguyễn Thiện Nhân)
*(Chờ Nhân bổ sung các task W1.1, W1.4, W1.5, W1.6, W1.9)*
