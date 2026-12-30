# Bản nháp Báo cáo Cuối kỳ – Phần SV1 (Chương 1 – Chương 6)

> **Ghi chú biên soạn:** Tài liệu này chứa trọn bộ nội dung **Chương 1, Chương 2, Chương 3 (SV1), Chương 4 (SV1), Chương 5 (SV1) và Chương 6 (100% SV1)** do **Trần Văn Nhựt Hưng (`24110232`)** biên soạn, sẵn sàng ghép cùng phần **SV2 (Nguyễn Thiện Nhân – `24110291`)** để xuất thành `Final_Report.docx` / `Final_Report.pdf` (dự kiến 22–26 trang, đúng chuẩn Rubric 15–30 trang).

---

## CHƯƠNG 1: GIỚI THIỆU ĐỀ TÀI (INTRODUCTION)

### 1.1. Đặt vấn đề
Các máy chủ trò chơi nhiều người chơi như Minecraft (PaperMC) thường tiêu tốn lượng tài nguyên tính toán đáng kể (tối thiểu 2 vCPU và 4 GB RAM, tương đương Amazon EC2 `t3.medium`). Nếu duy trì máy chủ hoạt động liên tục 24/7 (730 giờ/tháng) trong khi nhóm người chơi thực tế chỉ trực tuyến trung bình khoảng 2 giờ/ngày (~60 giờ/tháng), hơn **90% thời gian chạy máy là nhàn rỗi**, gây lãng phí lớn về chi phí điện toán đám mây. Ngược lại, nếu phải bật/tắt máy chủ thủ công qua AWS Management Console thì bất tiện, đòi hỏi chia sẻ quyền quản trị AWS cho nhiều người chơi và tiềm ẩn rủi ro mất dữ liệu thế giới (world) nếu tắt máy đột ngột khi chưa lưu.

### 1.2. Mục tiêu đề tài
Đề tài **"A Game Server (Minecraft/Minetest) That Automatically Starts and Stops Based on Players"** hướng tới xây dựng một hệ thống hoàn chỉnh trên nền tảng AWS đáp ứng 5 mục tiêu cốt lõi:
1. **Khởi động theo nhu cầu (On-demand Start):** Người chơi được cấp quyền có thể tự bật máy chủ Minecraft thông qua trang Web trạng thái (Status Web Page) mà không cần đăng nhập AWS Console.
2. **Tự động sao lưu & tắt máy khi nhàn rỗi (Auto-Backup & Auto-Stop):** Hệ thống theo dõi số lượng người chơi (`PlayerCount`) theo thời gian thực; khi không có người chơi trong ngưỡng thời gian quy định, tự động sao lưu dữ liệu world lên Amazon S3 và dừng EC2 an toàn.
3. **Dự phòng hai lớp & giám sát tập trung (Fallback & Observability):** Thiết lập lớp dự phòng tự tắt bằng CloudWatch Alarm + EventBridge + Lambda Watchdog, đồng thời thu thập tập trung log và chỉ số lên CloudWatch Dashboard.
4. **Bảo mật theo nguyên tắc quyền tối thiểu (Least Privilege):** Khóa truy cập theo IP Whitelist (`/32` cho API Gateway và CIDR `>= /8` cho Security Group), xác thực bằng token lưu trong SSM `SecureString`, mã hóa EBS/S3, không tạo mới IAM User/Role (tuân thủ giới hạn AWS Academy Learner Lab).
5. **Hạ tầng dưới dạng mã (Infrastructure as Code):** Mã hóa toàn bộ hạ tầng bằng Terraform (chia 2 module độc lập) kèm script triển khai/dọn dẹp tự động nhằm tái lập môi trường sạch và kiểm soát chi phí.

