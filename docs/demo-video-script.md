# Kịch bản Quay Video Demo Live trên AWS (Tối đa 10 phút) – W4.5

- **Đề tài:** A Game Server (Minecraft PaperMC) That Automatically Starts and Stops Based on Players
- **Nhóm thực hiện:**
  - **SV1:** Trần Văn Nhựt Hưng (`24110232`) — phụ trách **P2 (2.5p)**, **P4 (3.0p)** và **P5 kết (0.25p)** → **~5.75 phút**
  - **SV2:** Nguyễn Thiện Nhân (`24110291`) — phụ trách **P1 (1.0p)**, **P3 (3.0p)** và **P5 kết (0.25p)** → **~4.25 phút**
- **Tổng thời lượng mục tiêu:** **9 phút 00 giây – 9 phút 45 giây** (bắt buộc **≤ 10 phút** theo Rubric)
- **Định dạng xuất file:** `Demo_Video.mp4` (Full HD 1080p, 30fps, âm thanh rõ, không tiếng ồn nền)

---

## 0. Checklist Chuẩn bị TRƯỚC khi bấm Record (Quan trọng!)

> **Tuyệt đối quay Video Demo TRƯỚC khi chạy Cleanup (W4.6)!**

1. **AWS Learner Lab:** Bấm **Start Lab** (đèn xanh lá), đăng nhập AWS Console Account `5491-0582-2804`, Region `us-east-1`.
2. **Trạng thái EC2 ban đầu:** Đảm bảo `mc-game-server` (`i-0a83e31f2de7f195e`) đang ở trạng thái **`Stopped`** trước khi quay **P2**.
3. **Kiểm tra IP Whitelist hiện tại:** Chạy `curl ifconfig.me` của cả Hưng và Nhân — nếu IP đổi thì cập nhật trước vào:
   - SSM `/gameserver/allowed_ips`
   - API Gateway `gameserver-api` (`b8epvix3zg`) Resource Policy → **Save → Deploy API (`prod`)**
   - Security Group `mc-server-sg` (`sg-04c410d27792ac911`) cho cổng `22` và `25565`.
4. **Mở sẵn các tab trình duyệt theo đúng thứ tự (tránh mất thời gian tìm lúc quay):**
   - **Tab 1:** Ảnh sơ đồ kiến trúc `docs/architecture-final.png` (phóng to toàn màn hình).
   - **Tab 2:** Status Web Page (`http://mc-status-web-24110232.s3-website-us-east-1.amazonaws.com`) + bật sẵn **F12 → Network (Fetch/XHR)**.
   - **Tab 3:** AWS Console → **EC2 → Instances** (`mc-game-server`).
   - **Tab 4:** AWS Console → **S3 → `mc-world-backup-24110291/backups/`** + tab **Management (Lifecycle)**.
   - **Tab 5:** AWS Console → **CloudWatch → Dashboards → `AutoGameServer-Dashboard`**.
   - **Tab 6:** AWS Console → **CloudWatch → Alarms → `gameserver-idle-players-zero`** & **Logs** (`/gameserver/ec2`, `/aws/lambda/gameserver-watchdog`).
   - **Tab 7:** AWS Console → **EventBridge** (2 rules) & **Learner Lab Budget** (`$2.5 / $50`).
5. **Ứng dụng mở sẵn:** Minecraft Launcher (đã cài sẵn phiên bản PaperMC tương ứng) và 1 cửa sổ SSH/terminal sẵn sàng (nếu cần xem log `journalctl`).
6. **Quy tắc bảo mật khi quay:** **Không để lộ plaintext `X-Start-Token`**, mật khẩu RCON, hoặc AWS Secret Access Key trên màn hình!

---

## Phần 1 (0:00 – 1:00 | 1.0 phút) — SV2 (Nguyễn Thiện Nhân)
**Mục tiêu:** Giới thiệu nhóm, bài toán, Sơ đồ kiến trúc Final & ràng buộc Learner Lab.

