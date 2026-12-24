# Đặc tả W3.5 — Terraform cho hạ tầng Minecraft

**Trạng thái:** Đề xuất để triển khai

**Phụ trách:** Nhân (SV2), đồng thời thực hiện phần việc chung W3.4 và W3.7

**Phạm vi:** Network, Security Group, EC2 và UserData, S3 backup; kiểm thử triển khai sạch trong AWS Academy Learner Lab; tích hợp E2E và checkpoint tuần 3.

Theo bảng phân công, W3.4 và W3.7 được giao cho “Cả 2”; Nhân đảm nhận thực hiện các việc chung này. W3.6 thuộc SV1 và mã đã có trong `iac/02-serverless-monitoring/`; hai phần chưa được kiểm thử tích hợp cùng nhau. Việc Nhân thực hiện phần chung không tự thay thế được review độc lập của người còn lại.

## 1. Mục tiêu và kết quả bàn giao

Từ một thư mục làm việc và Terraform state mới, tạo được một môi trường thử độc lập gồm VPC, subnet public, đường ra Internet, security group, EC2 và bucket S3 private. EC2 sử dụng instance profile có sẵn, mặc định tên `LabInstanceProfile`; không tạo IAM role hoặc instance profile. Thu thập bằng chứng tạo, kiểm tra và dọn dẹp tài nguyên thử.

Kết quả bàn giao gồm mã trong `iac/01-infra-compute-s3/`, cấu hình mẫu không chứa secret, hướng dẫn thực thi, kết quả kiểm thử và minh chứng đã che thông tin nhạy cảm. Việc viết spec này chưa tạo tài nguyên và chưa chứng minh quyền AWS Academy hay khả năng triển khai thực tế.

## 2. Phạm vi và quyết định thiết kế

- Dùng Terraform AWS provider; cố định dải phiên bản Terraform/provider tương thích và commit `.terraform.lock.hcl`. Root module gọi các module `network`, `security-group`, `compute`, `storage`.
- Môi trường thử tạo tài nguyên mới với tên và state riêng; không import, sửa, gắn lại hay xóa hạ tầng hiện có. Không dùng bucket backup đang vận hành, SSM parameter `/gameserver/instance_id`, hoặc các Lambda, alarm và watchdog hiện có.
- Không tạo NAT Gateway, load balancer, IAM, DNS, API Gateway, Lambda, EventBridge, dashboard, alarm hoặc SSM parameter. Tích hợp chúng thuộc công việc khác.
- Chọn một public subnet trong một Availability Zone để giảm độ phức tạp và chi phí. Đây là môi trường một máy, không có tính sẵn sàng cao. Public IP có thể thay đổi khi stop/start; không cam kết địa chỉ cố định.
- EC2 dùng root EBS; world trên máy thử mất khi instance/volume bị xóa. Backup vào bucket thử là cách kiểm tra luồng dữ liệu; không coi là khôi phục dữ liệu vận hành.
- Sử dụng local state riêng cho bài thử; không commit state, plan, credentials, private key hay file biến thực tế. State và plan vẫn có thể chứa thông tin nhạy cảm: bảo vệ và giữ lại state cho tới khi dọn dẹp xong.

## 3. Giao diện và cấu trúc dự kiến

```text
iac/01-infra-compute-s3/
├── main.tf                 # ghép module
├── versions.tf             # phiên bản Terraform và provider
├── variables.tf
├── outputs.tf
├── terraform.tfvars.example
├── .terraform.lock.hcl
└── modules/
    ├── network/
    ├── security-group/
    ├── compute/            # gồm template UserData
    └── storage/
```

Các biến tối thiểu: `aws_region` (mặc định `us-east-1`), `project_name`/`environment` để phân biệt môi trường, VPC CIDR, subnet CIDR, Availability Zone, danh sách CIDR quản trị, danh sách CIDR chơi Minecraft, AMI ID Ubuntu, instance type, dung lượng root volume, tên key pair nếu dùng SSH, tên instance profile (mặc định `LabInstanceProfile`), tên bucket duy nhất và số ngày hết hạn backup. Không hard-code account ID, instance ID, AMI ID hoặc IP cá nhân trong module. CIDR phải hợp lệ, subnet nằm trong VPC và CIDR quản trị không được mặc định là `0.0.0.0/0`.