### 1.3. Phạm vi triển khai (Phase 1) và định hướng mở rộng (Phase 2–3)
- **Phạm vi Phase 1 (Đã hoàn thành trong 4 tuần):** Triển khai trên môi trường AWS Academy Learner Lab (Account `5491-0582-2804`, Region `us-east-1`), bao gồm 01 EC2 `t3.medium` chạy PaperMC, S3 Private Backup kèm Lifecycle, S3 Static Status Web, REST API Gateway khóa IP, 02 AWS Lambda (`gameserver-control` & `gameserver-watchdog`), SSM Parameter Store, CloudWatch (Agent Logs, Custom Metric, Alarm, Dashboard), EventBridge (2 Rules) và 02 bộ Terraform IaC.
- **Định hướng mở rộng Phase 2–3 (Ngoài phạm vi Lab):** Gắn tên miền cố định với Amazon Route 53 + HTTPS CloudFront cho Status Web, tích hợp Discord Bot để bật/tắt và nhận thông báo trạng thái máy chủ, sử dụng EC2 Spot Instance hoặc Auto Scaling kết hợp EFS để tối ưu sâu hơn chi phí và tính sẵn sàng.

---

## CHƯƠNG 2: KIẾN TRÚC HỆ THỐNG (ARCHITECTURE)

### 2.1. Sơ đồ kiến trúc tổng quan (Final Architecture)
Sơ đồ kiến trúc cuối cùng khớp 100% với hạ tầng thực tế đã triển khai trên AWS Account `5491-0582-2804` (`us-east-1`):

![Final AWS Architecture](architecture-final.png)

### 2.2. Các luồng hoạt động chính của hệ thống
1. **Luồng xem trạng thái & Khởi động On-demand (Luồng 1 → 4):**
   - Người chơi mở Status Web Page trên S3 (`mc-status-web-24110232`). Trình duyệt tự động gọi định kỳ `GET /status` qua API Gateway (`b8epvix3zg`).
   - API Gateway kiểm tra Resource Policy (`aws:SourceIp` thuộc danh sách `/32`). Nếu hợp lệ, chuyển tiếp tới Lambda `gameserver-control` (`LabRole`).
   - Lambda đọc `instance_id` từ SSM Parameter Store, gọi `ec2:DescribeInstances`, `cloudwatch:GetMetricStatistics` (`PlayerCount`) và `s3:ListObjectsV2` (bản backup gần nhất) để trả về JSON trạng thái.
   - Khi người chơi nhập `X-Start-Token` và bấm **Start Server**, `POST /start` xác thực token với SSM `/gameserver/start_token` (`SecureString`), kiểm tra trạng thái EC2 (chặn Start trùng nếu đang `pending`/`running`), sau đó gọi `ec2:StartInstances`.
2. **Luồng kết nối chơi game & sao lưu (Luồng 5 → 6):**
   - Khi EC2 chuyển sang `running`, dịch vụ `systemd` tự khởi động PaperMC trên cổng TCP `25565`. Người chơi lấy Public IP mới từ Status Web để kết nối (được kiểm soát qua Security Group chỉ cho phép CIDR `>= /8`).
   - Script `backup.sh` dùng `flock` chống chạy song song, gửi lệnh RCON `save-off`/`save-all`, nén thư mục world thành `.tar.gz` và tải lên S3 Private Bucket (`mc-world-backup-24110291`, prefix `backups/`).
3. **Luồng giám sát & Tự động dừng 2 lớp (Luồng 7 → 8):**
   - **Lớp 1 (Primary trên EC2):** `idle_monitor.py` chạy định kỳ mỗi phút qua `systemd timer`, đẩy Custom Metric `PlayerCount` lên CloudWatch (`GameServer/Metrics`). Nếu `PlayerCount == 0` kéo dài đủ 15 phút (`900s`, sau grace period `600s`), script tự chạy `backup.sh` lần cuối và gọi `ec2:StopInstances`.
   - **Lớp 2 (Fallback Serverless):** Nếu script trên EC2 bị treo, CloudWatch Alarm `gameserver-idle-players-zero` (`PlayerCount <= 0` trong 4/4 chu kỳ × 5 phút = 20 phút, `notBreaching`) chuyển trạng thái sang `ALARM`, kích hoạt EventBridge Rule `gameserver-alarm-autostop-fallback` gọi Lambda `gameserver-watchdog` để xác minh lại trạng thái và gọi `ec2:StopInstances` dự phòng. Ngoài ra, Rule `gameserver-watchdog-schedule` (`rate(30 minutes)`) định kỳ kiểm tra sức khỏe EC2 và tình trạng backup mới nhất trên S3.