- **Màn hình hiển thị:** Mở toàn màn hình `docs/architecture-final.png` (Tab 1).
- **Lời thoại gợi ý (Nhân):**
  > *"Xin chào thầy, em là Nguyễn Thiện Nhân (24110291) cùng bạn Trần Văn Nhựt Hưng (24110232). Hôm nay nhóm em xin trình bày demo trực tiếp trên AWS cho đề tài: **A Game Server (Minecraft PaperMC) That Automatically Starts and Stops Based on Players**.*
  > *Bài toán nhóm giải quyết là tránh lãng phí chi phí khi chạy EC2 `t3.medium` 24/7. Thay vào đó, người chơi có thể tự bật server qua trang Status Web Serverless mà không cần vào AWS Console; khi hết người chơi 15 phút, hệ thống tự sao lưu world lên S3 và tắt EC2, kèm một lớp Watchdog dự phòng ở phút thứ 20 bằng CloudWatch Alarm và EventBridge.*
  > *Toàn bộ hạ tầng được triển khai trên AWS Academy Learner Lab, tuân thủ 100% ràng buộc: không tạo IAM mới (dùng `LabRole` và `LabInstanceProfile`), khóa truy cập theo IP Whitelist, gắn đủ tag `Project=AutoGameServer` cho 13/13 tài nguyên và mã hóa hạ tầng bằng 2 module Terraform. Sau đây bạn Hưng sẽ demo luồng bật server theo nhu cầu."*

---

## Phần 2 (1:00 – 3:30 | 2.5 phút) — SV1 (Trần Văn Nhựt Hưng)
**Mục tiêu:** Status Web đang `stopped` → test `401` sai token → test `POST /start` hợp lệ → thấy chuyển `pending → running` & hiện Public IP mới → nêu chặn Start trùng & chặn IP `403`.

- **Màn hình hiển thị:** Tab 2 (Status Web + DevTools Network) → Tab 3 (EC2 Console).
- **Thao tác & Lời thoại gợi ý (Hưng):**
  1. **(1:00 – 1:30) Trạng thái ban đầu & Latency:**
     - Chỉ vào Status Web đang hiển thị **`Stopped`** và bản backup gần nhất trên S3 (`world-...tar.gz`, `22.24 MB`).
     - Chỉ xuống DevTools Network: các lệnh `GET /status` (`200 OK`) phản hồi chỉ khoảng **`~648 ms`**.
     - *Nói:* *"Đây là Status Web Page host trên S3 Static Website. Hiện EC2 đang ở trạng thái `Stopped` để tiết kiệm chi phí, web tự động gọi `GET /status` qua API Gateway với độ trễ trung bình ~648 ms."*
  2. **(1:30 – 2:00) Test bảo mật `401` sai token & giải thích `403` chặn IP:**
     - Nhập token sai (vd `sai123`) → bấm **Start Server** → web báo đỏ **`Sai token (401)`** và Network hiện `start | 401` (`~386 ms`).
     - *Nói:* *"Nếu nhập sai `X-Start-Token`, Lambda đối chiếu với SSM `SecureString` và từ chối ngay mã `401`. Ngoài ra, API Gateway Resource Policy khóa cứng IP `/32`, nên mọi IP lạ ngoài whitelist sẽ bị chặn `403 Forbidden` ngay tại tầng biên."*
  3. **(2:00 – 3:30) Bấm Start hợp lệ & Chuyển sang `running`:**
     - Nhập đúng token (ẩn dấu `••••`) → bấm **Start Server** → Network hiện `start | 200` (`~1.17 s`) và nút **Start Server** lập tức bị khóa mờ.
     - *Nói:* *"Khi nhập đúng token, API trả `200 OK` trong 1.17 giây, giao diện lập tức khóa nút Start và Backend cũng chặn `already_running` để chống bấm trùng. Sau khoảng 30 giây..."*
     - Chuyển nhanh sang Tab 3 (EC2 Console) bấm Refresh thấy `mc-game-server` chuyển **`Running`** (cold-start ~30s), quay lại Tab 2 thấy web hiện **Public IP mới (`IP:25565`)**.
     - *Nói:* *"Server đã lên `Running` và hiển thị Public IP mới. Em xin chuyển phần tiếp theo cho bạn Nhân vào game chơi trực tiếp."*

---

## Phần 3 (3:30 – 6:30 | 3.0 phút) — SV2 (Nguyễn Thiện Nhân)
**Mục tiêu:** Copy IP vào Minecraft chơi live (nêu SG khóa IP `/32`) → thấy `PlayerCount = 1` → mở S3 thấy backup & Lifecycle → thoát game & chứng minh Auto-Shutdown (`idle_monitor.py`).

