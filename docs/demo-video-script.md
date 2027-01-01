# Kịch bản Quay Video Demo Live trên AWS – Chia 2 Session (Tối đa 10 phút)

- **Đề tài:** A Game Server (Minecraft PaperMC) That Automatically Starts and Stops Based on Players
- **Nguyên tắc quay:** Chia đúng **2 Session nối tiếp** (**chỉ đổi share màn hình duy nhất 1 lần**) để tiết kiệm thời gian chuyển cảnh và tận dụng thời gian EC2/PaperMC khởi động.
  - **Session 1 (0:00 – 4:45 | ~4.75 phút):** **Hưng (SV1)** share màn hình 1 mạch — Giới thiệu kiến trúc → Live Status Web & Start EC2 → CloudWatch, Watchdog, Cost & Terraform.
  - **Session 2 (4:45 – 9:30 | ~4.75 phút):** **Nhân (SV2)** share màn hình 1 mạch — Vào game Minecraft live bằng IP vừa bật → Security Group & S3 Backup/Lifecycle → Thoát game & Auto-Shutdown về `Stopped` → Tổng kết.
- **Tổng thời lượng mục tiêu:** **~9 phút 30 giây** (đảm bảo **≤ 10 phút** theo Rubric)
- **Định dạng xuất file:** `Demo_Video.mp4` (Full HD 1080p, 30fps, âm thanh rõ)
- **Link Video Demo chính thức (Google Drive):** https://drive.google.com/drive/folders/1I_HNbf2g5fwbAeRGydfmSSVsQWMssU8f

---

## 0. Checklist Chuẩn bị TRƯỚC khi bấm Record

> **Lưu ý:** Quay xong Video Demo rồi mới chạy **Cleanup (W4.6)**!

1. **AWS Learner Lab:** Bấm **Start Lab** (đèn xanh lá), đăng nhập AWS Console Account `5491-0582-2804`, Region `us-east-1`.
2. **Trạng thái EC2 ban đầu:** Đảm bảo `mc-game-server` (`i-0a83e31f2de7f195e`) đang ở trạng thái **`Stopped`**.
3. **Cập nhật IP Whitelist hiện tại** (nếu IP nhà mạng đổi): SSM `/gameserver/allowed_ips`, API Gateway `b8epvix3zg` Resource Policy (nhớ **Deploy API `prod`**), và Security Group `mc-server-sg` (`22`, `25565`).
4. **Hưng mở sẵn 5 tab trình duyệt theo thứ tự:**
   - **Tab 1:** `docs/architecture-final.png` (toàn màn hình).
   - **Tab 2:** Status Web (`http://mc-status-web-24110232.s3-website-us-east-1.amazonaws.com`) + bật sẵn **F12 → Network (Fetch/XHR)**.
   - **Tab 3:** AWS Console → **CloudWatch → Dashboards → `AutoGameServer-Dashboard`** (và mở sẵn tab con **Alarms** + **Logs** `/gameserver/ec2`, `/aws/lambda/gameserver-watchdog`).
   - **Tab 4:** AWS Console → **EventBridge Rules** (2 rules `Enabled`).
   - **Tab 5:** Trang **AWS Academy Learner Lab** (hiện thanh `Used $2.5 of $50`).
5. **Nhân mở sẵn trên máy:**
   - Minecraft Client (sẵn màn hình Multiplayer để dán Public IP mới).
   - AWS Console: **EC2 Instances**, **Security Group `mc-server-sg`**, **S3 `mc-world-backup-24110291/backups/`** (+ tab Management Lifecycle).
   - Cửa sổ SSH sẵn sàng (để xem `journalctl -u minecraft-monitor` nếu cần).
6. **An toàn bí mật:** Không để lộ plaintext `X-Start-Token`, mật khẩu RCON hoặc AWS Secret Key trên màn hình!

---

## SESSION 1 (0:00 – 4:45 | 4.75 phút) — HƯNG (SV1) chia sẻ màn hình 1 mạch

### 1.1. Giới thiệu đề tài & Sơ đồ kiến trúc (0:00 – 0:45)
- **Màn hình:** Tab 1 (`docs/architecture-final.png`).
- **Lời thoại (Hưng):**
  > *"Xin chào thầy, em là Trần Văn Nhựt Hưng (24110232) cùng bạn Nguyễn Thiện Nhân (24110291). Hôm nay nhóm em xin demo trực tiếp trên AWS đề tài **A Game Server (Minecraft PaperMC) That Automatically Starts and Stops Based on Players**.*
  > *Hệ thống giải quyết bài toán tiết kiệm chi phí thay vì chạy EC2 `t3.medium` 24/7: người chơi tự bật máy chủ qua Status Web Serverless mà không cần vào AWS Console; khi hết người chơi 15 phút, EC2 tự backup world lên S3 và tắt máy, kèm lớp Watchdog dự phòng ở phút thứ 20 bằng CloudWatch Alarm và EventBridge.*
  > *Toàn bộ triển khai trên AWS Academy Learner Lab, tuân thủ không tạo IAM mới (dùng `LabRole` và `LabInstanceProfile`), khóa IP Whitelist, gắn đủ thẻ `Project=AutoGameServer` cho 13/13 tài nguyên và mã hóa hạ tầng bằng 2 module Terraform."*

