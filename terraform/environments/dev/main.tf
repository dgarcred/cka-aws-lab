module "vpc" {
  source = "../../modules/vpc"

  name_prefix        = "${local.project}-${local.environment}"
  vpc_cidr           = var.vpc_cidr
  public_subnet_cidr = var.public_subnet_cidr
  availability_zone  = data.aws_availability_zones.available.names[0]
  tags               = local.common_tags
}