- **Màn hình hiển thị:** Minecraft Client → Tab 2 (Status Web) → Tab 4 (S3 Backup) → Terminal SSH / Tab 3 (EC2 Console).
- **Thao tác & Lời thoại gợi ý (Nhân):**
  1. **(3:30 – 4:30) Vào game live & Security Group:**
     - Dán `IP:25565` vào Minecraft Client → kết nối thành công vào thế giới game, di chuyển/đặt 1–2 block.
     - Nêu nhanh Security Group `mc-server-sg` chỉ mở cổng `22` & `25565` cho IP `/32` của nhóm (không có `0.0.0.0/0`, IP lạ bị `Connection timed out`).
     - Quay nhanh Tab 2 (Status Web) cho thấy `PlayerCount = 1`.
  2. **(4:30 – 5:30) Backup & S3 Lifecycle:**
     - Chạy nhanh lệnh `/opt/minecraft-ops/backup.sh` (chỉ mất ~3.87 giây) hoặc mở sẵn Tab 4 (S3 `mc-world-backup-24110291/backups/`) bấm Refresh thấy file `world-*.tar.gz` (~22.2 MB), bấm sang tab **Management** chỉ **Lifecycle Rule** tự xóa backup cũ và **Block all public access = ON**.
     - Nhắc nhanh kết quả đo RTO `restore.sh` chỉ mất `1.74 giây`.
  3. **(5:30 – 6:30) Thoát game & Cơ chế Auto-Shutdown:**
     - Thoát Minecraft Client về màn hình chính (`PlayerCount` về `0`).
     - *Lưu ý kỹ thuật quay phim (tránh chờ 15 phút thời gian thực):* Giải thích ngắn gọn: *"Trong thực tế `idle_monitor.py` chờ 15 phút rảnh (`900s`) rồi tự chạy `backup.sh` và tắt máy — do giới hạn video 10 phút, nhóm tua nhanh (time-lapse / cắt chuyển cảnh) đến phút thứ 16."*
     - Cho xem log `journalctl -u minecraft-monitor` (`idle=989s` → `backup.sh` → `poweroff`) và EC2 Console chuyển về **`Stopped`**.
     - *Nói:* *"Như thầy thấy, sau đúng ngưỡng idle, EC2 đã tự backup bản cuối lên S3 và chuyển về `Stopped`. Mời bạn Hưng trình bày phần giám sát và chi phí."*

---

## Phần 4 (6:30 – 9:30 | 3.0 phút) — SV1 (Trần Văn Nhựt Hưng)
**Mục tiêu:** CloudWatch Dashboard, CloudWatch Logs, CloudWatch Alarm, EventBridge Rules, Lambda Watchdog & Chi phí / Tagging.

