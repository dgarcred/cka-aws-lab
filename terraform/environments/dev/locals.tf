locals {
  project     = "cka-lab"
  environment = "dev"
  owner       = "dgarcred"

  common_tags = {
    Project     = local.project
    Environment = local.environment
    Owner       = local.owner
    ManagedBy   = "terraform"
  }

  master_name = "${local.project}-${local.environment}-master"
  worker_name = "${local.project}-${local.environment}-worker"
}