### 1.2. Live Status Web, Bảo mật API & Bật EC2 On-demand (0:45 – 2:30)
- **Màn hình:** Tab 2 (Status Web + F12 Network).
- **Thao tác & Lời thoại (Hưng):**
  1. Chỉ vào Status Web đang hiện **`Stopped`**, bản backup gần nhất (`22.24 MB`) và tab Network (`GET /status` trả `200 OK` ~`648 ms`).
     > *"Đây là Status Web Page host trên S3 Static Website. Hiện EC2 đang ở trạng thái `Stopped`, trang web tự gọi `GET /status` qua API Gateway với độ trễ trung bình khoảng 648 ms."*
  2. Nhập token sai (vd `sai123`) → bấm **Start Server** → thấy web báo đỏ `401` và Network hiện `start | 401` (~`386 ms`).
     > *"Nếu nhập sai `X-Start-Token`, Lambda đối chiếu với SSM `SecureString` và từ chối ngay mã `401 Unauthorized`. Ngoài ra, API Gateway Resource Policy khóa cứng IP `/32`, nên mọi IP ngoài whitelist đều bị chặn `403 Forbidden` ngay tại tầng biên."*
  3. Nhập đúng token (ẩn dấu `••••`) → bấm **Start Server** → thấy `start | 200` (~`1.17 s`), nút **Start Server** lập tức bị khóa mờ.
     > *"Khi nhập đúng token, API trả `200 OK` trong 1.17 giây, giao diện lập tức khóa nút Start và Backend cũng chặn `already_running` để chống bấm trùng. Trong lúc chờ EC2 và PaperMC khởi động hoàn tất (~30–60 giây) để bạn Nhân vào game, em xin trình bày phần giám sát và chi phí."*

### 1.3. Giám sát CloudWatch, EventBridge Watchdog & Chi phí (2:30 – 4:45)
- **Màn hình:** Tab 3 (CW Dashboard, Logs, Alarm) → Tab 4 (EventBridge) → Tab 5 (Learner Lab Budget) → quay nhanh Tab 2 đọc Public IP mới.
- **Thao tác & Lời thoại (Hưng):**
  1. *(Tab 3 – Dashboard & Logs)*: Rê chuột qua 4 biểu đồ trên `AutoGameServer-Dashboard` và Log Group `/gameserver/ec2`.
     > *"Đây là CloudWatch Dashboard `AutoGameServer-Dashboard` gồm 4 biểu đồ: Custom Metric `PlayerCount`, `EC2 CPUUtilization`, `NetworkIn/NetworkOut` và `Lambda Invocations/Errors`. Song song đó, CloudWatch Agent trên EC2 gom 3 luồng log — PaperMC, `minecraft-monitor` và `backup.log` — về chung `/gameserver/ec2`."*
  2. *(Tab 3 & Tab 4 – Alarm, EventBridge & Watchdog Log)*: Chỉ Alarm `gameserver-idle-players-zero`, 2 EventBridge Rules và log `/aws/lambda/gameserver-watchdog`.
     > *"Để làm lớp bảo vệ dừng máy thứ 2 nếu script trên EC2 bị treo, CloudWatch Alarm `gameserver-idle-players-zero` theo dõi `PlayerCount <= 0` trong 20 phút (`notBreaching`). Khi nổ Alarm, EventBridge Rule `gameserver-alarm-autostop-fallback` gọi Lambda `gameserver-watchdog` dừng EC2 dự phòng; ngoài ra còn Rule `gameserver-watchdog-schedule` chạy mỗi 30 phút kiểm tra EC2 và backup S3 bằng paginator. Log thực tế cho thấy Watchdog chạy chỉ khoảng 1.08 đến 1.19 giây, dùng 114/128 MB RAM."*
  3. *(Tab 5 – Budget & Cost)*: Chỉ thanh `Used $2.5 of $50` trên Learner Lab.
     > *"Về chi phí: vai trò `voclabs` của Learner Lab hạn chế quyền xem Cost Explorer chi tiết, nhưng ngân sách thực tế cho thấy sau hơn 3 tuần làm đồ án nhóm chỉ tốn **2.5 đô trên tổng 50 đô** (5% ngân sách). Theo bảng giá `us-east-1`, chạy 24/7 tốn ~33.39 đô/tháng, còn On-demand 2 giờ/ngày chỉ còn ~5.57 đô/tháng — tiết kiệm **~83.3%**. Toàn bộ 13/13 tài nguyên đều gắn đủ tag và có sẵn 2 module Terraform kèm `deploy.sh`/`cleanup.sh`."*
  4. *(Quay nhanh Tab 2)*: Chỉ **Public IP mới (`IP:25565`)** đã hiện `Running` trên Status Web → dừng share màn hình.
     > *"Hiện máy chủ đã chuyển sang `Running` và hiển thị Public IP mới trên web. Em xin chuyển màn hình sang bạn Nhân để vào game chơi trực tiếp và demo sao lưu, tự tắt."*

