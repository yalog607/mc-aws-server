# Bàn giao Tuần 2 – Phần Serverless & Status Web (SV1 Hưng → SV2 Nhân)

- **Người bàn giao:** Trần Văn Nhựt Hưng (`24110232`)
- **Người nhận:** Nguyễn Thiện Nhân (`24110291`)
- **AWS Account dùng chung:** `5491-0582-2804` | **Region:** `us-east-1` (N. Virginia)
- **Tags đã gắn cho toàn bộ tài nguyên SV1:** `Project = AutoGameServer`, `Owner = Hung-24110232`

---

## 1. Các đầu việc Tuần 2 Hưng đã hoàn thành (W2.3, W2.4, W2.5)

- **SSM Parameter Store (trên Account chung `5491-0582-2804`):**
  - `/gameserver/instance_id` (`String`) = `i-0a83e31f2de7f195e`
  - `/gameserver/allowed_ips` (`String`) = `125.235.190.182,171.253.214.244`
  - `/gameserver/start_token` (`SecureString`) = *(lưu mã hóa trong SSM; gửi riêng qua tin nhắn)*
- **W2.3 – AWS Lambda (`gameserver-control`):**
  - Runtime `Python 3.12`, IAM Role `LabRole`, Timeout `15s`, Env: `S3_BUCKET = mc-world-backup-24110291`, `GAME_PORT = 25565`.
  - Code: `lambda/server_control.py` (`GET /status` và `POST /start`, kiểm tra IP + `start_token`, chặn Start trùng lặp khi đang `running`/`pending`, trả `409` khi `stopping`).
  - Evidence: `evidence/w2/lambda-control.jpg` (Test `200 OK`, Duration `730.53 ms`).
- **W2.4 – Amazon API Gateway (`gameserver-api`, ID: `b8epvix3zg`):**
  - REST API Regional, Stage `prod`, bật CORS (`Content-Type, X-Start-Token`) và Resource Policy khóa chặt 2 IP: `125.235.190.182/32` (Hưng) và `171.253.214.244/32` (Nhân).
  - Đã test đủ 4 case: `GET /status` (`200`), sai token (`401`), Start trùng (`200 already_running`), IP lạ bị chặn (`403 Forbidden`).
  - Evidence: `evidence/w2/apigw-routes.jpg`, `apigw-routes-test-status.jpg`, `apigw-routes-test-401.jpg`, `apigw-routes-test-duplicate-start.jpg`, `apigw-ip-blocked.jpg`.
- **W2.5 – Status Web Page (Amazon S3 Static Website Hosting):**
  - Bucket web: `mc-status-web-24110232` (chứa `web/index.html`, `web/style.css`, `web/app.js`).
  - Hiển thị trạng thái server, `Public IP:25565` + nút Copy IP, số người chơi, bản backup gần nhất, nút Start Server và auto-polling 10s (5s khi đang `pending`/`stopping`).
  - Evidence: `evidence/w2/status-web.jpg`.

---

## 2. Thông tin & Đường dẫn Nhân dùng trực tiếp

| Hạng mục | Giá trị |
| :--- | :--- |
| **Link Status Web Page** | `http://mc-status-web-24110232.s3-website-us-east-1.amazonaws.com` |
| **API Gateway Invoke URL** | `https://b8epvix3zg.execute-api.us-east-1.amazonaws.com/prod` |
| **Endpoint kiểm tra trạng thái** | `GET https://b8epvix3zg.execute-api.us-east-1.amazonaws.com/prod/status` |
| **Endpoint khởi động server** | `POST https://b8epvix3zg.execute-api.us-east-1.amazonaws.com/prod/start` |
| **Header xác thực** | `X-Start-Token: AutoMC-2026!99` |
| **IP hiện tại đã whitelist** | Hưng: `125.235.190.182/32` \| Nhân: `171.253.214.244/32` |

---

## 3. Lưu ý quan trọng khi IP máy thay đổi (IP động)

Vì mạng Wi-Fi / 4G cá nhân dùng **IP động**, IP public của máy có thể thay đổi sau khi đổi mạng hoặc khởi động lại modem. Khi IP thay đổi, gọi API hoặc mở Status Web Page sẽ bị chặn (`403 Forbidden`), và không SSH / vào game được.

**Cách xử lý khi đổi IP:**
1. Kiểm tra IP public mới tại: `https://checkip.amazonaws.com`
2. Cập nhật IP mới ở **3 nơi** trên AWS Console (`us-east-1`, tuyệt đối **không** mở `0.0.0.0/0`):
   - **API Gateway (`gameserver-api`) → Resource policy:** sửa `<IP_MỚI>/32` → **Save changes** → bấm **Deploy API** lại vào stage **`prod`** *(phải deploy lại thì policy mới có hiệu lực)*.
   - **SSM Parameter Store → `/gameserver/allowed_ips`:** cập nhật IP mới (cách nhau bằng dấu phẩy).
   - **EC2 Security Group (`mc-server-sg`):** cập nhật Inbound rule `/32` cho port `22` (SSH) và `25565` (Minecraft).

---

## 4. Quy ước dữ liệu để Nhân code W2.1 & W2.2 khớp tự động với Web

Lambda `gameserver-control` đã code sẵn để tự động đọc dữ liệu từ script của Nhân theo đúng 2 quy ước sau (Nhân code khớp đúng tên là Web tự hiện số liệu thật, không cần sửa lại Lambda/Web):

1. **W2.1 (`scripts/backup.sh` & `restore.sh`) – S3 Backup:**
   - **Bucket:** `mc-world-backup-24110291`
   - **Đường dẫn bắt buộc:** `s3://mc-world-backup-24110291/backups/world-YYYYMMDD-HHMM.tar.gz`
   - *(Lambda quét prefix `backups/` và lọc file có đuôi `.tar.gz` mới nhất để hiển thị tên file, thời gian, dung lượng MB lên ô **Last Backup**.)*

2. **W2.2 (`scripts/idle_monitor.py`) – CloudWatch Custom Metric:**
   - **Region:** `us-east-1`
   - **Namespace:** `GameServer/Metrics`
   - **MetricName:** `PlayerCount`
   - **Dimension:** `Name = InstanceId`, `Value = i-0a83e31f2de7f195e`
   - **Chu kỳ đẩy:** mỗi `1 phút` (Lambda đọc `Maximum` trong 10 phút gần nhất để hiển thị lên ô **Người chơi trực tuyến**).

---

## 5. Cách Nhân test nhanh sau khi xong W2.1 & W2.2

1. Mở `http://mc-status-web-24110232.s3-website-us-east-1.amazonaws.com` khi EC2 đang `Stopped`.
2. Nhập `Start Token` → bấm **Start Server** → kiểm tra Web tự chuyển `Running` và hiện Public IP mới.
3. Vào game Minecraft → kiểm tra sau ~1–2 phút ô **Người chơi trực tuyến** trên Web nhảy lên `1`.
4. Chạy thử `backup.sh` (hoặc thoát game chờ hết thời gian idle để `idle_monitor.py` tự backup & tắt EC2) → kiểm tra ô **Last Backup** hiện đúng file `.tar.gz` mới nhất và trạng thái tự chuyển về `Stopped`.
5. Cuối tuần (W2.6): hai bên tạo PR review chéo code Tuần 2 và cập nhật `worklog/week2.md`.
