# Kết quả Kiểm thử Hạ tầng & Game Server – Tuần 4 (W4.1)

- **Người thực hiện:** Nguyễn Thiện Nhân (`24110291` – SV2)
- **Ngày đo đạc:** 30/12/2026
- **Môi trường:** AWS Academy Learner Lab – Account `5491-0582-2804`, Region `us-east-1` (`us-east-1c`)
- **EC2 Instance:** `mc-game-server` (`i-0a83e31f2de7f195e`, `t3.medium`, Private IP: `172.31.25.25`)
  - Public IP phiên đo cold-start / backup: `54.236.95.91`
  - Public IP phiên đo auto-shutdown (sau khi Stop/Start): `3.208.24.139`
- **S3 Backup Bucket:** `s3://mc-world-backup-24110291/backups/`
- **Security Group:** `mc-server-sg` (`sg-04c410d27792ac911`, VPC `vpc-0b844198832a9d40f`)

---

## 1. Đo thời gian Cold-start EC2

Đo trực tiếp trên **AWS EC2 Console** bằng đồng hồ bấm giờ Windows (**Clock Stopwatch**) từ lúc khởi động `i-0a83e31f2de7f195e` (`t3.medium`):

| Mốc đo | Sự kiện | Thời gian ghi nhận | Ghi chú |
| :---: | :--- | :---: | :--- |
| **Lap 1 (`t1`)** | EC2 `i-0a83e31f2de7f195e` chuyển sang trạng thái `Running` | **`29.90 s`** (`00:00:29.90`) | `ec2-54-236-95-91...` đã sẵn sàng nhận Public IPv4 |
| **Mốc chụp ảnh** | Đồng hồ vẫn đang tiếp tục chạy sau khi EC2 `Running` | **`33.14 s`** (`00:00:33.14`) | Thời điểm chụp màn hình xác nhận máy đã lên `Running` |

- **Bằng chứng:** [test-infra-cold-start.png](../evidence/w4/test-infra-cold-start.png)

---

## 2. Đo thời gian chạy Backup & Dung lượng trên S3

### 2.1. Thời gian thực thi `backup.sh`
Chạy trực tiếp qua SSH (`ubuntu@54.236.95.91`) với lệnh `time /opt/minecraft-ops/backup.sh`:

| Chỉ số | Giá trị đo được | Ghi chú |
| :--- | :---: | :--- |
| **Real (tổng thời gian thực)** | **`3.868 s`** (`0m3.868s`) | Bao gồm RCON `save-off`, `save-all flush`, nén `.tar.gz`, `save-on`, kiểm tra & upload S3 |
| **User** | `3.123 s` (`0m3.123s`) | CPU ở user space (nén `tar -czf`) |
| **Sys** | `0.358 s` (`0m0.358s`) | CPU ở kernel space |
| **Tài nguyên EC2 lúc đo** | Disk `/`: `15.9% / 23.17 GB`, RAM: `44%` | `119` processes, System load `0.0` |

- **Bằng chứng:** [test-infra-backup-duration.png](../evidence/w4/test-infra-backup-duration.png)

### 2.2. Dung lượng các bản backup trên S3 (`s3://mc-world-backup-24110291/backups/`)
Ghi nhận trên **AWS S3 Console** (`Objects: 9`, Storage class: `Standard`):

| Tên file backup | Thời điểm lưu (UTC+07:00) | Dung lượng | Storage Class |
| :--- | :--- | :---: | :---: |
| `world-20261223-1502.tar.gz` | 23/12/2026 22:02:51 | `8.8 MB` | `Standard` |
| `world-20261223-1505.tar.gz` | 23/12/2026 22:05:16 | `8.8 MB` | `Standard` |
| `world-20261224-1444.tar.gz` | 24/12/2026 21:44:05 | `8.8 MB` | `Standard` |
| `world-20261224-1651.tar.gz` | 24/12/2026 23:51:58 | `14.2 MB` | `Standard` |
| `world-20261224-1729.tar.gz` | 25/12/2026 00:29:30 | `22.2 MB` | `Standard` |
| `world-20261230-0958.tar.gz` | 30/12/2026 16:58:51 | `22.2 MB` | `Standard` |
| **`world-20261230-1001.tar.gz`** | **30/12/2026 17:01:52** | **`22.2 MB`** | `Standard` |

