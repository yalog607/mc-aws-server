# Worklog Tuần 4 (29/12/2026 – 01/01/2027)

- **Đề tài:** A Game Server (Minecraft PaperMC) That Automatically Starts and Stops Based on Players
- **Môi trường dùng chung:** AWS Academy Learner Lab – Account `5491-0582-2804`, Region `us-east-1`
- **Tổng thời lượng Tuần 4:** **18.0 giờ** (`Trần Văn Nhựt Hưng`: **9.0 giờ** | `Nguyễn Thiện Nhân`: **9.0 giờ**)
- **Tổng thời lượng toàn dự án (4 tuần):** **72.0 giờ** (`36.0 giờ/SV` – đạt chuẩn Rubric `>= 32 giờ/SV`)

---

## 1. Bảng nhật ký công việc Tuần 4

| Ngày | Thành viên | Đầu việc | Nội dung thực hiện & Bằng chứng | Số giờ |
| :---: | :--- | :---: | :--- | :---: |
| 29/12 | Trần Văn Nhựt Hưng | W4.2 | Chạy kiểm thử có số đo tầng Serverless & Monitoring: 5 mẫu `GET /status` (`avg 648.2 ms`), `POST /start` (`1.17 s`), `401` sai token (`386 ms`), chặn Start trùng (`already_running`, `736 ms`), `403` IP lạ, xác nhận CW Alarm & Watchdog log (`1,079–1,196 ms`). Lưu `docs/w4-test-serverless.md` + 8 ảnh `evidence/w4/test-*`. | 1.5h |
| 29/12 | Trần Văn Nhựt Hưng | W4.3 | Ghi nhận ngân sách thực tế Learner Lab (cập nhật cuối kỳ `$3.10 / $50.00`), chụp bằng chứng giới hạn Cost Explorer trên `voclabs`, lập bảng so sánh chi phí 24/7 (`~$33.39`) vs On-demand 2h/ngày (`~$5.57`, tiết kiệm `~83.3%`). Lưu `docs/w4-cost-analysis.md` + 2 ảnh `cost-*`. | 1.5h |
| 30/12 | Trần Văn Nhựt Hưng | W4.4 | Vẽ `docs/architecture-final.png` khớp 100% AWS thực tế, soạn nháp phần SV1 (`docs/final-report-sv1-draft.md`), mở PR #14 (`c5c2941`, `03cda58`) được Nhân Official Review & Merge (`e89d479`). | 1.5h |
| 30/12 | Nguyễn Thiện Nhân | W4.1 | Chạy kiểm thử có số đo tầng Infra/Game: cold-start `29.90 s`, `backup.sh` `3.868 s` / `22.2 MB`, RTO `restore.sh` `1.740 s`, độ chính xác auto-shutdown `993 s` (`+93 s`), test chặn IP SG `/32`. Lưu `docs/w4-test-infra.md` + 9 ảnh `evidence/w4/test-infra-*` & mở PR #15. | 2.5h |
| 31/12 | Trần Văn Nhựt Hưng | W4.4, W4.5 | Official Review (Approve) & Merge PR #15 (`797fb69`); ghép hoàn chỉnh `docs/Final_Report.docx` (28 trang, 9 chương + Appendix A & B) và viết kịch bản quay Video Demo 2 Session (`docs/demo-video-script.md`). | 2.5h |
| 31/12 | Nguyễn Thiện Nhân | W4.4 | Rà soát, đóng góp nội dung phần SV2 (Ch. 3, 4, 5, 7) trong Báo cáo Final và kiểm tra đồng nhất số liệu W4.1. | 3.0h |
| 01/01 | Cả 2 SV | W4.5, W4.6, W4.7, W4.8 | Phối hợp quay Video Demo live (`≤ 10 phút`), thực hiện Cleanup (`0` EC2 running, `0` EIP, `0` NAT GW, `0` ELB — `evidence/w4/cleanup-proof.png`, `cleanup-ec2-stopped.png`), chạy Mock Authorship Check (hỏi chéo 5 mục), xuất `Final_Report.pdf` & hoàn tất Pre-Submission Checklist 12/12. | Hưng: 2.0h / Nhân: 3.5h |

---

## 2. Pre-Submission Checklist (12/12 Hạng mục)

- [x] **1.** Mọi tài nguyên đều gắn đủ cặp thẻ `Project=AutoGameServer` & `Owner` (`13/13` – `evidence/w3/tagging-compliance.png`).
- [x] **2.** Không tạo mới IAM User/Role/Policy trên Learner Lab (`LabRole` & `LabInstanceProfile`).
- [x] **3.** Không chứa secrets/token/key/tfstate trong repo Git (`.gitignore` đầy đủ, ảnh chụp không lộ token).
- [x] **4.** Bảo mật nhiều lớp đã kiểm chứng: SG khóa `/32` (CIDR `>= /8`), API GW khóa `/32` (`403`), Lambda kiểm tra `SSM SecureString` (`401`) & chặn Start trùng.
- [x] **5.** Có đủ số liệu kiểm thử thực tế cả 2 mảng: W4.1 (cold-start, backup, RTO, auto-shutdown, SG) và W4.2 (API latency, 401/403/Start trùng, Watchdog log).
- [x] **6.** Có phân tích chi phí W4.3 (ngân sách thực tế `$3.10/$50`, giới hạn Cost Explorer `voclabs`, so sánh 24/7 vs On-demand tiết kiệm `~83.3%`).
- [x] **7.** Có 2 module Terraform IaC hoàn chỉnh (`iac/01-infra-compute-s3/`, `iac/02-serverless-monitoring/`) kèm `deploy.sh`, `cleanup.sh`, `README.md`.
- [x] **8.** Quy trình Git Tuần 4 chuẩn chỉnh: commit rải đều, mọi PR Tuần 4 đều có Official Review (Approve) trước khi merge.
- [x] **9.** Báo cáo Final (`Final_Report.docx` / `Final_Report.pdf`) đủ 9 chương theo Rubric, độ dài nằm gọn trong 15–30 trang, kèm `architecture-final.png`.
- [x] **10.** Đầy đủ Worklog 4 tuần (`>= 32h/SV`, `72h/nhóm`) và Khai báo AI (Appendix B, trung bình `~35% < 70%`).
- [x] **11.** Video Demo live trên AWS (`≤ 10 phút`, cả 2 SV cùng thuyết trình): https://drive.google.com/drive/folders/1I_HNbf2g5fwbAeRGydfmSSVsQWMssU8f
- [x] **12.** Đã thực hiện Cleanup & lưu bằng chứng `evidence/w4/cleanup-proof.png` (`0` EC2 running, `0` EIP/NAT/ELB) và bấm `End Lab`.
