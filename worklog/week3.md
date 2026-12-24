# Appendix A – Weekly Worklog (Tuần 3: 18/12/2026 – 25/12/2026)

> **Lưu ý:** Mỗi sinh viên cần đạt tối thiểu **8.0 giờ/tuần** (kế hoạch nhóm: 9.0 giờ/tuần/SV).  
> Tổng tiến độ Tuần 3: **7/7 đầu việc (100%)** trên AWS Academy Learner Lab Account dùng chung `5491-0582-2804` (`us-east-1`).

## Tổng hợp giờ Tuần 3

| Sinh viên | MSSV | Giờ kế hoạch | Giờ thực tế đã ghi | Trạng thái |
| :--- | :--- | :---: | :---: | :--- |
| Trần Văn Nhựt Hưng | 24110232 | 9.0h | 9.0h | Đạt (>= 8.0h) |
| Nguyễn Thiện Nhân | 24110291 | 9.0h | 9.0h | Đạt (>= 8.0h) |

## Chi tiết nhật ký làm việc – Hưng (Trần Văn Nhựt Hưng – 24110232)

| Tuần | SV | Ngày | Công việc đã thực hiện (Task performed) | Giờ | AWS Services / Tools | Bằng chứng (Evidence / Git) | Khó khăn & Cách xử lý |
| :---: | :---: | :---: | :--- | :---: | :--- | :--- | :--- |
| Tuần 3 | Hưng | 22/12 | **W3.2:** Viết & deploy Lambda `gameserver-watchdog` (`lambda/watchdog.py`, `LabRole`, Timeout 15s) và tạo 2 EventBridge Rules (`gameserver-watchdog-schedule` 30p & `gameserver-alarm-autostop-fallback`). | 2.0 | AWS Lambda (`LabRole`), Amazon EventBridge, SSM, EC2/S3 | `lambda/watchdog.py`, `docs/w3-monitoring-watchdog.md`, PR #5 (`3a121cc`) | Dùng `Scheduled rules (legacy)` và `LabRole` có sẵn để tuân thủ giới hạn không tạo IAM Role mới trên Learner Lab. |
| Tuần 3 | Hưng | 22/12 | **W3.3:** Tạo CloudWatch Alarm `gameserver-idle-players-zero` (`PlayerCount <= 0` trong 20 phút, `notBreaching`) và CloudWatch Dashboard `AutoGameServer-Dashboard` (4 biểu đồ CPU, Network, PlayerCount, Lambda). | 1.5 | Amazon CloudWatch Alarms & Dashboards | `evidence/w3/cw-alarm.jpg`, `evidence/w3/cw-dashboard.jpg` | Gặp lỗi `explicit deny policy/voc-cancel-cred` khi hết phiên Lab -> bấm Start Lab mở phiên mới và Save Dashboard thành công. |
| Tuần 3 | Hưng | 24/12 | **W3.6:** Viết bộ Terraform IaC `iac/02-serverless-monitoring/` (SSM, Lambda, API GW, S3 Web, EventBridge, CW dùng `data LabRole`), `deploy.sh`, `cleanup.sh` và hoàn thiện `README.md`; cài Terraform CLI và chạy `init`/`validate` thành công. | 2.5 | Terraform v1.10.5, AWS Provider, Bash | `iac/02-serverless-monitoring/*`, `deploy.sh`, `cleanup.sh`, `README.md`, PR #7 (`7bd875d`) | `winget` tải Terraform bị treo -> tải trực tiếp binary HashiCorp; xác nhận `.gitignore` chặn sạch `terraform.tfvars`, `.terraform/` và `.build/`. |
| Tuần 3 | Hưng | 25/12 | **W3.4:** Phối hợp kiểm thử End-to-End toàn hệ thống (*Web -> API -> Lambda -> EC2 -> Game -> CW Dashboard/Logs -> Auto-stop -> S3 Backup*) và review chéo PR #9 (`2918134`, `011680e`) của Nhân. | 2.0 | S3 Web, API GW, Lambda, EC2, CloudWatch, GitHub PR | `evidence/w3/e2e-*.png`, PR #9 (`b5f14fd`) | Đối chiếu khớp nối `outputs.tf` (`instance_id`, `bucket_name`) giữa 2 module Terraform và kiểm tra không lộ credentials/secrets. |
| Tuần 3 | Hưng | 25/12 | **W3.7:** Rà soát và gắn đủ Tag `Project=AutoGameServer` + `Owner=Hung-24110232` cho toàn bộ 8 tài nguyên SV1 qua CloudShell (`tagging-compliance.png` đủ 13 tài nguyên nhóm), tổng hợp `worklog/week3.md` & `docs/Bao_Cao_Tuan_3.docx`. | 1.0 | AWS CloudShell, Resource Groups Tagging API, Word | `evidence/w3/tagging-compliance.png`, `worklog/week3.md`, `docs/Bao_Cao_Tuan_3.docx` | Resource Explorer bị Learner Lab chặn quyền -> chuyển sang kiểm tra & gắn Tag hàng loạt bằng AWS CLI trên CloudShell. |

