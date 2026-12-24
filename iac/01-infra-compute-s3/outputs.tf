output "vpc_id" { value = module.network.vpc_id }
output "subnet_id" { value = module.network.subnet_id }
output "security_group_id" { value = module.security_group.id }
output "instance_id" { value = module.compute.id }
output "instance_public_ip" { value = module.compute.public_ip }
output "instance_public_dns" { value = module.compute.public_dns }
output "bucket_name" { value = module.storage.bucket_name }