Outputs tối thiểu: VPC ID, subnet ID, security group ID, instance ID, public IP/DNS và tên bucket. Mã thực tế có thể điều chỉnh tên biến/module nếu README và ví dụ thống nhất.

## 4. Yêu cầu chức năng

### 4.1 Network

- Tạo VPC, một public subnet, Internet Gateway, route table với route IPv4 mặc định qua Internet Gateway và association tới subnet. EC2 nhận public IPv4 để có đường kết nối và tải gói khi bootstrap.
- CIDR và AZ là tham số; không phụ thuộc default VPC. Gắn `Project=AutoGameServer`, `Owner=Nhan-24110291`, tên môi trường và `Name` cho các tài nguyên hỗ trợ tags. Cấu hình DNS của VPC cần hỗ trợ public DNS nếu output dùng tên DNS.

### 4.2 Security Group

- Chỉ mở inbound TCP 22 từ CIDR quản trị được cung cấp và TCP 25565 từ danh sách CIDR người chơi được cung cấp. Có thể để danh sách quản trị rỗng nếu không dùng SSH; quy trình kiểm thử phải chỉ rõ phương thức truy cập thực tế.
- Không mở TCP 25575 (RCON) ra mạng. Script hiện tại dùng RCON và tài liệu W2 ghi nhận RCON có thể lắng nghe trên mọi interface; SG phải chặn truy cập từ ngoài. Thiết lập RCON bind localhost nếu phần cài đặt hỗ trợ và kiểm tra thực tế.
- Cho phép outbound cần thiết để tải gói và gọi dịch vụ AWS; mặc định cho phép outbound IPv4, ghi rõ trade-off trong README. Không tự mở thêm cổng vào.

### 4.3 EC2 và UserData

- Tạo một Ubuntu EC2 bằng AMI ID, instance type, dung lượng EBS và key pair do người chạy cung cấp; AMI phải tương thích kiến trúc instance và region. Gắn instance profile theo tên tham số, mặc định `LabInstanceProfile`. Xác nhận profile tồn tại, được phép gắn và có quyền cần thiết trước khi chạy; Terraform không tạo hay sửa IAM.
- Bật IMDSv2 bắt buộc, mã hóa root EBS nếu Lab hỗ trợ, tag EC2 và EBS. Dùng subnet và SG từ các module tương ứng.
- UserData phải có mục tiêu cụ thể và có thể kiểm chứng: chuẩn bị hệ điều hành Ubuntu, cài Java tương thích với bản Paper được chọn, AWS CLI, Python 3 và công cụ hệ thống cần thiết; tạo `/opt/minecraft` và `/opt/minecraft-ops/` với quyền phù hợp. Ghi log tiến trình và trả lỗi rõ ràng khi bootstrap thất bại. Không ghi secret vào UserData, state, log hoặc repo.
- Bootstrap Minecraft hoàn chỉnh chỉ được đánh dấu đạt khi có nguồn Paper và script vận hành được ghim phiên bản/commit, truy cập được từ EC2, có bước kiểm tra tính toàn vẹn, cấu hình `eula.txt` theo sự chấp thuận của người triển khai, systemd service và kiểm thử khởi động thành công. File `paper-26.3-273.jar` hiện có trong repo không tự xuất hiện trên EC2; phải xác định nguồn phân phối trước khi triển khai. Nếu chưa chốt nguồn và cấu hình, ghi rõ bootstrap mới chuẩn bị máy, không tuyên bố server đã hoạt động.
- Không tự bật auto-stop; W2 hiện yêu cầu giữ `AUTO_STOP=0` khi giới hạn monitor chưa xử lý. Không đưa mật khẩu RCON vào Terraform/UserData; cấu hình runtime an toàn và kiểm thử RCON là bước tích hợp riêng.
- UserData thông thường chạy lúc khởi tạo máy; README phải mô tả cách kiểm tra cloud-init và hành vi khi cập nhật UserData, tránh giả định script luôn chạy lại sau mỗi lần khởi động.

### 4.4 S3

