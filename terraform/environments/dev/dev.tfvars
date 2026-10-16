# global
aws_region = "eu-north-1"

# vpc module
vpc_cidr           = "10.0.0.0/16"
public_subnet_cidr = "10.0.1.0/24"

# security-groups module
# Uncomment and set YOUR public IP in /32 if you want remote SSH or kubectl access.
# If you leave them commented out (null), access is only available through SSM Session Manager,
# and kubectl can only be used from the master node.
# allowed_ssh_cidr = "X.X.X.X/32"
# allowed_api_cidr = "X.X.X.X/32"
allowed_nodeport_cidrs = [
  "80.39.254.165/32",
  "95.124.163.147/32",
]

# ec2 module
master_count         = 1
master_instance_type = "t3.medium"
worker_count         = 2
worker_instance_type = "t3.small"
kubernetes_version   = "v1.35"
root_volume_size     = 30
# key_name           = "mi-keypair"   # opcional, solo si quieres SSH con clave

# cloudwatch module
enable_cloudwatch  = false
log_retention_days = 7
