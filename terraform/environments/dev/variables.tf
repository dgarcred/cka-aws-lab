# global
variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "eu-north-1"
}

variable "project_name" {
  description = "Project prefix for naming resources"
  type        = string
  default     = "cka-lab"
}

# vpc module
variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block for the public subnet (single-AZ lab)"
  type        = string
  default     = "10.0.1.0/24"
}

# security-groups module
variable "allowed_ssh_cidr" {
  description = "CIDR allowed for SSH (IP in /32). null = no SSH (use SSM Session Manager)"
  type        = string
  default     = null
}

variable "allowed_api_cidr" {
  description = "CIDR allowed for the API server 6443 (IP in /32). null = only kubectl from the master node"
  type        = string
  default     = null
}
