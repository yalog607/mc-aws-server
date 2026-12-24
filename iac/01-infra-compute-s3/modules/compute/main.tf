variable "name" { type = string }
variable "ami_id" { type = string }
variable "instance_type" { type = string }
variable "root_volume_size" { type = number }
variable "key_name" { type = string }
variable "instance_profile_name" { type = string }
variable "subnet_id" { type = string }
variable "security_group_id" { type = string }

resource "aws_instance" "this" {
  ami                         = var.ami_id
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [var.security_group_id]
  associate_public_ip_address = true
  key_name                    = var.key_name
  iam_instance_profile        = var.instance_profile_name
  user_data                   = file("${path.module}/user-data.sh")
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }
  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size
    encrypted             = true
    delete_on_termination = true
    tags                  = { Name = "${var.name}-root" }
  }
  tags = { Name = "${var.name}-ec2" }
}
output "id" { value = aws_instance.this.id }
output "public_ip" { value = aws_instance.this.public_ip }
output "public_dns" { value = aws_instance.this.public_dns }
