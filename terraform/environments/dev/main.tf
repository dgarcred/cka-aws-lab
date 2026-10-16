module "vpc" {
  source = "../../modules/vpc"

  name_prefix        = "${local.project}-${local.environment}"
  vpc_cidr           = var.vpc_cidr
  public_subnet_cidr = var.public_subnet_cidr
  availability_zone  = data.aws_availability_zones.available.names[0]
  tags               = local.common_tags
}

module "security_groups" {
  source = "../../modules/security-groups"

  name_prefix            = "${local.project}-${local.environment}"
  vpc_id                 = module.vpc.vpc_id
  allowed_ssh_cidr       = var.allowed_ssh_cidr
  allowed_api_cidr       = var.allowed_api_cidr
  allowed_nodeport_cidrs = var.allowed_nodeport_cidrs
  tags                   = local.common_tags
}

module "iam" {
  source = "../../modules/iam"

  name_prefix       = "${local.project}-${local.environment}"
  enable_cloudwatch = var.enable_cloudwatch
  tags              = local.common_tags
}

module "ec2" {
  source = "../../modules/ec2"

  master_name          = local.master_name
  worker_name          = local.worker_name
  ami_id               = data.aws_ami.ubuntu.id
  master_count         = var.master_count
  master_instance_type = var.master_instance_type
  worker_count         = var.worker_count
  worker_instance_type = var.worker_instance_type
  subnet_id            = module.vpc.public_subnet_id
  security_group_ids   = [module.security_groups.cluster_sg_id]
  iam_instance_profile = module.iam.instance_profile_name
  key_name             = var.key_name
  kubernetes_version   = var.kubernetes_version
  root_volume_size     = var.root_volume_size
  tags                 = local.common_tags
}

module "cloudwatch" {
  source = "../../modules/cloudwatch"
  count  = var.enable_cloudwatch ? 1 : 0

  name_prefix        = "${local.project}-${local.environment}"
  instance_ids       = module.ec2.instance_ids
  log_retention_days = var.log_retention_days
  tags               = local.common_tags
}