- **Màn hình hiển thị:** Tab 5 (CW Dashboard) → Tab 6 (CW Logs & Alarm) → Tab 7 (EventBridge & Learner Lab Budget).
- **Thao tác & Lời thoại chi tiết (Hưng):**
  1. **(6:30 – 7:30) CloudWatch Dashboard & Logs tập trung:**
     - **Thao tác:** Mở Tab 5 (`AutoGameServer-Dashboard`), rê chuột chỉ lần lượt 4 biểu đồ; sau đó chuyển qua Tab 6 mở Log Group `/gameserver/ec2` chỉ 3 luồng log.
     - **Lời thoại:**
       > *"Cảm ơn Nhân. Tiếp theo em xin trình bày phần giám sát tập trung, lớp tự dừng dự phòng và phân tích chi phí của hệ thống.*
       > *Đầu tiên là CloudWatch Dashboard `AutoGameServer-Dashboard` gồm 4 biểu đồ: Custom Metric `PlayerCount` do `idle_monitor.py` đẩy lên, `EC2 CPUUtilization`, lưu lượng mạng `NetworkIn/NetworkOut`, và số lượt gọi cũng như lỗi của các hàm Lambda.*
       > *Bên cạnh chỉ số, CloudWatch Agent trên EC2 tự động gom 3 luồng log — gồm log PaperMC, log `minecraft-monitor` và `backup.log` — về chung Log Group `/gameserver/ec2`, giúp nhóm kiểm tra sự cố mà không cần SSH vào máy chủ."*
  2. **(7:30 – 8:30) Lớp bảo vệ thứ 2 (CloudWatch Alarm + EventBridge + Lambda Watchdog):**
     - **Thao tác:** Chuyển qua mục **Alarms → `gameserver-idle-players-zero`** → mở Tab 7 (**EventBridge Rules**) chỉ 2 rule đang `Enabled` → quay lại **CloudWatch Logs → `/aws/lambda/gameserver-watchdog`** chỉ log thực tế.
     - **Lời thoại:**
       > *"Để phòng trường hợp script trên EC2 bị treo khiến máy chủ chạy xuyên đêm, nhóm xây dựng thêm lớp bảo vệ tự dừng thứ 2 hoàn toàn phía Serverless.*
       > *Cụ thể, CloudWatch Alarm `gameserver-idle-players-zero` theo dõi điều kiện `PlayerCount <= 0` trong 4 chu kỳ 5 phút liên tiếp, tức 20 phút, và đặt `Treat missing data as notBreaching` để tránh báo động giả khi EC2 đang tắt.*
       > *Khi Alarm chuyển sang trạng thái `ALARM`, EventBridge Rule `gameserver-alarm-autostop-fallback` sẽ lập tức kích hoạt Lambda `gameserver-watchdog`. Ngoài ra còn có Rule `gameserver-watchdog-schedule` chạy định kỳ mỗi 30 phút để kiểm tra sức khỏe EC2 và bản backup mới nhất trên S3 bằng S3 paginator.*
       > *Như thầy thấy trong log `/aws/lambda/gameserver-watchdog`, hàm đã chạy thực tế khi Alarm kích hoạt với thời gian xử lý chỉ khoảng 1.08 đến 1.19 giây và tiêu thụ 114 MB trên 128 MB RAM."*
  3. **(8:30 – 9:30) Chi phí thực tế, So sánh 24/7 vs On-demand, Tagging & Terraform:**
     - **Thao tác:** Mở trang **AWS Academy Learner Lab** chỉ thanh ngân sách `Used $2.5 of $50` (và có thể mở nhanh ảnh/bảng so sánh chi phí + ảnh Tagging Compliance `13/13` hoặc cấu trúc thư mục `iac/`).
     - **Lời thoại:**
       > *"Về chi phí vận hành: trên môi trường Learner Lab, vai trò `voclabs` bị hạn chế quyền xem Cost Explorer chi tiết, nhưng thanh ngân sách thực tế của Lab cho thấy sau hơn 3 tuần phát triển và kiểm thử, cả nhóm chỉ tiêu tốn đúng **2.5 đô trên tổng 50 đô**, tức chỉ 5% ngân sách.*
       > *Theo bảng giá chuẩn Region `us-east-1`, nếu chạy EC2 `t3.medium` 24/7 cả tháng sẽ tốn khoảng **33.39 đô**, còn khi áp dụng kiến trúc On-demand chơi trung bình 2 giờ mỗi ngày chỉ còn khoảng **5.57 đô mỗi tháng** — tiết kiệm được **khoảng 83.3%** chi phí.*
       > *Cuối cùng, 100% tài nguyên — tức 13 trên 13 tài nguyên — đều đã gắn đủ cặp thẻ `Project=AutoGameServer` và `Owner`, đồng thời toàn bộ hạ tầng được mã hóa bằng 2 module Terraform độc lập kèm script `deploy.sh` và `cleanup.sh` để dễ dàng tái lập hoặc dọn sạch sau khi demo."*

---

## Phần 5 (9:30 – 10:00 | 0.5 phút) — Cả 2 thành viên
- **Hưng:** *"Nhóm em đã hoàn thành toàn bộ hệ thống Auto Start/Stop Game Server chạy thật trên AWS, đạt mục tiêu tiết kiệm trên 80% chi phí, bảo mật nhiều lớp và có đầy đủ IaC."*
- **Nhân:** *"Sau buổi demo này nhóm sẽ tiến hành Cleanup kiểm tra không còn tài nguyên phát sinh phí. Cảm ơn thầy đã theo dõi phần trình bày của nhóm em!"*