### 2.3. Lý do lựa chọn các dịch vụ AWS chính

| Dịch vụ AWS | Vai trò trong hệ thống | Lý do lựa chọn |
| :--- | :--- | :--- |
| **Amazon EC2 (`t3.medium`)** | Chạy Minecraft PaperMC, `idle_monitor.py`, CloudWatch Agent | Cần 2 vCPU, 4 GB RAM ổn định cho JVM PaperMC; hỗ trợ Start/Stop giữ nguyên EBS volume mà không tính phí compute khi `stopped`. |
| **Amazon S3 (2 Buckets)** | Lưu backup world (`mc-world-backup-24110291`) & host Status Web (`mc-status-web-24110232`) | Độ bền 11 số 9, chi phí lưu trữ rất thấp (`$0.023`/GB-tháng), hỗ trợ SSE-S3, Lifecycle tự dọn backup cũ và Static Website Hosting không cần máy chủ Web 24/7. |
| **AWS Lambda (Python 3.12)** | Xử lý API (`gameserver-control`) & Watchdog (`gameserver-watchdog`) | Serverless hoàn toàn, chỉ tính phí theo miligiây thực thi (gần như `$0`/tháng), tích hợp tự nhiên với API Gateway và EventBridge. |
| **Amazon API Gateway (REST)** | Cung cấp endpoint HTTPS `/status`, `/start` kèm khóa IP & CORS | Hỗ trợ Resource Policy lọc `aws:SourceIp` ngay tại tầng biên (trả `403` trước khi gọi Lambda), giúp tiết kiệm lượt gọi Lambda và tăng cường bảo mật. |
| **Amazon CloudWatch & EventBridge** | Thu thập log, Custom Metric `PlayerCount`, Dashboard, Alarm & kích hoạt Watchdog | Giải pháp quan sát gốc (native observability) của AWS, kích hoạt sự kiện theo thời gian thực mà không cần dựng công cụ giám sát bên thứ 3. |
| **AWS Systems Manager (SSM)** | Lưu tham số cấu hình và `start_token` dạng `SecureString` | Tách biệt hoàn toàn cấu hình và bí mật khỏi mã nguồn (zero hardcoded secrets), miễn phí ở mức Standard Parameter. |

### 2.4. Ràng buộc của môi trường AWS Academy Learner Lab
Hệ thống được thiết kế tuân thủ nghiêm ngặt 5 ràng buộc đặc thù của Learner Lab:
1. **Không tạo mới IAM User/Role/Policy:** Mọi Lambda và EventBridge sử dụng `LabRole` có sẵn; EC2 sử dụng `LabInstanceProfile` có sẵn (trong Terraform dùng `data "aws_iam_role"` thay vì `resource`).
2. **Giới hạn Region:** Triển khai thống nhất trên `us-east-1` (N. Virginia).
3. **Phiên làm việc 4 giờ (Session Timeout):** Tự động dừng EC2 khi hết phiên Lab và cần gia hạn session khi thao tác Console.
4. **Hạn chế một số dịch vụ quản trị:** `resource-explorer-2:Search` và `Cost Explorer` (`ce:GetCostAndUsage`) bị chặn trên role `voclabs` — nhóm xử lý bằng Tag Editor / CloudShell `resourcegroupstaggingapi` cho Tagging Compliance và theo dõi ngân sách trực tiếp trên Learner Lab kết hợp bảng giá chuẩn `us-east-1`.
5. **Gắn Tag bắt buộc 100% tài nguyên:** Tất cả `13/13` tài nguyên đều mang cặp tag `Project = AutoGameServer` và `Owner` (`Hung-24110232` hoặc `Nhan-24110291`).

---

## CHƯƠNG 3: TRIỂN KHAI HỆ THỐNG (IMPLEMENTATION)

### 3.1. Phần hạ tầng, máy chủ game & sao lưu tự động (SV2 – Nguyễn Thiện Nhân)
> *[SV2 – Nhân bổ sung chi tiết: VPC/Subnet/SG, EC2 `t3.medium` + PaperMC `systemd`, `backup.sh`/`restore.sh` + S3 Lifecycle, `idle_monitor.py`, CloudWatch Agent `/gameserver/ec2`, Terraform `iac/01-infra-compute-s3/`.]*