- **Bằng chứng:** [test-infra-backup-s3-size.png](../evidence/w4/test-infra-backup-s3-size.png)

---

## 3. Đo RTO Restore từ S3

Chạy trực tiếp trên EC2 bằng lệnh:
```bash
mkdir -p /tmp/restore-test
time /opt/minecraft-ops/restore.sh world-20261230-1001.tar.gz /tmp/restore-test
```

| Chỉ số | Giá trị đo được | Ghi chú |
| :--- | :---: | :--- |
| **File khôi phục** | `world-20261230-1001.tar.gz` (`22.2 MB`) | Bản backup mới nhất trên S3 |
| **Real (tổng thời gian tải + giải nén)** | **`1.740 s`** (`0m1.740s`) | Không ghi đè server đang chạy |
| **User** | `1.286 s` (`0m1.286s`) | Giải nén & kiểm tra `level.dat` |
| **Sys** | `0.186 s` (`0m0.186s`) | Thao tác I/O ổ đĩa |
| **Kết quả** | **`PASS`** | `Restored to /tmp/restore-test; live server was not changed` |

- **Bằng chứng:** [test-infra-restore-rto.png](../evidence/w4/test-infra-restore-rto.png)

---

## 4. Kiểm thử độ chính xác Auto-Shutdown (`idle_monitor.py`)

Cấu hình trong `scripts/idle_monitor.py` & `scripts/minecraft-monitor.timer`:
- Chu kỳ kiểm tra: `1 phút` (`OnUnitActiveSec=1min`).
- Ngưỡng an toàn: `GRACE_SECONDS = 600 s` (10 phút sau khi boot), `IDLE_SECONDS = 900 s` (15 phút liên tục `0 player`).

### Diễn biến thực tế từ `journalctl -u minecraft-monitor` (`30/12/2026`)

| Thời gian (UTC) | Giờ Việt Nam (UTC+7) | Log thực tế | Phân tích |
| :---: | :---: | :--- | :--- |
| `~11:34:28` | `~18:34:28` | Mốc bắt đầu đếm `idle=0s` (khớp ảnh `0/10` lúc `18:33`) | `11:50:57 - 989s = 11:34:28 UTC` |
| `11:45:03` | `18:45:03` | `players=0 uptime=1002s idle=634s` | Đã qua Grace period (`1002s > 600s`) |
| `11:46:17` | `18:46:17` | `players=0 uptime=1077s idle=709s` | Chưa đủ ngưỡng `900s` |
| `11:48:17` | `18:48:17` | `players=0 uptime=1197s idle=829s` | Chưa đủ ngưỡng `900s` |
| **`11:49:27`** | **`18:49:27`** | **`players=0 uptime=1267s idle=899s`** | Thiếu đúng **1 giây** so với `900s` → không tắt sớm |
| **`11:50:57`** | **`18:50:57`** | **`players=0 uptime=1357s idle=989s`** | Vượt `900s` → chạy `backup.sh` rồi gọi `poweroff` |
| **`11:51:01`** | **`18:51:01`** | `Broadcast message from root: The system will power off now!` | EC2 tự tắt sau **~4 s** chạy backup (khớp phép đo `3.868 s`) |

- **Tổng thời gian rảnh thực tế đến khi tắt máy:** **`993 s` (`16 phút 33 giây`)** (`idle=989s` + `~4s` backup/poweroff).
- **Độ lệch so với cấu hình `900 s` (15 phút):** **`+93 s` (`+1 phút 33 giây`)** — hoàn toàn chính xác theo thiết kế do lần check trước vừa sát `899 s` (`< 900 s`), chu kỳ tiếp theo kích hoạt sau `~90 s` và thực hiện backup trước khi `poweroff`.
- **Bằng chứng:** [test-infra-autoshutdown-idle.png](../evidence/w4/test-infra-autoshutdown-idle.png), [test-infra-autoshutdown-log.png](../evidence/w4/test-infra-autoshutdown-log.png), [test-infra-autoshutdown-ec2-stopped.png](../evidence/w4/test-infra-autoshutdown-ec2-stopped.png)

