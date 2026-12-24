variable "name" { type = string }
variable "vpc_id" { type = string }
variable "admin_cidrs" { type = list(string) }
variable "minecraft_cidrs" { type = list(string) }

resource "aws_security_group" "this" {
  name_prefix = "${var.name}-"
  description = "Minecraft test: SSH and game only from configured IPv4 ranges"
  vpc_id      = var.vpc_id
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.name}-sg" }
}
resource "aws_security_group_rule" "ssh" {
  for_each          = toset(var.admin_cidrs)
  type              = "ingress"
  security_group_id = aws_security_group.this.id
  from_port         = 22
  to_port           = 22
  protocol          = "tcp"
  cidr_blocks       = [each.value]
  description       = "SSH from approved CIDR"
}
resource "aws_security_group_rule" "minecraft" {
  for_each          = toset(var.minecraft_cidrs)
  type              = "ingress"
  security_group_id = aws_security_group.this.id
  from_port         = 25565
  to_port           = 25565
  protocol          = "tcp"
  cidr_blocks       = [each.value]
  description       = "Minecraft from approved CIDR"
}
output "id" { value = aws_security_group.this.id }
