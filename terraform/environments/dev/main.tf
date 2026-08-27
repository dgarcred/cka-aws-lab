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

  name_prefix      = "${local.project}-${local.environment}"
  vpc_id           = module.vpc.vpc_id
  allowed_ssh_cidr = var.allowed_ssh_cidr
  allowed_api_cidr = var.allowed_api_cidr
  tags             = local.common_tags
}

module "iam" {
  source = "../../modules/iam"

  name_prefix       = "${local.project}-${local.environment}"
  tags              = local.common_tags
}
