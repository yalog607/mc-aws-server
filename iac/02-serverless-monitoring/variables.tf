variable "aws_region" {
  description = "AWS Region triển khai (Learner Lab hỗ trợ us-east-1 hoặc us-west-2)"
  type        = string
  default     = "us-east-1"
}

variable "project_tag" {
  description = "Tag Project bắt buộc cho mọi tài nguyên"
  type        = string
  default     = "AutoGameServer"
}

variable "owner_tag" {
  description = "Tag Owner của SV1"
  type        = string
  default     = "Hung-24110232"
}

variable "lab_role_name" {
  description = "Tên IAM Role có sẵn trong AWS Academy Learner Lab"
  type        = string
  default     = "LabRole"
}

variable "instance_id" {
  description = "EC2 Instance ID của Minecraft Server (từ module 01-infra-compute-s3)"
  type        = string
}

variable "backup_bucket_name" {
  description = "Tên S3 Private Bucket lưu world backup (từ module 01-infra-compute-s3)"
  type        = string
  default     = "mc-world-backup-24110291"
}

variable "web_bucket_name" {
  description = "Tên S3 Bucket host Status Web Page (phải duy nhất toàn cầu)"
  type        = string
  default     = "mc-status-web-24110232"
}

variable "game_port" {
  description = "Cổng TCP của Minecraft PaperMC Server"
  type        = number
  default     = 25565
}

variable "allowed_ips" {
  description = "Danh sách Public IPv4 (có hoặc không kèm /32) của các thành viên được phép gọi API"
  type        = list(string)

  validation {
    condition = length(var.allowed_ips) > 0 && alltrue([
      for ip in var.allowed_ips :
      can(cidrnetmask("${trimsuffix(trimspace(ip), "/32")}/32"))
    ])
    error_message = "allowed_ips phải có ít nhất 1 địa chỉ IPv4 hợp lệ (có thể kèm hoặc không kèm /32)."
  }
}

variable "start_token" {
  description = "Token bí mật lưu trong SSM SecureString để xác thực POST /start"
  type        = string
  sensitive   = true
}

variable "grace_minutes" {
  description = "Thời gian chờ tối thiểu (phút) trước khi Watchdog dừng EC2 dự phòng"
  type        = number
  default     = 20
}

variable "watchdog_schedule_expression" {
  description = "Lịch chạy định kỳ cho EventBridge Watchdog Rule"
  type        = string
  default     = "rate(30 minutes)"
}
