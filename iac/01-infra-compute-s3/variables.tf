variable "aws_region" {
  type    = string
  default = "us-east-1"
}
variable "environment" {
  type        = string
  description = "Tên riêng cho môi trường thử."
  default     = "w3-clean-test"
}
variable "vpc_cidr" {
  type    = string
  default = "10.42.0.0/16"
  validation {
    condition     = can(cidrnetmask(var.vpc_cidr))
    error_message = "vpc_cidr phải là IPv4 CIDR hợp lệ."
  }
}
variable "subnet_cidr" {
  type    = string
  default = "10.42.1.0/24"
  validation {
    condition     = can(cidrnetmask(var.subnet_cidr))
    error_message = "subnet_cidr phải là IPv4 CIDR hợp lệ."
  }
}
variable "availability_zone" {
  type        = string
  description = "AZ của subnet, ví dụ us-east-1a."
}
variable "admin_cidrs" {
  type        = list(string)
  description = "IPv4 CIDR được SSH; dùng /32 cho IP cá nhân."
  validation {
    condition     = alltrue([for c in var.admin_cidrs : can(cidrnetmask(c)) && try(tonumber(split("/", c)[1]) >= 8, false)])
    error_message = "Mỗi CIDR quản trị phải là IPv4 hợp lệ với prefix >= 8."
  }
}
variable "minecraft_cidrs" {
  type        = list(string)
  description = "IPv4 CIDR được phép kết nối Minecraft."
  validation {
    condition     = alltrue([for c in var.minecraft_cidrs : can(cidrnetmask(c)) && try(tonumber(split("/", c)[1]) >= 8, false)])
    error_message = "Mỗi CIDR Minecraft phải là IPv4 hợp lệ với prefix >= 8."
  }
}
variable "ami_id" {
  type        = string
  description = "AMI Ubuntu 24.04 LTS ở đúng region và kiến trúc."
}
variable "instance_type" {
  type    = string
  default = "t3.small"
}
variable "root_volume_size" {
  type    = number
  default = 16
  validation {
    condition     = var.root_volume_size >= 8 && floor(var.root_volume_size) == var.root_volume_size
    error_message = "root_volume_size phải là số nguyên >= 8 GiB."
  }
}
variable "key_name" {
  type        = string
  description = "Tên EC2 key pair có sẵn trong region."
}
variable "instance_profile_name" {
  type    = string
  default = "LabInstanceProfile"
}
variable "bucket_name" {
  type        = string
  description = "Tên bucket MỚI, duy nhất; không dùng bucket vận hành."
}
variable "backup_retention_days" {
  type    = number
  default = 14
  validation {
    condition     = var.backup_retention_days >= 7 && var.backup_retention_days <= 14 && floor(var.backup_retention_days) == var.backup_retention_days
    error_message = "Chọn số ngày nguyên trong khoảng 7–14."
  }
}
