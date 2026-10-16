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

variable "allowed_nodeport_cidrs" {
  description = "CIDRs allowed for NodePort Services 30000-32767 (IP in /32). null = no access from outside"
  type        = list(string)
  default     = null
}

# iam module
variable "enable_cloudwatch" {
  description = "Adjunta la policy del CloudWatch agent y despliega el módulo cloudwatch"
  type        = bool
  default     = false
}

# ec2 module
variable "master_count" {
  description = "Number of master nodes"
  type        = number
}

variable "master_instance_type" {
  description = "EC2 instance type for the master node"
  type        = string
  default     = "t3.medium"
}

variable "worker_count" {
  description = "Number of worker nodes"
  type        = number
  default     = 1
}

variable "worker_instance_type" {
  description = "EC2 instance type for the worker nodes"
  type        = string
  default     = "t3.small"
}

variable "key_name" {
  description = "Nombre de un EC2 key pair existente para SSH. null = sin clave (acceso por SSM)"
  type        = string
  default     = null
}

variable "kubernetes_version" {
  description = "Minor de Kubernetes para el repo pkgs.k8s.io (ej. v1.35)"
  type        = string
  default     = "v1.35"
}

variable "root_volume_size" {
  description = "Tamaño del disco raíz en GiB (el default de Ubuntu, 8 GiB, se queda corto para k8s)"
  type        = number
  default     = 30
}

# cloudwatch module
variable "log_retention_days" {
  description = "Retención de los logs de CloudWatch en días"
  type        = number
  default     = 7
}