- Tạo bucket mới với tên do người chạy cung cấp, duy nhất theo quy tắc S3; bật đầy đủ bốn thiết lập Block Public Access, mã hóa phía server và lifecycle hết hạn các object thuộc `backups/`, mặc định đề xuất 14 ngày, có thể cấu hình 7–14 ngày theo yêu cầu nhóm.
- Không cấu hình public read. Không dùng `force_destroy` để tự xóa object; kiểm thử dọn object trong bucket thử là bước riêng có chủ đích. Không sử dụng lại tên bucket hiện tại. Theo dõi chi phí lưu trữ và tài nguyên đang chạy.
- Kiểm tra quyền thực tế của `LabInstanceProfile` với bucket thử; tên profile không đảm bảo quyền S3. Nếu quyền hoặc chính sách Lab không cho phép, ghi lỗi và đánh dấu phần kiểm thử phụ thuộc là bị chặn.

## 5. Quy trình triển khai và kiểm thử sạch

1. **Chuẩn bị:** xác nhận account, `us-east-1`, quota, ngân sách và quyền Lab; chọn AMI Ubuntu, instance type/size được Lab cho phép, key pair hoặc phương thức truy cập, CIDR IP hiện tại, bucket name mới và profile. Chọn tên môi trường thử riêng, xác nhận không trùng tài nguyên hiện hữu. Lưu biến thực tế ngoài Git.
2. **Kiểm tra tĩnh:** `terraform fmt -check -recursive`, `terraform init`, `terraform validate`. Ghi phiên bản công cụ, kết quả và lỗi nếu có.
3. **Xem kế hoạch:** chạy `terraform plan -out=...` với biến môi trường thử. Kiểm tra chỉ tạo tài nguyên thuộc W3.5, CIDR đúng, profile đúng, không có thao tác với hạ tầng hiện tại. Không đăng plan/state nguyên văn nếu chứa dữ liệu nhạy cảm.
4. **Deploy:** áp dụng plan đã kiểm tra trong môi trường thử. Lưu thời điểm, kết quả và output đã che các giá trị cần bảo mật. Nếu lỗi quyền/quota, ghi nguyên nhân và tài nguyên đã tạo dở để dọn theo state; không xem là đạt.
5. **Xác nhận AWS:** kiểm tra VPC/subnet/route/IGW, các rule SG, instance profile, trạng thái EC2 và trạng thái kiểm tra EC2; kiểm tra bucket private, mã hóa, lifecycle và tag. Kiểm tra cloud-init hoàn thành thành công và các thành phần bootstrap ở mục 4.3 tồn tại; kiểm tra cổng bị chặn/được phép từ nguồn phù hợp. Network test phải phân biệt lỗi SG với ứng dụng chưa lắng nghe.
6. **Kiểm tra S3 từ EC2:** dùng profile của instance upload, đọc và xóa một object thử trong bucket thử. Không ghi thông tin xác thực. Nếu đã triển khai đủ Minecraft và script backup, kiểm tra backup/restore riêng với world thử; không thay thế kiểm tra đó bằng việc upload object đơn giản.
7. **Kiểm tra hội tụ:** chạy lại `terraform plan` với cùng biến; kỳ vọng không còn thay đổi ngoài ý muốn. Điều tra và ghi rõ sai lệch nếu có.
8. **Dọn dẹp:** xác nhận đúng account, state, tên bucket và danh sách tài nguyên thử trong destroy plan. Chỉ xóa object thử do bài test tạo trong bucket thử sau khi xác nhận không có dữ liệu cần giữ; sau đó destroy môi trường thử và kiểm tra lại không còn tài nguyên/chi phí thử. Không đụng bucket hoặc server đang vận hành. Giữ lại state cho đến khi xác minh dọn xong.

Hướng dẫn cá nhân được lưu ngoài Git. Nếu bước 4–8 chưa chạy trên AWS thì đánh dấu **chưa kiểm thử end-to-end**, không dùng kết quả validate để thay thế.

### Kết nối với W3.6 của Hưng

W3.5 (`iac/01-infra-compute-s3`) và W3.6 (`iac/02-serverless-monitoring`) là hai root module độc lập, mỗi phần có Terraform state và biến riêng. W3.5 tạo bucket backup private; W3.6 tạo bucket riêng để host web, không phải bucket backup. Không chạy Terraform từ thư mục `iac/` chung.