### 3.2. Tầng điều khiển Serverless, API Gateway & Status Web (SV1 – Trần Văn Nhựt Hưng)

#### 3.2.1. Lưu trữ cấu hình tập trung trên SSM Parameter Store
Tạo 3 tham số trên Account dùng chung `5491-0582-2804` (`us-east-1`):
- `/gameserver/instance_id` (`String`): lưu EC2 Instance ID (`i-0a83e31f2de7f195e`).
- `/gameserver/allowed_ips` (`String`): danh sách Public IPv4 của các thành viên được phép điều khiển.
- `/gameserver/start_token` (`SecureString`): mã xác thực mã hóa KMS cho yêu cầu `POST /start`.

#### 3.2.2. Hàm Lambda điều khiển (`lambda/server_control.py`)
- Runtime: Python 3.12, IAM Role: `LabRole`, Timeout: `15s`, biến môi trường `S3_BUCKET=mc-world-backup-24110291`, `GAME_PORT=25565`.
- **Xử lý `GET /status`:** Truy vấn đồng thời trạng thái EC2 (`stopped`/`pending`/`running`), Public IPv4, số người chơi gần nhất từ CloudWatch (`PlayerCount`) và thông tin bản backup `.tar.gz` mới nhất trên S3 (tên file, dung lượng MB, thời điểm cập nhật).
- **Xử lý `POST /start`:**
  1. Kiểm tra IP nguồn so với `/gameserver/allowed_ips` (lớp bảo vệ thứ 2 sau API Gateway).
  2. So sánh header `X-Start-Token` với giá trị giải mã từ SSM `/gameserver/start_token`; nếu sai/thiếu trả `401 Unauthorized`.
  3. Kiểm tra trạng thái EC2 hiện tại: nếu đang `running` hoặc `pending`, trả `200 OK` với `action: "already_running"` (chặn gọi `StartInstances` trùng lặp); nếu đang `stopped`, gọi `ec2:StartInstances`.

#### 3.2.3. REST API Gateway (`gameserver-api` – `b8epvix3zg`)
- Triển khai 2 route `/status` (`GET`, `OPTIONS`) và `/start` (`POST`, `OPTIONS`) ở stage `prod`, tích hợp kiểu `AWS_PROXY` với Lambda `gameserver-control`.
- Bật đầy đủ header CORS (`Access-Control-Allow-Origin`, `Access-Control-Allow-Headers: Content-Type,X-Start-Token`, `Access-Control-Allow-Methods: GET,POST,OPTIONS`).
- Gắn **Resource Policy** giới hạn `execute-api:Invoke` theo điều kiện `IpAddress: aws:SourceIp` dạng `/32`, chặn ngay mọi IP lạ với mã `403 Forbidden`.

#### 3.2.4. Trang Web trạng thái (`web/index.html`, `web/style.css`, `web/app.js`)
- Host trên Amazon S3 Static Website Hosting (`mc-status-web-24110232`).
- Tự động gọi `GET /status` mỗi 5–10 giây để hiển thị trạng thái máy chủ, địa chỉ kết nối `IP:25565`, số người chơi, bản backup gần nhất; tự động vô hiệu hóa nút **Start Server** khi EC2 đang `pending`/`running` và ẩn token bằng `input type="password"`.

### 3.3. Giám sát tập trung & Tự động tắt dự phòng (SV1 – Trần Văn Nhựt Hưng)
- **CloudWatch Alarm (`gameserver-idle-players-zero`):** Theo dõi `GameServer/Metrics → PlayerCount <= 0` trong `4/4` chu kỳ × 5 phút (20 phút), đặt `Treat missing data as notBreaching` để tránh kích hoạt giả khi EC2 đang tắt.
- **CloudWatch Dashboard (`AutoGameServer-Dashboard`):** Gồm 4 biểu đồ hợp nhất: `PlayerCount`, `EC2 CPUUtilization`, `EC2 NetworkIn/NetworkOut`, và `Lambda Invocations/Errors`.
- **Amazon EventBridge (2 Rules):**
  1. `gameserver-alarm-autostop-fallback`: Event Pattern lắng nghe sự kiện `CloudWatch Alarm State Change` khi `gameserver-idle-players-zero` chuyển sang `ALARM`.
  2. `gameserver-watchdog-schedule`: Scheduled Rule chạy định kỳ `rate(30 minutes)` kiểm tra tình trạng EC2 và bản backup mới nhất trên S3.
