module "network" {
  source            = "./modules/network"
  name              = var.environment
  vpc_cidr          = var.vpc_cidr
  subnet_cidr       = var.subnet_cidr
  availability_zone = var.availability_zone
}

module "security_group" {
  source          = "./modules/security-group"
  name            = var.environment
  vpc_id          = module.network.vpc_id
  admin_cidrs     = var.admin_cidrs
  minecraft_cidrs = var.minecraft_cidrs
}

module "storage" {
  source         = "./modules/storage"
  bucket_name    = var.bucket_name
  retention_days = var.backup_retention_days
}

module "compute" {
  source                = "./modules/compute"
  name                  = var.environment
  ami_id                = var.ami_id
  instance_type         = var.instance_type
  root_volume_size      = var.root_volume_size
  key_name              = var.key_name
  instance_profile_name = var.instance_profile_name
  subnet_id             = module.network.subnet_id
  security_group_id     = module.security_group.id
  # Bootstrap needs the route to exist before the instance starts.
  depends_on = [module.network]
}
