resource "aws_ssm_parameter" "instance_id" {
  name        = "/gameserver/instance_id"
  description = "EC2 Instance ID của Minecraft PaperMC Server"
  type        = "String"
  value       = var.instance_id
  overwrite   = true
}

resource "aws_ssm_parameter" "allowed_ips" {
  name        = "/gameserver/allowed_ips"
  description = "Danh sách IP public được phép khởi động game server"
  type        = "String"
  value       = join(",", var.allowed_ips)
  overwrite   = true
}

resource "aws_ssm_parameter" "start_token" {
  name        = "/gameserver/start_token"
  description = "Token xác thực cho POST /start (mã hóa SecureString)"
  type        = "SecureString"
  value       = var.start_token
  overwrite   = true
}