---

## 5. Kiểm thử chặn IP bằng Security Group (`mc-server-sg`)

### 5.1. Cấu hình Inbound Rules trên AWS Console
- **Security Group:** `mc-server-sg` (`sg-04c410d27792ac911`), VPC `vpc-0b844198832a9d40f`
- **Mô tả:** `Allow SSH and Minecraft only from group IPs`
- **Inbound rules:** `4 Permission entries` (100% khóa `/32`, **không có `0.0.0.0/0`**); **Outbound rules:** `1 Permission entry`.

| Security group rule ID | IP Version | Type | Protocol | Port range | Source |
| :--- | :---: | :--- | :---: | :---: | :---: |
| `sgr-0bda26789b0314b4c` | IPv4 | SSH | TCP | `22` | `14.169.64.119/32` |
| `sgr-0d9ddcbd9dd3225b5` | IPv4 | Custom TCP | TCP | `25565` | `14.169.64.119/32` |
| `sgr-0bcebbebf64d5e36b` | IPv4 | Custom TCP | TCP | `25565` | `118.68.247.76/32` |
| `sgr-0b502f93ad93b0a90` | IPv4 | SSH | TCP | `22` | `118.68.247.76/32` |

### 5.2. Kết quả kiểm thử kết nối 2 chiều
- **IP hợp lệ (trong whitelist `/32`):** Kết nối SSH & Minecraft `MCAWS` (`25565`) thành công.
- **IP lạ (ngoài whitelist `/32`):** Kết nối vào Minecraft `26.3` bị chặn âm thầm bởi Security Group → hiển thị **`Failed to connect to the server` / `Connection timed out: getsockopt`**.
- **Bằng chứng:** [test-infra-sg-rules.png](../evidence/w4/test-infra-sg-rules.png), [test-infra-sg-blocked-ip.png](../evidence/w4/test-infra-sg-blocked-ip.png)

---

## 6. Bảng tổng hợp số đo W4.1

| Kịch bản kiểm thử | Cấu hình / Mục tiêu | Số đo thực tế | Trạng thái | Bằng chứng |
| :--- | :--- | :---: | :---: | :--- |
| **Cold-start EC2** | Khởi động `t3.medium` → `Running` | **`29.90 s`** (ảnh chụp ở `33.14 s`) | **PASS** | [test-infra-cold-start.png](../evidence/w4/test-infra-cold-start.png) |
| **Backup duration** | `time /opt/minecraft-ops/backup.sh` | **`3.868 s`** | **PASS** | [test-infra-backup-duration.png](../evidence/w4/test-infra-backup-duration.png) |
| **Backup size (S3)** | `s3://mc-world-backup-24110291/backups/` | **`22.2 MB`** (bản mới nhất) | **PASS** | [test-infra-backup-s3-size.png](../evidence/w4/test-infra-backup-s3-size.png) |
| **RTO restore từ S3** | `restore.sh world-20261230-1001.tar.gz` | **`1.740 s`** | **PASS** | [test-infra-restore-rto.png](../evidence/w4/test-infra-restore-rto.png) |
| **Auto-shutdown** | Grace `10p`, Idle `15p` (`900 s`) | **`16p33s` (`993 s`)**, lệch **`+93 s`** | **PASS** | [test-infra-autoshutdown-idle.png](../evidence/w4/test-infra-autoshutdown-idle.png), [test-infra-autoshutdown-log.png](../evidence/w4/test-infra-autoshutdown-log.png), [test-infra-autoshutdown-ec2-stopped.png](../evidence/w4/test-infra-autoshutdown-ec2-stopped.png) |
| **Chặn IP Security Group** | Chỉ mở `/32` cho TCP `22` & `25565` | 4 rules `/32`, IP lạ `Connection timed out` | **PASS** | [test-infra-sg-rules.png](../evidence/w4/test-infra-sg-rules.png), [test-infra-sg-blocked-ip.png](../evidence/w4/test-infra-sg-blocked-ip.png) |
