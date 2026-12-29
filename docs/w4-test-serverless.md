# Kết quả Kiểm thử Serverless & Monitoring – Tuần 4 (W4.2)

- **Người thực hiện:** Trần Văn Nhựt Hưng (`24110232` – SV1)
- **Ngày đo đạc:** 29/12/2026
- **Môi trường:** AWS Academy Learner Lab – Account `5491-0582-2804`, Region `us-east-1`
- **API Endpoint:** `https://b8epvix3zg.execute-api.us-east-1.amazonaws.com/prod`
- **Status Web URL:** `http://mc-status-web-24110232.s3-website-us-east-1.amazonaws.com`

---

## 1. Đo độ trễ (Latency) API `GET /status` (5 mẫu liên tiếp)

Đo trực tiếp từ trình duyệt trên Status Web Page qua Chrome DevTools (Network – Fetch/XHR, `No throttling`):

| Lần đo | Endpoint | HTTP Status | Kích thước phản hồi | Thời gian phản hồi (ms) |
| :---: | :--- | :---: | :---: | :---: |
| 1 | `GET /status` | `200 OK` | `689 B` | `666 ms` |
| 2 | `GET /status` | `200 OK` | `690 B` | `625 ms` |
| 3 | `GET /status` | `200 OK` | `690 B` | `686 ms` |
| 4 | `GET /status` | `200 OK` | `688 B` | `680 ms` |
| 5 | `GET /status` | `200 OK` | `687 B` | `584 ms` |
| **Tổng hợp** | **Min / Avg / Max** | **5/5 Pass** | **~689 B** | **`584 ms` / `648.2 ms` / `686 ms`** |

- **Bằng chứng:** [test-api-latency-status.jpg](../evidence/w4/test-api-latency-status.jpg)

---

## 2. Kiểm thử các Edge Cases API (`POST /start`, `401`, `403`, Chặn Start trùng)

| Kịch bản kiểm thử | Điều kiện / Đầu vào | HTTP Status | Latency đo được | Kết quả thực tế | Trạng thái | Bằng chứng |
| :--- | :--- | :---: | :---: | :--- | :---: | :--- |
| **TC-01: Sai Token** | `POST /start` với `X-Start-Token` sai | `401 Unauthorized` | `386 ms` (lần 2: `395 ms`) | `{"error": "Unauthorized", "message": "Thiếu hoặc sai start_token."}` | **PASS** | [test-api-401.jpg](../evidence/w4/test-api-401.jpg) |
| **TC-02: Start hợp lệ** | `POST /start` đúng IP + đúng token khi EC2 `stopped` | `200 OK` | `1,170 ms` (`1.17 s`) | Gửi `ec2:StartInstances`, UI báo khởi động & tự khóa nút `Start Server` | **PASS** | [test-api-start-valid.jpg](../evidence/w4/test-api-start-valid.jpg) |
| **TC-03: Chặn Start trùng** | Gọi lại `POST /start` khi EC2 đang `running` | `200 OK` (`noop`) | `736 ms` | Frontend khóa nút + Backend trả `{"action": "already_running", "state": "running", "message": "Server đã đang chạy, không cần khởi động lại."}`, không gọi lại `StartInstances` | **PASS** | [test-api-duplicate-start-console.png](../evidence/w4/test-api-duplicate-start-console.png), [test-api-duplicate-start-network.jpg](../evidence/w4/test-api-duplicate-start-network.jpg) |
| **TC-04: IP ngoài Whitelist** | Truy cập `GET /status` từ IP không có trong Resource Policy `/32` | `403 Forbidden` | Bị chặn ngay tại API GW | `{"Message":"User: anonymous is not authorized to perform: execute-api:Invoke ... because no resource-based policy allows the execute-api:Invoke action"}` | **PASS** | [test-api-403-blocked-ip.jpg](../evidence/w4/test-api-403-blocked-ip.jpg) |

---

## 3. Kiểm thử CloudWatch Alarm, EventBridge & Lambda Watchdog

- **CloudWatch Alarm (`gameserver-idle-players-zero`):**
  - Điều kiện: `GameServer/Metrics → PlayerCount <= 0` trong `4 datapoints within 20 minutes` (`Treat missing data as notBreaching`).
  - Kết quả thực tế: Biểu đồ 1 tuần ghi nhận chính xác giai đoạn có người chơi (`PlayerCount = 1`) và chuyển sang trạng thái `In alarm` khi server rảnh quá 20 phút.
  - **Bằng chứng:** [test-monitoring-alarm.jpg](../evidence/w4/test-monitoring-alarm.jpg)
- **EventBridge Rule (`gameserver-alarm-autostop-fallback`) → Lambda `gameserver-watchdog`:**
  - Log thực tế ngày `29/12/2026` trong `/aws/lambda/gameserver-watchdog` xác nhận EventBridge đã kích hoạt Lambda Watchdog (`"trigger": "cloudwatch_alarm"`, `"alarm_name": "gameserver-idle-players-zero"`).
  - Hiệu năng đo được trên 3 lần gọi liên tiếp:
    - Lần 1 (Cold Start): `Duration = 1,196.26 ms`, `Billed Duration = 1,857 ms`, `Max Memory Used = 114 MB / 128 MB`.
    - Lần 2 (Warm): `Duration = 1,177.89 ms`, `Billed Duration = 1,178 ms`, `Max Memory Used = 114 MB / 128 MB`.
    - Lần 3 (Warm): `Duration = 1,078.89 ms`, `Billed Duration = 1,079 ms`, `Max Memory Used = 114 MB / 128 MB`.
  - **Bằng chứng:** [test-monitoring-watchdog-log.jpg](../evidence/w4/test-monitoring-watchdog-log.jpg)