---

## SESSION 2 (4:45 – 9:30 | 4.75 phút) — NHÂN (SV2) chia sẻ màn hình 1 mạch

### 2.1. Vào game Minecraft Live & Security Group (4:45 – 6:15)
- **Màn hình:** Security Group `mc-server-sg` → Minecraft Client → Status Web.
- **Thao tác & Lời thoại (Nhân):**
  1. Mở nhanh AWS Console chỉ **Security Group `mc-server-sg`**: 4 inbound rules `/32` cho cổng `22` và `25565` (không có `0.0.0.0/0`, đóng cổng RCON `25575`).
     > *"Cảm ơn Hưng. Trước khi vào game, em xin điểm qua lớp bảo mật mạng: Security Group `mc-server-sg` chỉ mở cổng SSH 22 và Minecraft 25565 cho đúng IP `/32` của nhóm, không mở `0.0.0.0/0` và chặn hoàn toàn cổng RCON `25575` từ bên ngoài. IP lạ kết nối sẽ bị `Connection timed out`."*
  2. Dán Public IP mới vừa bật ở Session 1 vào **Minecraft Client** → kết nối thành công vào thế giới game, di chuyển / đặt 1–2 block.
  3. Mở nhanh Status Web cho thấy **`PlayerCount = 1`** (đang có 1 người chơi trực tuyến).
     > *"Em đã kết nối thành công vào PaperMC trên EC2 bằng Public IP mới và trên Status Web đã ghi nhận `PlayerCount = 1`."*

### 2.2. Sao lưu tự động S3, Lifecycle & Restore RTO (6:15 – 7:30)
- **Màn hình:** Terminal SSH (nếu chạy nhanh `backup.sh`) → AWS S3 Console (`mc-world-backup-24110291/backups/` + tab Management).
- **Thao tác & Lời thoại (Nhân):**
  > *"Về bảo toàn dữ liệu thế giới, kịch bản `/opt/minecraft-ops/backup.sh` dùng `flock` chống chạy song song, tạm tắt autosave qua RCON, ép lưu đĩa, nén `.tar.gz` và tải lên S3 Private Bucket chỉ mất khoảng **3.87 giây**.*
  > *Trên S3 `mc-world-backup-24110291/backups/`, mỗi bản backup có dung lượng khoảng **22.2 MB**, bucket bật đầy đủ Block All Public Access, mã hóa SSE-S3 và có **Lifecycle Rule** tự dọn bản cũ để không phình chi phí. Khi kiểm thử khôi phục bằng `restore.sh` vào thư mục độc lập, thời gian RTO đo được chỉ **1.74 giây**."*

### 2.3. Thoát game & Cơ chế Auto-Shutdown (`idle_monitor.py`) (7:30 – 9:00)
- **Màn hình:** Thoát Minecraft Client → Cắt cảnh/tua nhanh → Log `journalctl -u minecraft-monitor` → EC2 Console trạng thái **`Stopped`**.
- **Thao tác & Lời thoại (Nhân):**
  > *"Bây giờ em thoát khỏi game để `PlayerCount` quay về 0. Dịch vụ `idle_monitor.py` chạy mỗi phút qua `systemd timer` với ngưỡng grace 10 phút và idle 15 phút (`900 giây`). Do giới hạn video 10 phút, nhóm xin cắt nhanh sang mốc phút thứ 16.*
  > *Trong nhật ký `journalctl`, tại giây thứ `989`, `idle_monitor.py` vượt ngưỡng `900 giây`, tự động chạy `backup.sh` lưu bản cuối lên S3 trong ~4 giây rồi gọi `poweroff`. Kết quả trên EC2 Console, máy chủ `mc-game-server` đã tự động chuyển về trạng thái **`Stopped`**."*

### 2.4. Tổng kết & Kết thúc (9:00 – 9:30)
- **Lời thoại (Nhân & Hưng):**
  - **Nhân:** *"Như vậy nhóm em đã hoàn thành trọn vẹn hệ thống Auto Start/Stop Game Server chạy thực tế trên AWS, đạt đủ các tiêu chí tự động hóa, bảo mật nhiều lớp, giám sát tập trung, Terraform IaC và tiết kiệm hơn 80% chi phí. Ngay sau buổi demo này nhóm sẽ thực hiện bước Cleanup kiểm tra không còn tài nguyên phát sinh phí."*
  - **Hưng:** *"Cảm ơn thầy đã theo dõi phần trình bày của nhóm em!"*