Khi tích hợp vào môi trường được thống nhất, sau khi W3.5 đã apply và còn hoạt động, lấy output `instance_id` và `bucket_name` của W3.5, điền lần lượt vào biến `instance_id` và `backup_bucket_name` của W3.6. Kiểm tra hai bên cùng account và region. Thông số trong file ví dụ W3.6 không tự cập nhật và không được mặc định dùng cho môi trường thử.

W3.6 hiện dùng tên cố định cho Lambda, alarm, EventBridge và SSM, trong đó SSM có `overwrite = true`; deploy W3.6 vào cùng account có thể đụng tài nguyên đang vận hành hoặc thay đổi cấu hình hiện tại. Không áp dụng nó vào môi trường đang dùng để thử W3.5; cần review, cô lập hoặc thống nhất phương án tích hợp trước. Hai phần chưa được test end-to-end cùng nhau.

## 6. Tiêu chí nghiệm thu

- [ ] Cấu trúc module và README đủ để người khác tái hiện bằng đầu vào hợp lệ; không có secret hoặc state trong Git.
- [ ] Format, init và validate thành công; plan sạch trước khi apply, và plan sau apply không đề xuất thay đổi ngoài ý muốn.
- [ ] Từ state mới tạo được đầy đủ network, SG, EC2 và bucket thử; instance dùng profile được truyền vào. Các tài nguyên khác đang vận hành không bị thay đổi.
- [ ] SG và bucket đáp ứng mục 4; tag áp dụng cho tài nguyên hỗ trợ; UserData hoàn thành các bước đã cam kết và có log kiểm chứng.
- [ ] Truy cập quản trị và kiểm tra kết nối theo CIDR được xác nhận; RCON không truy cập được từ ngoài. Kiểm tra S3 từ EC2 thành công hoặc ghi rõ bị chặn bởi quyền Lab.
- [ ] Thu thập evidence và worklog: thời gian, region, tên môi trường thử, kết quả từng bước, ảnh/đầu ra đã che, lỗi và giới hạn. Kiểm tra destroy hoàn tất và không còn tài nguyên thử.
- [ ] Phân biệt rõ kết quả hạ tầng với kết quả chạy Minecraft/backup/restore. Nếu một trong các kiểm tra bắt buộc bị chặn, ghi **chưa hoàn thành** và lý do.

## 7. Trình tự thực hiện

1. Kiểm tra cấu hình và quyền thực tế của Lab, chọn nguồn AMI/Paper và cách truy cập EC2.
2. Tạo root module, biến, outputs, tags và module network/SG; chạy kiểm tra tĩnh.
3. Thêm module storage và compute/UserData; cập nhật hướng dẫn và cấu hình ví dụ.
4. Chạy quy trình triển khai sạch, ghi nhận kết quả và xử lý lỗi; hoàn tất dọn dẹp.
5. Review chéo, cập nhật worklog/evidence và tạo PR theo quy ước nhóm.

## 8. W3.4 — Tích hợp end-to-end và rà soát bảo mật

**Mục tiêu:** kiểm tra toàn bộ chuỗi Web → API → Lambda → EC2 → Game → CloudWatch/S3 → auto-stop trên môi trường được nhóm thống nhất, có theo dõi trạng thái và kết quả từng chặng. W3.4 bao gồm các thành phần W3.6 do SV1 phụ trách, vì vậy trước khi test phải xác nhận đúng mã/cấu hình đã hoàn thành, cách deploy và quyền truy cập. Không suy ra W3.6 đã sẵn sàng chỉ từ trạng thái trong bảng.

