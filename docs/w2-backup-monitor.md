# W2.1 và W2.2: vận hành trên EC2

Các script trong `scripts/` được cài vào `/opt/minecraft-ops/`. Chúng dùng AWS CLI qua instance profile và đọc mật khẩu RCON từ `/opt/minecraft/server.properties`, không lưu mật khẩu trong repo. RCON phải được bảo vệ ở Security Group; kiểm tra thực tế cho thấy nó lắng nghe `0.0.0.0:25575`.

## Backup và restore

Chạy ` /opt/minecraft-ops/backup.sh` bằng user ubuntu. Script tìm các thư mục world trực tiếp trong `/opt/minecraft` có `level.dat`, tạm tắt autosave, yêu cầu lưu, nén, bật lại autosave và tải lên S3. Backup cùng phút bị từ chối. Nếu báo không thể bật lại autosave, cần xử lý ngay qua console Minecraft.

Backup ghi log mặc định tại `/var/log/minecraft-ops/backup.log`, trùng đường dẫn trong `scripts/cw-agent-config.json`. Trên EC2 đã cài đặt trước đó, tạo thư mục bằng `sudo install -d -o ubuntu -g ubuntu -m 0755 /var/log/minecraft-ops` trước khi cập nhật script và cấu hình lại CloudWatch Agent. Có thể đặt biến `BACKUP_LOG` thành đường dẫn file khác; thư mục cha phải tồn tại và user chạy backup phải có quyền ghi. Nếu đổi đường dẫn, cập nhật `file_path` tương ứng trong cấu hình CloudWatch Agent và nạp lại agent. Khi monitor gọi backup, cấu hình biến cho `minecraft-monitor.service` nếu cần thay mặc định.

Thử restore vào thư mục trống: `mkdir /tmp/restore-test` rồi `/opt/minecraft-ops/restore.sh world-YYYYMMDD-HHMM.tar.gz /tmp/restore-test`. Script không ghi đè world đang chạy. Kiểm tra `level.dat` và thử mở world bằng một server riêng trước khi kết luận khôi phục thành công.

## Monitor

Service `minecraft-monitor.service` chạy mỗi phút qua timer. Kiểm tra `systemctl status minecraft-monitor.timer` và `journalctl -u minecraft-monitor.service -n 50 --no-pager`. Mỗi lần đo thành công gửi PlayerCount lên CloudWatch. Không đọc được người chơi hoặc không gửi được metric sẽ xóa thời gian idle, không tắt máy. Grace period 10 phút tính từ boot và idle 15 phút tính đồng thời; kiểm tra gián đoạn quá 120 giây sẽ tính lại idle.

Mặc định `AUTO_STOP=0`: chỉ ghi log khi đủ ngưỡng. Sau khi thử player, restore và thống nhất ngưỡng, sửa override systemd thành `Environment=AUTO_STOP=1`, reload daemon và khởi động lại timer. Khi bật, script backup, kiểm tra lại player rồi gọi `sudo -n /usr/bin/systemctl poweroff`. Cần xác nhận sudo không cần mật khẩu đối với user chạy service. Player vẫn có thể kết nối trong khoảng rất ngắn giữa lần kiểm tra cuối và shutdown; thông báo và khóa kết nối nếu cần đảm bảo tuyệt đối.

### Hạn chế cần khắc phục sau

Monitor chỉ hỏi số người chơi qua RCON mỗi phút, không nhận sự kiện vào/thoát ngay khi xảy ra. Nếu một người vào rồi thoát giữa hai lần kiểm tra, monitor có thể bỏ sót lượt chơi và không reset thời gian idle; vì vậy không thể khẳng định khoảng idle phản ánh chính xác 15 phút liên tục không có người chơi. Thời điểm bắt đầu idle cũng có thể trễ đến khoảng một chu kỳ kiểm tra.

Hướng cải thiện sau: theo dõi sự kiện join/leave trong log kết hợp RCON, hoặc dùng sự kiện của plugin PaperMC; cần xử lý restart, mất log và kiểm tra lại trước shutdown. Giữ `AUTO_STOP=0` trong khi giới hạn này chưa được xử lý và kiểm thử theo yêu cầu nhóm.

Không lưu token hoặc mật khẩu vào log, ảnh chụp và Git. Cập nhật worklog, evidence và kiểm thử trong game trước khi đánh dấu hoàn tất.