- **Lambda Watchdog (`lambda/watchdog.py`):** Khi nhận trigger từ EventBridge, kiểm tra lại trạng thái EC2 và dữ liệu `PlayerCount` mới nhất; sử dụng `s3_client.get_paginator("list_objects_v2")` (cập nhật theo review chéo PR #5/PR #12) để tìm đúng bản backup mới nhất ngay cả khi bucket vượt quá 1.000 object; gọi fallback `ec2:StopInstances` nếu EC2 chạy rảnh vượt ngưỡng `GRACE_MINUTES` và ghi log JSON có cấu trúc vào `/aws/lambda/gameserver-watchdog`.

### 3.4. Hạ tầng dưới dạng mã – Terraform Module Serverless & Monitoring (`iac/02-serverless-monitoring/`)
- Tách bạch hoàn toàn 8 file cấu hình: `providers.tf` (gắn `default_tags` tự động), `variables.tf` (có `validation` kiểm tra `allowed_ips` không rỗng và hợp lệ IPv4), `ssm.tf`, `lambda.tf` (dùng `archive_file` và `data "aws_iam_role" "lab_role"`), `apigateway.tf` (chuẩn hóa `trimsuffix(trimspace(ip), "/32")`), `s3_web.tf` (giữ `block_public_acls = true` & `ignore_public_acls = true`), `monitoring.tf`, `outputs.tf`, kèm `terraform.tfvars.example`.
- Xây dựng script tự động hóa `deploy.sh` (kiểm tra công cụ, chạy `init`/`validate`/`plan`/`apply` theo thứ tự module `01 → 02`) và `cleanup.sh` (hủy tài nguyên theo thứ tự ngược `02 → 01`), đồng thời xác minh pass 100% `terraform fmt -check`, `terraform validate` (Terraform v1.10.5) và `python -m py_compile`.

---

## CHƯƠNG 4: BẢO MẬT HỆ THỐNG (SECURITY)

### 4.1. Bảo mật tầng mạng, EC2 & lưu trữ (SV2 – Nguyễn Thiện Nhân)
> *[SV2 – Nhân bổ sung chi tiết: Security Group khóa CIDR `>= /8` cho `admin_cidrs` & `minecraft_cidrs` + `precondition` subnet trong VPC, `IMDSv2`, EBS Encrypted, S3 Private Bucket Block All Public Access + SSE-S3.]*

### 4.2. Bảo mật tầng Serverless, API & Quản lý bí mật (SV1 – Trần Văn Nhựt Hưng)
1. **Tuân thủ IAM Least Privilege trong Learner Lab:** Không khởi tạo bất kỳ IAM User hay Access Key tĩnh nào trong mã nguồn; toàn bộ Lambda thực thi thông qua `LabRole` (`data "aws_iam_role"` trong Terraform).
2. **Phòng thủ nhiều lớp cho API (Defense-in-Depth):**
   - *Lớp 1 (API Gateway Resource Policy):* Chặn tuyệt đối mọi yêu cầu ngoài danh sách IP `/32` ngay tại tầng biên (HTTP `403 Forbidden`), không tiêu tốn lượt thực thi Lambda.
   - *Lớp 2 (Lambda `server_control.py`):* Đối chiếu lại IP nguồn và xác thực header `X-Start-Token` với SSM `SecureString` (trả `401 Unauthorized` nếu sai).
3. **Bảo mật bí mật & Vệ sinh mã nguồn (Secret Hygiene):**
   - Không hardcode `start_token` hay AWS credentials trong mã nguồn, biến môi trường Lambda hay file ví dụ (`terraform.tfvars.example`).
   - File `.gitignore` chặn tuyệt đối `*.tfvars`, `*.tfstate*`, `.env`, `*.pem`, `*.key`; ô nhập token trên giao diện web dùng `type="password"` tránh lộ mật khẩu trên màn hình.
4. **Quyền tối thiểu cho S3 Static Website:** Giữ `block_public_acls = true` và `ignore_public_acls = true`, chỉ cho phép quyền đọc công khai tối thiểu `s3:GetObject` thông qua Bucket Policy (đã được rà soát và siết chặt qua PR #7 và PR #12).

---

## CHƯƠNG 5: KIỂM THỬ VÀ GIÁM SÁT (TESTING & MONITORING)

### 5.1. Kiểm thử hạ tầng, game & sao lưu/khôi phục (SV2 – Nguyễn Thiện Nhân)
> *[SV2 – Nhân bổ sung bảng số liệu đo W4.1: cold-start time, backup duration & size, RTO restore từ S3, độ chính xác auto-shutdown, test chặn IP SG và ảnh `evidence/w4/test-infra-*.png`.]*

### 5.2. Kiểm thử hiệu năng & Edge Cases tầng Serverless (SV1 – W4.2)
Thực hiện đo đạc trực tiếp ngày `29/12/2026` trên môi trường AWS thực tế (`b8epvix3zg`, `us-east-1`) thông qua Status Web Page và Chrome DevTools (`No throttling`). Chi tiết xem [w4-test-serverless.md](w4-test-serverless.md):

#### Bảng 5.1. Kết quả đo độ trễ `GET /status` (5 mẫu liên tiếp)

| Lần đo | HTTP Status | Kích thước phản hồi | Độ trễ (Latency) |
| :---: | :---: | :---: | :---: |
| 1 | `200 OK` | `689 B` | `666 ms` |
| 2 | `200 OK` | `690 B` | `625 ms` |
| 3 | `200 OK` | `690 B` | `686 ms` |
| 4 | `200 OK` | `688 B` | `680 ms` |
| 5 | `200 OK` | `687 B` | `584 ms` |
| **Tổng hợp** | **5/5 PASS** | **~689 B** | **Min `584 ms` \| Avg `648.2 ms` \| Max `686 ms`** |

#### Bảng 5.2. Kết quả kiểm thử Edge Cases API & Chống bấm Start trùng

| Mã test | Kịch bản | HTTP Status | Latency | Kết quả quan sát thực tế | Đánh giá |
| :--- | :--- | :---: | :---: | :--- | :---: |
| **TC-01** | `POST /start` với `X-Start-Token` sai | `401` | `386 ms` (`395 ms`) | Trả `{"error": "Unauthorized", "message": "Thiếu hoặc sai start_token."}` | **PASS** |
| **TC-02** | `POST /start` hợp lệ khi EC2 `stopped` | `200` | `1,170 ms` (`1.17 s`) | Khởi động EC2 thành công, UI tự khóa nút `Start Server` | **PASS** |
| **TC-03** | Gọi lại `POST /start` khi EC2 đang `running` | `200` (`noop`) | `736 ms` | Trả `{"action": "already_running", "state": "running", ...}`, không gọi lại `StartInstances` | **PASS** |
| **TC-04** | Truy cập `GET /status` từ IP ngoài whitelist | `403` | Chặn tại biên | API Gateway từ chối: `no resource-based policy allows the execute-api:Invoke action` | **PASS** |

### 5.3. Giám sát CloudWatch Dashboard, Alarm & EventBridge Watchdog
- **CloudWatch Alarm (`gameserver-idle-players-zero`):** Ghi nhận chính xác đỉnh `PlayerCount = 1` trong phiên kiểm thử End-to-End và chuyển sang trạng thái `In alarm` sau 20 phút rảnh (`evidence/w4/test-monitoring-alarm.jpg`).
- **EventBridge → Lambda Watchdog (`/aws/lambda/gameserver-watchdog`):** Log thực tế ngày `29/12/2026` xác nhận EventBridge đã tự động kích hoạt `gameserver-watchdog` khi Alarm đổi trạng thái (`"trigger": "cloudwatch_alarm"`). Hiệu năng 3 lượt thực thi liên tiếp đạt: Cold Start **`1,196.26 ms`** (Billed `1,857 ms`), Warm **`1,177.89 ms`** và **`1,078.89 ms`**, tiêu thụ bộ nhớ ổn định **`114 MB / 128 MB`** (`evidence/w4/test-monitoring-watchdog-log.jpg`).

---

## CHƯƠNG 6: PHÂN TÍCH CHI PHÍ & TỐI ƯU HÓA (COST ANALYSIS – 100% SV1)

### 6.1. Chi phí thực tế trên AWS Academy Learner Lab & Giới hạn Cost Explorer
- **Ngân sách thực tế đã sử dụng (tính đến `29/12/2026`, sau hơn 3 tuần phát triển & kiểm thử):** **`$2.50 / $50.00`** (**5.0% ngân sách Lab**, bằng chứng tại `evidence/w4/cost-learner-lab-budget.jpg`). Kết quả thực tế này chứng minh rõ rệt hiệu quả tiết kiệm chi phí khi máy chủ chỉ bật theo nhu cầu.
- **Giới hạn môi trường Learner Lab:** Khi truy cập **AWS Cost Explorer** để tách chi phí theo `Service` và `Tag: Project`, role `voclabs` bị hạn chế quyền IAM (`You do not have access to this page to view cost and usage details`, bằng chứng tại `evidence/w4/cost-explorer-lab-restriction.jpg`). Nhóm đã tuân thủ **100% Tagging Compliance (`13/13` tài nguyên gắn đủ `Project=AutoGameServer` và `Owner`)** (`evidence/w3/tagging-compliance.png`) để sẵn sàng kích hoạt Cost Allocation Tags trên môi trường Production, đồng thời phân tích chi tiết chi phí theo đơn giá chính thức AWS `us-east-1`.

### 6.2. So sánh chi phí ước tính: Vận hành 24/7 vs On-demand (2 giờ/ngày)

| Dịch vụ AWS | Cấu hình & Đơn giá (`us-east-1`) | Chạy 24/7 (730h/tháng) | On-demand (60h/tháng) | Tác động tối ưu |
| :--- | :--- | :---: | :---: | :--- |
| **Amazon EC2** | `t3.medium` (`$0.0416`/giờ) | **$30.37** | **$2.50** | **Giảm 91.8%** phí compute |
| **Amazon EBS** | `gp3` 30 GB (`$0.08`/GB-tháng) | $2.40 | $2.40 | Giữ cố định để bảo toàn world |
| **Amazon S3** | Backup + Web (< 5 GB, `$0.023`/GB) | $0.12 | $0.12 | Lifecycle tự xóa backup cũ |
| **Lambda + API GW + EventBridge** | Pay-per-use | $0.00 | < $0.05 | Gần như miễn phí |
| **Amazon CloudWatch** | 1 Custom Metric + 1 Alarm + Logs | ~$0.50 | ~$0.50 | Chỉ đẩy metric khi EC2 chạy |
| **TỔNG CỘNG / THÁNG** | | **~$33.39 / tháng** | **~$5.57 / tháng** | **Tiết kiệm ~83.3% (~$27.82/tháng)** |

### 6.3. Các biện pháp tối ưu chi phí và dọn dẹp tài nguyên
1. **Tự động tắt máy 2 lớp (`idle_monitor.py` 15 phút + CloudWatch Alarm/Watchdog 20 phút):** Loại bỏ hoàn toàn tình trạng quên tắt EC2 sau khi chơi.
2. **Tầng điều khiển Serverless (`S3 + API GW + Lambda`):** Tránh phát sinh chi phí duy trì thêm một máy chủ Web 24/7.
3. **S3 Lifecycle Rule & Cleanup Script (`cleanup.sh` / `terraform destroy`):** Tự động dọn dẹp các bản backup cũ và cho phép giải phóng sạch tài nguyên sau khi kết thúc dự án *(bằng chứng Cleanup cuối kỳ sẽ được SV2 bổ sung tại `evidence/w4/cleanup-proof.png` sau khi hoàn tất Video Demo).*