1. Lập sơ đồ cấu hình và đối chiếu các điểm nối: URL/API và xác thực, instance ID được Lambda sử dụng, region, cổng game, namespace/dimension metric, bucket và prefix backup, lịch/điều kiện auto-stop. Ghi rõ môi trường thử và tài nguyên liên quan. EC2/bucket mới của W3.5 không tự được hệ thống serverless hiện tại nhận diện; chỉ kết nối chúng qua cấu hình thử có kiểm soát, tránh đổi SSM hoặc làm gián đoạn hệ thống đang dùng ngoài phạm vi test được thống nhất.
2. Kiểm tra Web gọi API và Lambda xử lý yêu cầu hợp lệ, yêu cầu không hợp lệ bị từ chối; xác nhận đúng EC2 thử chuyển trạng thái và server sẵn sàng. Không đưa token hoặc thông tin xác thực vào ảnh/log.
3. Kết nối game bằng client, xác nhận số người chơi được ghi nhận; đối chiếu metric CloudWatch với instance thử. Thử backup sang bucket thử, kiểm tra object và restore vào vị trí thử riêng; xác nhận dữ liệu khôi phục dùng được theo hướng dẫn W2.
4. Kiểm thử auto-stop bằng world thử: xác nhận điều kiện idle, backup cuối và trạng thái EC2 sau khi dừng. Cấu hình W2 hiện giữ `AUTO_STOP=0` do giới hạn phát hiện player; không bật trên môi trường vận hành chỉ để lấy minh chứng. Nếu cần thử chức năng dừng tự động, cô lập môi trường thử, xác nhận rủi ro và điều kiện test, rồi khôi phục cấu hình sau thử. Kiểm tra riêng watchdog nếu thuộc kịch bản tích hợp, chú ý watchdog hiện có thể dừng instance mà không thực hiện backup cuối theo tài liệu W3.2.
5. Rà soát không lộ credentials trong repo, cấu hình, log, screenshot và output chia sẻ; kiểm tra giới hạn truy cập API, SG, RCON và S3 theo cấu hình thực tế. Ghi lỗi và giới hạn chưa xử lý, không đưa secret vào báo cáo.
6. Lưu bằng chứng tổng hợp tại `evidence/w3/e2e-integration.png` theo bảng phân công, kèm ghi chú về môi trường, thời gian, đầu vào đã che và kết quả từng chặng. Nếu một chặng không chạy được, ghi **chưa đạt** và nguyên nhân; không thay bằng kết quả kiểm tra tĩnh.

## 9. W3.7 — Review, tags và checkpoint tuần 3

1. **Review PR IaC:** đối chiếu W3.5 và W3.6 với spec, plan, bảo mật, khả năng deploy/cleanup và các kết quả test. Ghi nhận xét, lỗi và trạng thái xử lý trên PR theo quy trình nhóm. Nhân tự kiểm tra cả hai phần; để đáp ứng yêu cầu **review chéo**, cần một thành viên khác review độc lập PR của Nhân. Không đánh dấu review chéo hoàn tất khi chỉ có tự review.
2. **Rà soát tags 100% tài nguyên:** kiểm kê tài nguyên thuộc dự án theo account/region và so sánh với quy ước `Project=AutoGameServer`, `Owner` tương ứng. Kiểm tra bằng chứng tagging compliance, gồm cả tài nguyên tạo thủ công và qua IaC; ghi rõ các loại tài nguyên không hỗ trợ tag hoặc không kiểm tra được, cùng cách xử lý/ngoại lệ nếu rubric cho phép. Sửa thiếu sót trong phạm vi được nhóm thống nhất và kiểm tra lại.
3. **Stop EC2:** xác định chính xác instance cần dừng, kiểm tra có người chơi hay tác vụ đang chạy, hoàn tất backup theo quy trình và xác nhận trạng thái trước/sau khi stop. Điều phối với nhóm trước khi tác động instance đang vận hành; tài nguyên thử W3.5 vẫn được dọn theo mục 5.
4. **Checkpoint:** đối chiếu rubric tuần, cập nhật `worklog/week3.md` với người thực hiện, công việc, liên kết PR, kết quả E2E, tagging, trạng thái EC2, lỗi và việc còn lại; lưu ảnh tagging compliance đã che thông tin nhạy cảm. Chuẩn bị và nộp checkpoint theo kênh của nhóm/giảng viên.

**Tiêu chí hoàn thành bổ sung:** E2E có bằng chứng hoặc ghi rõ chặng bị chặn; review chéo có người review độc lập; kiểm kê tag có kết quả và bằng chứng; EC2 được xử lý đúng instance; worklog và checkpoint phản ánh đúng thực tế. Không đánh dấu hoàn tất chỉ vì đã viết spec.

## 10. Tham khảo

- [Terraform: import tài nguyên hiện có](https://developer.hashicorp.com/terraform/language/import/single-resource) — ngoài phạm vi môi trường thử sạch.
- [AWS provider: S3 public access block](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block).
- Tài liệu nội bộ: [README](../README.md), [vận hành backup và monitor](w2-backup-monitor.md), [monitoring và watchdog](w3-monitoring-watchdog.md).