## Chi tiết nhật ký làm việc – Nhân (Nguyễn Thiện Nhân – 24110291)

| Tuần | SV | Ngày | Công việc đã thực hiện (Task performed) | Giờ | AWS Services / Tools | Bằng chứng (Evidence / Git) | Khó khăn & Cách xử lý |
| :---: | :---: | :---: | :--- | :---: | :--- | :--- | :--- |
| Tuần 3 | Nhân | 21–23/12 | **W3.1:** Cài đặt và cấu hình CloudWatch Agent trên EC2 (`scripts/cw-agent-config.json`, `force_flush_interval: 5s`) đẩy realtime log PaperMC, `minecraft-monitor.service` và `backup.sh` lên CloudWatch Log Group `/gameserver/ec2`. | 2.5 | Amazon CloudWatch Agent, CloudWatch Logs, EC2 | `scripts/cw-agent-config.json`, `evidence/w3/cw-ec2-logs.png`, `cw-backup-logs.png`, PR #4 & PR #6 (`e48f605`) | Bổ sung luồng log cho `backup.sh` để quan sát đầy đủ cả 3 nguồn log tập trung trên `/gameserver/ec2`. |
| Tuần 3 | Nhân | 24/12 | **W3.5:** Viết Terraform IaC modular `iac/01-infra-compute-s3/` (`network`, `security-group`, `compute` + `user-data.sh`, `storage`), dùng `LabInstanceProfile`, chạy test deploy sạch (`plan`, bootstrap EC2, S3 roundtrip) và `terraform destroy`. | 3.5 | Terraform, VPC, SG, EC2, S3 | `iac/01-infra-compute-s3/*`, `docs/w3-5-terraform-spec.md`, `evidence/w3/terraform-*.png`, commit `2918134` | Tách môi trường `w3-clean-test` riêng biệt để test `apply`/`destroy` không ảnh hưởng EC2/S3 vận hành chính. |
| Tuần 3 | Nhân | 25/12 | **W3.4:** Chạy kiểm thử End-to-End trọn vòng đời hệ thống (*Web Start -> vào game Minecraft -> kiểm tra Web PlayerCount & Dashboard -> thoát game -> auto backup & shutdown -> EC2 Stopped*) và lưu đủ 7 ảnh bằng chứng. | 2.0 | Status Web, Minecraft Client, EC2, CloudWatch, S3 | `evidence/w3/e2e-*.png`, commit `011680e` | Kiểm chứng toàn bộ chuỗi tích hợp giữa phần Serverless (Hưng) và Infra/EC2 (Nhân) hoạt động trơn tru. |
| Tuần 3 | Nhân | 25/12 | **W3.7:** Review chéo PR #5 & PR #7 của Hưng, mở PR #9 (`b5f14fd`) merge vào `main`, xác nhận EC2 ở trạng thái `Stopped` và rà soát Tagging Compliance toàn nhóm. | 1.0 | GitHub PR, AWS EC2 | PR #9 (`b5f14fd`), `evidence/w3/e2e-ec2-stopped.png` | Đảm bảo cả 2 module Terraform đều có `.terraform.lock.hcl` và không commit `terraform.tfvars` hay `.tfstate`. |
